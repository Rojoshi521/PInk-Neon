extends "res://scripts/run/city_path.gd"
## Reverse the walking graph from the rider once per search update. Ground
## on either side of a bridge shares a height, but not a navigation island.
var exits := {}
var destination := Vector2.INF
var surface: Node
var generation := 0


func focus(d, actor):
	var changed := sync(d,true)
	var deck = actor.on_piece
	var point: Vector2 = actor.global_position
	if deck and not deck.modular:
		point = deck.entry_point()
		deck = null
	if not changed and deck==surface and point.distance_squared_to(destination)<120.*120.:
		return
	destination = point
	surface = deck
	generation += 1
	exits.clear()
	if d.arena or not NavigationServer2D.map_get_closest_point_owner(nav,point).is_valid():
		return
	var goal: Dictionary = d.routes.stop(point,deck)
	if not deck or deck.district:
		goal = snap(goal)
	if goal.is_empty():
		return
	var size := nodes.size()
	var source := node(goal)
	var best := {}
	var previous := {}
	_search(source,-1,best,previous)
	for i in best:
		var place: Dictionary = nodes[i]
		var next: Dictionary = nodes[previous[i][0]] if i!=source else {}
		var layer = zone(place)
		# A flat leg can use the navigation agent directly. Keep only the
		# departures onto another surface and the final destination.
		if next and is_same(layer,zone(next)):
			continue
		if not exits.has(layer):
			exits[layer] = []
		exits[layer].append({"from":place,"to":next,"cost":best[i]})
	_trim(size)


func _layer(deck):
	if not deck:
		return 0
	return roundi(deck.height/CB.Elevation.STEP) if deck.district else deck


## Include both endpoints. Godot can return a partial path to a ledge.
func _length(a: Vector2, b: Vector2, layer) -> float:
	if layer is Node:
		return a.distance_to(b)
	var path := NavigationServer2D.map_get_path(nav,a,b,true)
	if path.is_empty() or path[0].distance_to(a)>65. or path[-1].distance_to(b)>65.:
		return INF
	var length := 0.
	for i in range(1,path.size()):
		length += path[i-1].distance_to(path[i])
	return length


func reachable(pos: Vector2, deck) -> bool:
	var layer = _layer(deck)
	for exit in exits.get(layer,[]):
		if _length(pos,exit.from.pos,layer)<INF:
			return true
	return false


func departure(pos: Vector2, deck) -> Dictionary:
	var layer = _layer(deck)
	var best := INF
	var selected := {}
	for exit in exits.get(layer,[]):
		if exit.cost+pos.distance_to(exit.from.pos)>=best:
			continue
		var distance: float = exit.cost+_length(pos,exit.from.pos,layer)
		if distance<best:
			best = distance
			selected = exit
	return selected
