extends RefCounted
## Search portals between navigation regions. Street legs come from the live
## navmesh. Raised spans are convex, with explicit shared edge connections.
const CB = preload("res://scripts/map/cell_builder.gd")
const Patrol = preload("res://scripts/run/city_patrol.gd")
var director
var nav: RID
var nodes := []
var groups := {}
var edges := []
var cache := {}
var revision := []
var legs := []
var distance := 0.


static func screen(place: Dictionary) -> Vector2:
	return place.pos-Vector2.DOWN*place.lift


func zone(s: Dictionary):
	if s.deck and not s.deck.district:
		return s.deck
	return roundi(s.lift/CB.Elevation.STEP)


func node(place: Dictionary) -> int:
	var group = zone(place)
	if not groups.has(group):
		groups[group] = []
	for id in groups[group]:
		if nodes[id].pos.distance_squared_to(place.pos)<1.:
			return id
	var idx := nodes.size()
	nodes.append(place)
	edges.append([])
	groups[group].append(idx)
	return idx


func join(a: Dictionary,b: Dictionary,mode: String,both := true):
	var i := node(a)
	var j := node(b)
	var cost := 1. if mode in ["Subway","Manhole"] else maxf(1.,a.pos.distance_to(b.pos))
	edges[i].append([j,cost,mode])
	if both:
		edges[j].append([i,cost,mode])


func sync(d, walking_only := false) -> bool:
	director = d
	nav = d.get_world_2d().navigation_map
	var visited: Array = []
	var current := [NavigationServer2D.map_get_iteration_id(nav),d.order.size(),walking_only,d.arena]
	if not walking_only:
		visited = d.routes.stations.filter(func(s): return s.visited)
		current.append_array([d.routes.links.size(),visited.size(),d.terrain.holes.size()])
	if current==revision:
		return false
	revision = current
	nodes.clear()
	edges.clear()
	groups.clear()
	cache.clear()
	if d.arena:
		return true
	var routes = d.routes
	for surface in d.get_tree().get_nodes_in_group("elevation"):
		if not d._world().is_ancestor_of(surface):
			continue
		if not surface.district and surface.base_height==0 and surface.height>0:
			var foot: Vector2 = surface.to_global(surface.low_point)
			join(routes.stop(surface.entry_point()),{"pos":foot,"deck":surface,"lift":0.},"Walk")
		for other in surface.connections:
			if surface.get_instance_id()>other.get_instance_id() or (surface.district and other.district):
				continue
			var seam: Vector2 = surface.connections[other]
			join(side(surface,other,seam),side(other,surface,seam),"Walk")
	if walking_only:
		return true
	for route in routes.links:
		join(route.a,route.b,route.kind,route.both)
	for i in visited.size():
		for j in i:
			join(visited[i],visited[j],"Subway")
	var holes: Array = d.terrain.holes
	if holes.size()>1:
		for i in holes.size():
			var j := (i+holes.size()/2)%holes.size()
			join(floor_at(d.terrain.center(holes[i])),floor_at(d.terrain.center(holes[j])),"Manhole",false)
	for tile in d.terrain.tiles.values():
		var pos: Vector2 = d.terrain.center(tile.key)
		if tile.kind=="vent":
			join(floor_at(pos),routes.stop(tile.deck.global_position,tile.deck),"Air vent",false)
		elif tile.kind=="rail" and tile.key==tile.ends[0]:
			join(floor_at(pos),floor_at(d.terrain.center(tile.ends[1])),"Neon rail")
	return true


func floor_at(pos: Vector2) -> Dictionary:
	var at := CB.WalkableScript.level_height(director.get_tree(),pos)
	return {"pos":pos,"deck":at[1],"lift":at[0]}


func side(deck,other,seam: Vector2) -> Dictionary:
	var pos := seam
	if deck.district:
		pos = other.entry_point() if other.get_parent()==deck.get_parent() else seam.move_toward(deck.global_position,72.)
	return {"pos":pos,"deck":deck,"lift":deck.edge_height(seam)}


func snap(place: Dictionary) -> Dictionary:
	if place.deck and not place.deck.district:
		return place
	var near := NavigationServer2D.map_get_closest_point(nav,place.pos)
	if near.distance_to(place.pos)>205.:
		return {}
	if not director.arena:
		var grid := Patrol.block(near)
		if not director.layout.has_piece(grid) or director.layout.pieces[grid].get("base_level",0)!=zone(place):
			return {}
	return {"pos":near,"lift":place.lift,"deck":place.deck}


# A partial route can end a few pixels from the foot of an elevated
# crossing, on the wrong island. Compare with the projected destination
# before accepting it as a flat walk in the shared routing graph.
func street_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var path := NavigationServer2D.map_get_path(nav,a,b,true)
	if path.is_empty() or path[0].distance_to(a)>65. or path[-1].distance_to(b)>65.:
		return PackedVector2Array()
	if path[-1].distance_squared_to(b)>1. and path[-1].distance_squared_to(NavigationServer2D.map_get_closest_point(nav,b))>1.:
		return PackedVector2Array()
	return path


func walk(i: int,j: int) -> Dictionary:
	var key := Vector2i(i,j)
	if cache.has(key):
		return cache[key]
	var a: Dictionary = nodes[i]
	var b: Dictionary = nodes[j]
	var path := PackedVector2Array()
	if a.deck and not a.deck.district:
		path = PackedVector2Array([screen(a),screen(b)])
	else:
		var raw := street_path(a.pos,b.pos)
		if raw.is_empty():
			cache[key] = {}
			return {}
		for point in raw:
			path.append(point-Vector2.DOWN*a.lift)
	var length := 0.
	for k in range(1,path.size()):
		length += path[k-1].distance_to(path[k])
	# Include the climb even when an isometric slope projects to a short line.
	if a.deck and not a.deck.district:
		length = a.pos.distance_to(b.pos)
	var leg := {"path":path,"mode":"Walk","cost":length}
	cache[key] = leg
	return leg


## A negative target builds paths to all portals, for a whole wave sharing a goal.
func _search(source: int, target: int, best: Dictionary, previous: Dictionary):
	best[source] = 0.
	var open := {source:true}
	while open:
		var i: int = open.keys()[0]
		for candidate in open:
			if best[candidate]<best[i]:
				i = candidate
		open.erase(i)
		if i==target:
			break
		for link in edges[i]:
			var j: int = link[0]
			if best[i]+link[1]<best.get(j,INF):
				best[j] = best[i]+link[1]
				previous[j] = [i,{"path":PackedVector2Array([screen(nodes[i]),screen(nodes[j])]),"mode":link[2],"cost":link[1]}]
				open[j] = true
		for j in groups[zone(nodes[i])]:
			if best[i]>=best.get(j,INF):
				continue
			var lower: float = nodes[i].pos.distance_to(nodes[j].pos)-130.
			if best[i]+lower>=minf(best.get(target,INF),best.get(j,INF)):
				continue
			var leg := walk(i,j)
			if leg and best[i]+leg.cost<best.get(j,INF):
				best[j] = best[i]+leg.cost
				previous[j] = [i,leg]
				open[j] = true


func find(actor,goal: Dictionary) -> bool:
	legs.clear()
	distance = 0.
	var start := {"pos":actor.global_position,"lift":actor.height,"deck":actor.on_piece}
	# Temporary start/end nodes must never survive movement to the next tile.
	var size := nodes.size()
	var source := node(start)
	var target := node(goal)
	var best := {}
	var previous := {}
	_search(source,target,best,previous)
	if best.has(target):
		distance = best[target]
		var cursor := target
		while cursor!=source:
			legs.push_front(previous[cursor][1])
			cursor = previous[cursor][0]
	_trim(size)
	return best.has(target)


func _trim(size: int):
	for i in range(nodes.size()-1,size-1,-1):
		groups[zone(nodes[i])].erase(i)
		nodes.pop_back()
		edges.pop_back()
	for key in cache.keys():
		if key.x>=size or key.y>=size:
			cache.erase(key)
