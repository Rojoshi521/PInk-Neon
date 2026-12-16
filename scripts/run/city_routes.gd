extends Node2D
## Routes are pairs of floor points, each with its own supporting deck.
## Only the transit animation ignores geometry. Validate both landings.
const CB = preload("res://scripts/map/cell_builder.gd")
const PanelScript = preload("res://scripts/run/shortcut_panel.gd")
const Colors := {"Grind":"ff56b2","Zip line":"77e5ff","Elevator":"b896ff",
	"Drop":"ff796d","Jump pad":"66ffc5","Wall run":"ffae51","Subway":"ffdf67"}
const MAX_USE := 146.
var director
var pending := []
var roofs := []
var links := []
var stations := []
var subway_blocks := {}
var rooftop_blocks := {}
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
var choices := []
var selected := 0
var journey := {}
var dirty := false
var time := 0.
var processed := 0
var screen := Node2D.new()
var zip_line := preload("res://scripts/map/zip_line.gd").new()
var travel_menu
var query := PhysicsShapeQueryParameters2D.new()


func _ready():
	director = get_parent()
	z_as_relative = false
	z_index = 1
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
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


func refresh_navigation():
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
	if kind=="Zip line":
		zip_line.mount(point(a))
		zip_line.mount(point(b))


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
			if not obj.open_below and not obj.flat_outline.is_empty() and obj.height>0:
				top = obj
		if obj.has_meta("wall_run_size"):
			wall(obj,deck)
	var sites := []
	var base: float = deck.height if deck else 0.
	for i in [3,2,4,1,5,0,6]:
		for j in [3,4,2,5,1,6,0]:
			var pos := cell.global_position+CB.tile_pos(i,j)
			if director.terrain.at(pos,base) or obstacles.any(func(w): return w.height_at(pos)>=0):
				continue
			var place := stop(pos,deck)
			if clear(place):
				sites.append(place)
			if sites.size()>=10:
				break
		if sites.size()>=10:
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
	if (processed%3==0 and sites.size()>=2) or location=="Subway":
		var station: Dictionary = sites.pop_back() if sites else roof.duplicate()
		station.id = stations.size()+1
		station.visited = false
		stations.append(station)
		if location=="Subway":
			subway_blocks[grid] = station
			for other in Bonuses.adjacent(director.layout.pieces,grid):
				if subway_blocks.has(other):
					station.visited = true
					subway_blocks[other].visited = true
	processed += 1
	if not roof:
		# Street blocks can still supply an approach to a neighboring roof.
		if roofs and sites:
			var near := nearest(sites.front(),roofs)
			if dist(near.pos,sites.front().pos)<2450:
				link("Jump pad",sites.front(),near,false)
		return
	if top and sites:
		mark_drop(top,deck)
		var bottom := nearest(roof,sites)
		link("Elevator",bottom,roof)
		sites.erase(bottom)
		if sites:
			link("Jump pad",sites.back(),roof,false)
	if roofs:
		var neighbor := nearest(roof,roofs)
		if dist(roof.pos,neighbor.pos)<3900:
			link("Grind",neighbor,roof)
		# A higher cable skips a block where possible.
		var far := neighbor
		for other in roofs:
			var length := dist(other.pos,roof.pos)
			if length<5100 and length>dist(far.pos,roof.pos):
				far = other
		if dist(far.pos,roof.pos)<5100:
			link("Zip line",far,roof)
		if not top and absf(neighbor.lift-roof.lift)>48. and dist(roof.pos,neighbor.pos)<1850:
			link("Elevator",neighbor,roof)
	if location=="Rooftop":
		rooftop_blocks[grid] = roof
		for other in Bonuses.adjacent(director.layout.pieces,grid):
			if rooftop_blocks.has(other):
				var end: Dictionary = rooftop_blocks[other]
				if not links.any(func(l): return l.kind=="Zip line" and l.a==end and l.b==roof):
					link("Zip line",end,roof)
	roofs.append(roof)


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


func wall(body: Node2D, deck):
	var size: Vector2 = body.get_meta("wall_run_size")
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var normal := Vector2(axis.y,axis.x)
		var edge := normal*(size.dot(normal)*.5+.25)
		var side: Vector2 = axis*(size.dot(axis)*.5+.23)
		var a := stop(body.global_position+CB.tile_pos(edge.x-side.x,edge.y-side.y),deck)
		var b := stop(body.global_position+CB.tile_pos(edge.x+side.x,edge.y+side.y),deck)
		if clear(a) and clear(b):
			link("Wall run",a,b)
			return


func available(p) -> bool:
	return p and not p.dead and not p._vaulting and not director.arena and p.dash_timer<=0 and p.thrust_time<=0 and director.terrain.ride==Vector2.INF and director.phase in [director.Phase.FIGHT,director.Phase.CHEST]


func close_to(p, place: Dictionary) -> bool:
	return absf(p.height-place.lift)<16 and dist(p.global_position,place.pos)<=MAX_USE


func scan(p):
	var old: Vector2 = choices.front().a.pos if choices else Vector2.INF
	choices.clear()
	if not available(p):
		return
	for station in stations:
		if close_to(p,station):
			if not station.visited:
				station.visited = true
				p._say("STATION %02d DISCOVERED" % station.id,"orange")
			choices.append({"kind":"Subway","a":station,"b":station})
	for route in links:
		if close_to(p,route.a):
			choices.append(route)
		elif route.both and close_to(p,route.b):
			choices.append({"kind":route.kind,"a":route.b,"b":route.a})
	if not choices or choices.front().a.pos!=old or selected>=choices.size():
		selected = 0


func _physics_process(delta: float):
	var p = director._player()
	if not p:
		return
	if pending and not director.arena:
		for cell in pending:
			if is_instance_valid(cell):
				build(cell)
		pending.clear()
	if journey and not p._vaulting:
		journey = {}
	scan(p)
	time += delta
	queue_redraw()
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
			duration = .53
			arc = 98.
		"Elevator":
			duration = .88
		"Jump pad":
			duration = maxf(.52,duration)
			arc = 216.
		"Zip line":
			duration = clampf(duration*.76,.3,1.6)
			arc = 36.
			zip_line.depart(p,point(route.a),point(goal))
		"Grind":
			arc = 15.
	journey = route
	p.traverse_to(goal.pos,goal.deck,duration,arc,route.kind in ["Jump pad","Drop"],route.kind,route.a.pos)
	return true


func subway(origin: Dictionary) -> bool:
	var destinations := stations.filter(func(s): return s.visited and s!=origin)
	if not destinations:
		director._player()._say("DISCOVER ANOTHER STATION","orange")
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
		p._say("STATION BLOCKED","orange")
		return false
	director._relocate(place.pos,place.deck)
	p._say("STATION %02d" % place.id,"orange")
	return true


static func point(place: Dictionary) -> Vector2:
	return place.pos-Vector2.DOWN*place.lift


func _draw():
	if director.arena:
		return
	var view := get_viewport_rect().grow(140.)
	var camera := get_global_transform_with_canvas()
	for route in links:
		var a := point(route.a)
		var b := point(route.b)
		var color := Color(Colors[route.kind])
		if route.kind=="Zip line":
			var lift := Vector2.UP*zip_line.HEIGHT
			if view.intersects(Rect2(camera*(a+lift),Vector2.ONE).expand(camera*(b+lift))):
				zip_line.cable(self,a,b)
			continue
		if not view.intersects(Rect2(camera*a,Vector2.ONE).expand(camera*b)):
			continue
		var rise := Vector2.UP*({"Wall run":93.,"Grind":12.}.get(route.kind,0.) as float)
		if route.kind not in ["Jump pad","Drop"]:
			var from := a+rise
			var to := b+rise
			draw_line(from,to,Color("101028",.72),7,true)
			draw_line(from,to,Color(color,.25),13,true)
			draw_line(from,to,color,2.5,true)
			if route.kind=="Elevator":
				var normal := (to-from).normalized().orthogonal()
				for side in [-1,1]:
					draw_line(from+normal*side*16,to+normal*side*16,Color(color,.6),2,true)
				if not journey or journey.kind!="Elevator":
					lift_car(self,from,color)
			for i in 3:
				var t := fmod(time*.52+i*.333,1.)
				draw_line(from.lerp(to,t),from.lerp(to,minf(t+.035,1.)),Color.WHITE,3,true)
		marker(a,color,a.direction_to(b),route.kind)
		if route.both:
			marker(b,color,b.direction_to(a),route.kind)
	for stop in zip_line.docks:
		if view.has_point(camera*stop):
			draw_set_transform(stop,0,Vector2(1,.5))
			draw_arc(Vector2.ZERO,68,0,TAU,40,Color(Colors["Zip line"]),3,true)
			draw_set_transform(Vector2.ZERO)
	for station in stations:
		marker(point(station),Color(Colors.Subway),Vector2.UP,"M%02d" % station.id)


func lift_car(canvas: Node2D, pos: Vector2, tint: Color):
	var diamond := PackedVector2Array([pos+Vector2(-78,0),pos-Vector2(0,34),pos+Vector2(78,0),pos+Vector2(0,34),pos+Vector2(-78,0)])
	canvas.draw_polyline(diamond,Color("251d45"),12,true)
	canvas.draw_colored_polygon(diamond.slice(0,4),Color("3f3165"))
	canvas.draw_polyline(diamond,tint,3,true)
	for i in [-1,1]:
		var side := pos+Vector2(66*i,0)
		canvas.draw_line(side,side+Vector2.UP*45,Color("15162c"),10,true)
		canvas.draw_line(side,side+Vector2.UP*45,tint,4,true)


func marker(p: Vector2, color: Color, dir: Vector2, kind: String):
	draw_set_transform(p,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,53,Color("111128",.8))
	draw_circle(Vector2.ZERO,52,color,false,4,true)
	draw_arc(Vector2.ZERO,60,time*2,time*2+PI,22,color,2,true)
	draw_set_transform(Vector2.ZERO)
	if kind.begins_with("M"):
		draw_string(ThemeDB.fallback_font,p+Vector2(-54,8),kind,HORIZONTAL_ALIGNMENT_CENTER,108,22,color)
	else:
		var n := dir.orthogonal()*10
		for i in [-1,1]:
			var tip: Vector2 = p+dir*(6+i*9)
			draw_polyline([tip-dir*12+n,tip,tip-dir*12-n],color,4,true)


func _labels():
	var p = director._player()
	if not p or director.arena:
		return
	if journey:
		var at: Vector2 = p.global_position-Vector2.DOWN*(p.height+p._vault_lift)
		var tone := Color(Colors[journey.kind])
		if journey.kind=="Elevator":
			lift_car(screen,at,tone)
		elif journey.kind!="Zip line":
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
	if choices.size()>1:
		label += "    [C]  %d/%d" % [selected+1,choices.size()]
	var origin: Vector2 = p.global_position+Vector2(-240,100.-p.height)
	var accent := Color(Colors[route.kind])
	if route.kind!="Subway":
		var start := point(route.a)
		var delta := point(route.b)-start
		var heading := delta.normalized()
		var arrow := start+heading*(82.+sin(time*6.)*7.)
		screen.draw_polyline([arrow-heading*16+heading.orthogonal()*10,arrow,arrow-heading*16-heading.orthogonal()*10],accent,5,true)
	screen.draw_rect(Rect2(origin+Vector2(45,-26),Vector2(390,36)),Color("0d0b20",.92))
	screen.draw_rect(Rect2(origin+Vector2(45,-26),Vector2(5,36)),accent)
	var font := ThemeDB.fallback_font
	screen.draw_string_outline(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,480,20,6,Color("110d22"))
	screen.draw_string(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,480,20,Color(Colors[route.kind]))
