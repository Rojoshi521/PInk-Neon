extends Node2D
## Routes are pairs of floor points, each with its own supporting deck.
## Only the transit animation ignores geometry. Validate both landings.
const CB = preload("res://scripts/map/cell_builder.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const PanelScript = preload("res://scripts/run/shortcut_panel.gd")
const Grind = preload("res://scripts/map/grind_rail.gd")
const Colors := {"Grind":"ff56b2","Zip line":"77e5ff","Elevator":"b896ff",
	"Drop":"ff796d","Jump pad":"66ffc5","Wall run":"ffae51","Subway":"ffdf67"}
const MAX_USE := 146.
var director
const WallRun = preload("res://scripts/map/wall_run.gd")
const SubwayEntrance = preload("res://scripts/map/subway_entrance.gd")
var pending_rims := []
var arena_links := []
var pending := []
var roofs := []
var links := []
var stations := []
var entrances := {}
var subway_blocks := {}
var rooftop_blocks := {}
var flow_stops := {}
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
var choices := []
var selected := 0
var journey := {}
var dirty := false
var time := 0.
var marker_delay := 0.
var processed := 0
var screen := Node2D.new()
var zip_line := preload("res://scripts/map/zip_line.gd").new()
var transit := preload("res://scripts/map/vertical_transit.gd").new()
var travel_menu
var query := PhysicsShapeQueryParameters2D.new()


func _ready():
	director = get_parent()
	z_as_relative = false
	z_index = 1
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	add_child(transit)
	add_child(zip_line.wires)
	add_child(zip_line)
	screen.material = mat
	screen.z_index = 5
	add_child(screen)
	screen.draw.connect(_labels)
	query.shape = CircleShape2D.new()
	query.shape.radius = 38.


func add_block(block: Node2D):
	var piece: Dictionary = block.get_meta("piece")
	if piece.get("kind")=="Sanctuary":
		return
	var eligible := false
	for cell in block.get_children():
		if not cell.has_meta("cell_id"):
			continue
		if CB.CellDB.get_cell(cell.get_meta("cell_id")).get("handmade",false):
			continue
		for body in cell.get_children():
			if body.get_meta("street_kit","") in ["kit:wall","kit:divider","kit:locker"] and body.has_node("Footprint"):
				body.set_script(PanelScript)
				body.mark(director)
		pending.append(cell)
		eligible = true
	if eligible: pending_rims.append(block.get_node("Rim"))


func refresh_navigation(prop: Node = null):
	director.city_nav.invalidate(prop)
	if dirty:
		return
	dirty = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	dirty = false
	if not director.arena:
		await director._rebake_nav()


func stop(pos: Vector2, deck = null) -> Dictionary:
	var lift: float = deck.height_at(pos) if deck else 0.
	return {"pos":pos,"deck":deck,"lift":lift}


func clear(place: Dictionary) -> bool:
	if place.lift<0:
		return false
	var level := CB.WalkableScript.level_height(get_tree(),place.pos,place.deck)
	if level[1]!=place.deck or absf(level[0]-place.lift)>1.:
		return false
	query.transform = Transform2D(0.,Vector2(1,.5),0.,place.pos)
	query.collision_mask = 1 if place.deck else 1 | CB.WalkableScript.GROUND_BLOCK_LAYER
	query.exclude = [director._player().get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()


static func dist(a: Vector2,b: Vector2) -> float:
	return ((a-b)*Vector2(1,2)).length()


func link(kind: String, a: Dictionary, b: Dictionary, both := true):
	links.append({"kind":kind,"a":a,"b":b,"both":both})
	if kind in ["Jump pad","Elevator"]:
		transit.add_route(kind,point(a),point(b))
	if kind=="Zip line":
		zip_line.mount(point(a))
		zip_line.mount(point(b))
		links.back().wire = zip_line.mount_cable(point(a),point(b))


func build(cell: Node2D):
	var block := cell.get_parent()
	var grid: Vector2i = block.get_meta("grid")
	var location: String = block.get_meta("piece").get("location","")
	var deck := cell.get_node_or_null("District")
	var top: Node2D
	var obstacles := []
	for obj in cell.get_children():
		if obj.is_in_group("walkable") and obj!=deck:
			obstacles.append(obj)
			if (not obj.open_below or obj.name=="Elevation1") and not obj.flat_outline.is_empty() and obj.height>0:
				top = obj

	var sites := []
	var station_due: bool = processed%3==0 or location=="Subway"
	var spawn := cell.get_node("PlayerStart") as Node2D
	var base: float = deck.height if deck else 0.
	# The center and the four entrances are through lanes. Put boarding
	# points on the flanks, away from the player's initial position.
	for i in [1,5,2,4,0,6]:
		for j in [1,5,2,4,0,6]:
			if Builder.in_lane(Vector2i(i,j)): continue
			var pos := cell.global_position+CB.tile_pos(i,j)
			if grid==Vector2i.ZERO and dist(pos,spawn.global_position)<330.: continue
			if director.terrain.at(pos,base) or obstacles.any(func(w): return w.height_at(pos)>=0):
				continue
			var place := stop(pos,deck)
			if clear(place):
				sites.append(place)
			if not station_due and sites.size()>=10:
				break
		if not station_due and sites.size()>=10:
			break
	if sites.is_empty():
		return
	var roof := {}
	if top:
		roof = stop(top.global_position,top)
		if not clear(roof):
			roof = {}
	if not roof and deck:
		roof = sites.pop_front()
	var has_station: bool = station_due and (sites.size()>=2 or location=="Subway")
	if has_station:
		var station := _station_site(cell,sites,roof)
		station.id = stations.size()+1
		station.visited = false
		stations.append(station)
		var entrance := SubwayEntrance.new()
		entrance.mount(self,station,cell.global_position.x)
		entrances[station.id] = entrance
		if location=="Subway":
			subway_blocks[grid] = station
			for other in Bonuses.adjacent(director.layout.pieces,grid):
				if subway_blocks.has(other):
					station.visited = true
					subway_blocks[other].visited = true
	processed += 1
	# Prefer a boarding point at a wall exit, off the central through lanes.
	# The wall can disappear on expansion, so keep a separate floor stop.
	var curb := {}
	if sites:
		curb = sites.front()
		var gap := INF
		for path in links:
			if path.kind!="Wall run" or not block.is_ancestor_of(path.a.wall): continue
			for end in [path.a,path.b]:
				var candidate := nearest(end,sites)
				var separation := dist(candidate.pos,end.pos)
				if separation<gap:
					curb = candidate
					gap = separation
		if grid==Vector2i.ZERO and not roof:
			# A first-round circuit even on a flat starting block.
			var far := {}
			var best := 650.
			for site in sites:
				var span := dist(site.pos,curb.pos)
				if span>best:
					best = span
					far = site
			if far: link("Jump pad",far,curb,false)
	_connect_street(grid,roof,curb)
	if not roof:
		# Street blocks can still supply an approach to a neighboring roof.
		if roofs and sites and not has_station:
			var near := nearest(curb,roofs)
			if dist(near.pos,curb.pos)<2450 and not links.any(func(l): return (l.kind=="Elevator" and l.b==near) or (l.kind=="Grind" and l.b==curb and l.a==near)):
				link("Jump pad",curb,near,false)
		return
	if top and sites:
		mark_drop(top,deck)
		# A vent already launches to this roof. Other roofs get one way
		# up in addition to their stairs, alternating pads and lifts.
		var stamps: Array = block.get_meta("piece").get("terrain_plan",[])
		if not stamps.any(func(t): return t.kind=="vent"):
			var bottom := nearest(roof,sites)
			if roofs.size()%2==1:
				link("Elevator",bottom,roof)
			else:
				link("Jump pad",curb,roof,false)
	if roofs:
		var neighbor := nearest(roof,roofs)
		var gap := dist(roof.pos,neighbor.pos)
		# One crossing per pair. Reserve cables for longer runs and
		# rooftop bonuses instead of stacking them above every grind.
		var rooftop_pair: bool = location=="Rooftop" and neighbor in rooftop_blocks.values()
		if not rooftop_pair and not top and absf(neighbor.lift-roof.lift)>48. and gap<1850:
			link("Elevator",neighbor,roof)
		elif gap<5100:
			var cable: bool = gap>=3900 or roofs.size()%2==0 or rooftop_pair
			link("Zip line" if cable else "Grind",neighbor,roof)
	if location=="Rooftop":
		rooftop_blocks[grid] = roof
		for other in Bonuses.adjacent(director.layout.pieces,grid):
			if rooftop_blocks.has(other):
				var end: Dictionary = rooftop_blocks[other]
				if not links.any(func(l): return l.kind=="Zip line" and l.a==end and l.b==roof):
					link("Zip line",end,roof)
	roofs.append(roof)


func _connect_street(grid: Vector2i, roof: Dictionary, curb: Dictionary):
	if not curb and not roof: return
	var hub: Dictionary = roof if roof else curb
	# Raised pairs already have a skyline link. Give street-level blocks one
	# continuous grind to a joined neighbor instead of leaving a gap.
	var best := 2850.
	var start := {}
	for other in Bonuses.adjacent(director.layout.pieces,grid):
		if not flow_stops.has(other): continue
		var entry: Dictionary = flow_stops[other]
		if roof and entry.raised: continue
		var distance := dist(hub.pos,entry.stop.pos)
		if distance<440. or distance>=best or absf(hub.lift-entry.stop.lift)>96.: continue
		if not clear(entry.stop): continue
		best = distance
		start = entry.stop
	if start: link("Grind",start,hub)
	flow_stops[grid] = {"stop":hub,"raised":not roof.is_empty()}


func _station_site(cell: Node2D, sites: Array, roof: Dictionary) -> Dictionary:
	if sites.is_empty(): return roof.duplicate()
	# Favor front curbs, leaving a tile of space beside a raised exit so
	# the station canopy doesn't cover the last section of the bridge.
	var piece: Dictionary = cell.get_parent().get_meta("piece")
	var levels := Builder.levels(piece)
	var best := -INF
	var chosen := -1
	var entrance := {}
	var lamps := cell.get_children().filter(func(n): return n.is_in_group("light_fixture"))
	var panels := cell.get_children().filter(func(n): return n.is_in_group("shortcut_panel"))
	for i in range(sites.size()-1,-1,-1):
		var site: Dictionary = sites[i]
		for panel in panels:
			var offset: Vector2 = panel.global_position-site.pos
			if absf(offset.x)<200 and absf(offset.y)<120 and not is_zero_approx(offset.x):
				var curb := stop(site.pos-Vector2(signf(offset.x)*80,0),site.deck)
				if clear(curb) and not director.terrain.at(curb.pos,curb.lift):
					site = curb
					break
		var bounds := Rect2(site.pos-Vector2(200,260),Vector2(400,420))
		if lamps.any(func(lamp): return bounds.has_point(lamp.global_position)): continue
		var tile := CB.tile_of(site.pos-cell.global_position)
		# Honor the previewed curb when the live collision check passed.
		if piece.has("metro_tile") and tile.is_equal_approx(Vector2(piece.metro_tile)):
			sites.remove_at(i)
			return site
		var score := tile.x+tile.y
		if (levels[0]!="0" and absf(tile.x-3.)<1.5) or (levels[1]!="0" and absf(tile.y-3.)<1.5):
			score -= 3.
		if score>best:
			best = score
			chosen = i
			entrance = site
	if chosen<0: return sites.pop_back()
	sites.remove_at(chosen)
	return entrance


# Choose a free edge away from stairs. Both marks stay inside the cell.
func mark_drop(top, floor_deck):
	var poly: PackedVector2Array = top.outline
	for i in poly.size():
		for fraction in [.5,.23,.77]:
			var lip: Vector2 = poly[i-1].lerp(poly[i],fraction)
			var outward: Vector2 = (poly[i-1]+poly[i]).normalized()
			var high := stop(top.global_position+lip-outward*42.,top)
			var low := stop(top.global_position+lip+outward*102.,floor_deck)
			if high.lift<low.lift+48 or not clear(high) or not clear(low):
				continue
			if director.terrain.at(low.pos,low.lift):
				continue
			link("Drop",high,low,false)
			return


func nearest(origin: Dictionary, options: Array) -> Dictionary:
	var best: Dictionary = options[0]
	for place in options:
		if dist(origin.pos,place.pos)<dist(origin.pos,best.pos):
			best = place
	return best


func build_walls(rim, list: Array):
	# The skyline carries rear panels. The front edge carries a low rail.
	for side in 4:
		if not rim.borders.has(side): continue
		var wall := WallRun.new()
		if not wall.install(self,rim.borders[side],-rim.position.y,list):
			wall.free()
	if director.arena and rim.get_parent()==director.arena:
		var id: String = director.arena.get_meta("cell_id","")
		if id.begins_with("boss/"): _arena_circuit(id.get_file())


func _arena_circuit(id: String):
	# Two opposing runs and two one-way launches form a loop around or
	# across the attack lanes. The endpoints already passed wall safety checks.
	var runs := arena_links.filter(func(l): return l.kind=="Wall run")
	if runs.size()<2: return
	var first: Dictionary = runs[1 if id in ["prism","pinch","crescendo"] else 0]
	var second := {}
	var widest := 0.
	for path in runs:
		var gap := dist(first.a.pos+first.b.pos,path.a.pos+path.b.pos)
		if gap>widest:
			widest = gap
			second = path
	if not second: return
	var ends := [second.a,second.b]
	var cross_center := id in ["rummage","toxolotl","madame_static","rgb01"]
	if (dist(first.b.pos,ends[0].pos)>dist(first.b.pos,ends[1].pos))!=cross_center:
		ends.reverse()
	for pair in [[first.b,ends[0]],[ends[1],first.a]]:
		var a := stop(pair[0].pos,pair[0].deck)
		var b := stop(pair[1].pos,pair[1].deck)
		if dist(a.pos,b.pos)<410.: continue
		var launch := {"kind":"Jump pad","a":a,"b":b,"both":false}
		arena_links.append(launch)
		transit.pads[point(a)] = point(b)
		director.arena.tree_exiting.connect(func():
			arena_links.erase(launch)
			transit.pads.erase(point(a)),CONNECT_ONE_SHOT)


func available(p) -> bool:
	return p and not p.dead and not p._vaulting and p.dash_timer<=0 and p.slide_left<=0 and p.thrust_time<=0 and director.terrain.ride==Vector2.INF and director.phase in [director.Phase.FIGHT,director.Phase.CHEST]


func close_to(p, place: Dictionary) -> bool:
	return absf(p.height-place.lift)<16 and dist(p.global_position,place.pos)<=(235. if place.has("wall") else MAX_USE)


func active_wall():
	var route: Dictionary = journey if journey else (choices[selected] if choices else {})
	return route.a.wall if route.get("kind")=="Wall run" else null


func scan(p):
	var old: Vector2 = choices.front().a.pos if choices else Vector2.INF
	choices.clear()
	if not available(p):
		return
	for station in ([] if director.arena else stations):
		if close_to(p,station):
			if not station.visited:
				station.visited = true
				entrances[station.id].announce("STATION %02d DISCOVERED" % station.id)
			choices.append({"kind":"Subway","a":station,"b":station})
	for route in (arena_links if director.arena else links):
		if close_to(p,route.a):
			choices.append(route)
		elif route.both and close_to(p,route.b):
			choices.append({"kind":route.kind,"a":route.b,"b":route.a})
	if not choices or choices.front().a.pos!=old or selected>=choices.size():
		selected = 0
		if choices.size()>1 and p.flow.points>0 and choices.front().kind!="Subway":
			# Prefer a move boarding right underfoot over a nearby wall whose
			# wider use radius happens to include this corner. C still cycles.
			var nearest_stop := INF
			for i in choices.size():
				var route: Dictionary = choices[i]
				var gap := dist(route.a.pos,p.global_position)
				if gap>=nearest_stop: continue
				if p.flow.can_chain(route.kind,route.b.get("contact",route.b.pos)) and clear(route.b):
					selected = i
					nearest_stop = gap


func _physics_process(delta: float):
	var p = director._player()
	if not p:
		return
	for rim in pending_rims:
		if is_instance_valid(rim):
			build_walls(rim,arena_links if rim.get_parent()==director.arena else links)
	pending_rims.clear()
	if pending and not director.arena:
		for cell in pending:
			if is_instance_valid(cell):
				build(cell)
		pending.clear()
	if journey and not p._vaulting:
		if journey.kind in ["Jump pad","Elevator"]:
			transit.arrive()
		journey = {}
	scan(p)
	time += delta
	marker_delay -= delta
	if marker_delay<=0. or journey:
		queue_redraw()
		marker_delay = 1./30.
	screen.queue_redraw()


func _unhandled_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo or choices.is_empty():
		return
	if event.physical_keycode==KEY_C and choices.size()>1:
		selected = (selected+1)%choices.size()
	elif event.physical_keycode==KEY_V:
		use(choices[selected])
	else:
		return
	get_viewport().set_input_as_handled()


func use(route: Dictionary) -> bool:
	var p = director._player()
	if not available(p) or not close_to(p,route.a):
		return false
	if director.arena and route.kind!="Wall run" and route not in arena_links: return false
	if route.kind=="Wall run":
		var wall = route.a.wall
		if not director.arena:
			director.life.update_active(p, get_canvas_transform().affine_inverse()*get_viewport_rect())
		if not is_instance_valid(wall) or not wall.is_visible_in_tree(): return false
		if director.arena and not director.arena.is_ancestor_of(wall): return false
	if route.kind=="Subway":
		return subway(route.a)
	var goal: Dictionary = route.b
	if not clear(goal):
		p._say("LANDING BLOCKED","orange")
		return false
	var duration := clampf(p.global_position.distance_to(goal.pos)/1750.,.32,2.)
	var arc := 0.
	match route.kind:
		"Drop":
			duration = .28
			arc = 26.
		"Wall run":
			duration = .36+route.a.contact.distance_to(goal.contact)/1150.
			arc = WallRun.HEIGHT
		"Elevator":
			duration = .88
		"Jump pad":
			duration = maxf(.52,duration)
			arc = transit.ARC
		"Zip line":
			duration = clampf(duration*.76,.3,1.6)
			arc = 36.
			zip_line.depart(p,point(route.a),point(goal))
		"Grind":
			arc = Grind.RIDE_HEIGHT
	journey = route
	if route.kind in ["Jump pad","Elevator"]:
		transit.depart(p,route.kind,point(route.a),point(goal))
	var anchor: Vector2 = route.a.get("contact",route.a.pos)
	p.traverse_to(goal.pos,goal.deck,duration,arc,route.kind in ["Jump pad","Drop"],route.kind,anchor,goal.get("contact",Vector2.INF))
	return true


func subway(origin: Dictionary) -> bool:
	var destinations := stations.filter(func(s): return s.visited and s!=origin)
	if not destinations:
		entrances[origin.id].announce("DISCOVER ANOTHER STATION")
		return false
	travel_menu = preload("res://scripts/run/subway_menu.gd").new()
	travel_menu.destinations = destinations
	travel_menu.chosen.connect(func(place): arrive(origin,place))
	add_child(travel_menu)
	return true


func arrive(origin: Dictionary, place: Dictionary) -> bool:
	var p = director._player()
	if not available(p) or not close_to(p,origin) or not stations.has(place) or not place.visited or not origin.visited or place==origin:
		return false
	if not clear(place):
		entrances[origin.id].announce("STATION BLOCKED")
		return false
	director._relocate(place.pos,place.deck)
	entrances[place.id].announce("STATION %02d" % place.id,true)
	return true


static func point(place: Dictionary) -> Vector2:
	return place.pos-Vector2.DOWN*place.lift


func _draw():
	if director.arena and not Run.training.active:
		return
	var view := get_viewport_rect().grow(140.)
	var camera := get_global_transform_with_canvas()
	for route in (arena_links if director.arena else links):
		if route.kind in ["Jump pad","Elevator","Wall run"]: continue
		var a := point(route.a)
		var b := point(route.b)
		var color := Color(Colors[route.kind])
		if route.kind=="Zip line":
			var lift := Vector2.UP*zip_line.HEIGHT
			if view.intersects(Rect2(camera*(a+lift),Vector2.ONE).expand(camera*(b+lift))):
				zip_line.cable(self,route.wire,a,b)
			continue
		if not view.intersects(Rect2(camera*a,Vector2.ONE).expand(camera*b)):
			continue
		if route.kind=="Grind":
			var focus: Dictionary = journey if journey else (choices[selected] if choices else {})
			var active: bool = focus.get("kind")=="Grind" and ((focus.a==route.a and focus.b==route.b) or (focus.a==route.b and focus.b==route.a))
			if active and focus.a==route.b:
				Grind.beam(self,b,a,time,true)
			else:
				Grind.beam(self,a,b,time,active)
			continue

		marker(a,color,a.direction_to(b))
		if route.both:
			marker(b,color,b.direction_to(a))
	for stop in zip_line.docks:
		if view.has_point(camera*stop):
			draw_set_transform(stop,0,Vector2(1,.5))
			draw_arc(Vector2.ZERO,68,0,TAU,40,Color(Colors["Zip line"]),3,true)
			draw_set_transform(Vector2.ZERO)


func marker(p: Vector2, color: Color, dir: Vector2):
	draw_set_transform(p,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,53,Color("111128",.8))
	draw_circle(Vector2.ZERO,52,color,false,4,true)
	draw_arc(Vector2.ZERO,60,time*2,time*2+PI,22,color,2,true)
	draw_set_transform(Vector2.ZERO)
	var n := dir.orthogonal()*10
	for i in [-1,1]:
		var tip: Vector2 = p+dir*(6+i*9)
		draw_polyline([tip-dir*12+n,tip,tip-dir*12-n],color,4,true)


func _labels():
	var p = director._player()
	if not p: return
	if journey:
		var at: Vector2 = p.global_position-Vector2.DOWN*(p.height+p._vault_lift)
		var tone := Color(Colors[journey.kind])
		if journey.kind not in ["Zip line","Grind","Elevator","Wall run"]:
			for i in 5:
				screen.draw_line(at+Vector2(-20+i*9,0),at+Vector2(-50+i*16,18+sin(time*36+i)*12),tone,2,true)
	if not choices:
		return
	var route: Dictionary = choices[selected]
	var label := "[V]  "+String(route.kind).to_upper()
	if route.kind=="Subway":
		label += "  M%02d" % route.a.id
	else:
		label += "  L%d" % roundi(route.b.lift/CB.Elevation.STEP)
	if p.flow.drive<=0. and p.flow.can_chain(route.kind,route.b.get("contact",route.b.pos)):
		label += "  +%d FLOW" % (1 if route.kind=="Drop" else 2)
	if choices.size()>1:
		label += "    [C]  %d/%d" % [selected+1,choices.size()]
	var origin: Vector2 = p.global_position+Vector2(-240,100.-p.height)
	if choices.any(func(item): return item.kind in ["Elevator","Jump pad"]):
		origin.y += 65.
	var accent := Grind.HOT if route.kind=="Grind" else Color(Colors[route.kind])
	if route.kind not in ["Subway","Grind","Jump pad","Elevator","Wall run"]:
		var start := point(route.a)
		var delta := point(route.b)-start
		var heading := delta.normalized()
		var arrow := start+heading*(82.+sin(time*6.)*7.)
		screen.draw_polyline([arrow-heading*16+heading.orthogonal()*10,arrow,arrow-heading*16-heading.orthogonal()*10],accent,5,true)
	screen.draw_rect(Rect2(origin+Vector2(45,-26),Vector2(390,36)),Color("0d0b20",.92))
	screen.draw_rect(Rect2(origin+Vector2(45,-26),Vector2(5,36)),accent)
	var font := ThemeDB.fallback_font
	screen.draw_string_outline(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,480,20,6,Color("110d22"))
	screen.draw_string(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,480,20,accent)
