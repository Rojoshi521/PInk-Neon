extends CanvasLayer
## The tactical map owns pause only while open. All drawing and hit testing
## use the same logical coordinates, independent of display resolution.
const CB = preload("res://scripts/map/cell_builder.gd")
const PB = preload("res://scripts/map/piece_builder.gd")
const Patrol = preload("res://scripts/run/city_patrol.gd")
const Art = preload("res://scripts/run/city_symbols.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const SIZE := Vector2(1600,900)
const PANEL := Rect2(30,105,1116,683)
const MINT := Color("5df5db")
const PINK := Color("ff66ba")
const GOLD := Color("ffd876")
const SOFT := Color("b7aed3")
const INK := Color("0b0918")
const BORDER := Color("413655")
const WHITE := Color("fff6ff")
var mini
var root := Control.new()
var canvas := Control.new()
var backdrop := Control.new()
var pen := preload("res://scripts/run/city_cartography.gd").new()
var zoom := 1.
var fit := 1.
var center := Vector2.ZERO
var floor_id := -1
var selected: Node2D
var hover := {}
var terrain_cursor := Vector2.INF
var held := false
var origin := Vector2.ZERO
var previous := Vector2.ZERO
var message := ""
var actions := []
var font := ThemeDB.fallback_font


func _ready():
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	mini.trail.visible = false
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.draw.connect(func(): backdrop.draw_rect(Rect2(Vector2.ZERO,backdrop.size),INK))
	add_child(root)
	root.size = SIZE
	root.draw.connect(_interface)
	root.add_child(canvas)
	canvas.position = PANEL.position
	canvas.size = PANEL.size
	canvas.clip_contents = true
	var content := Control.new()
	content.name = "Drawing"
	canvas.add_child(content)
	content.size = PANEL.size
	content.draw.connect(_map.bind(content))
	backdrop.resized.connect(_resize)
	_resize()
	reset_view()
	selected = block_at(mini.actor.global_position)


func _resize():
	var scale_factor := minf(backdrop.size.x/SIZE.x,backdrop.size.y/SIZE.y)
	root.scale = Vector2.ONE*scale_factor
	root.position = (backdrop.size-SIZE*scale_factor)*.5


func reset_view():
	fit = minf((PANEL.size.x-150)/maxf(1.,mini.bounds.size.x),(PANEL.size.y-130)/maxf(1.,mini.bounds.size.y))
	zoom = 1.
	center = mini.bounds.get_center()
	refresh()


func refresh():
	root.queue_redraw()
	canvas.get_child(0).queue_redraw()


func close_map():
	mini.expanded = null
	get_tree().paused = false
	mini.visible = mini.show_map
	mini.trail.visible = mini.trail_on and not mini.pins.is_empty()
	mini.trail.queue_redraw()
	mini.symbols.queue_redraw()
	queue_free()


func project(point: Vector2,lift := 0.) -> Vector2:
	return PANEL.size*.5+(point-Vector2.DOWN*lift-center)*fit*zoom


func inverse(pixel: Vector2) -> Vector2:
	return center+(pixel-PANEL.size*.5)/(fit*zoom)


func magnify(factor: float, pixel: Vector2):
	var anchor := inverse(pixel)
	zoom = clampf(zoom*factor,.55,24.)
	center += anchor-inverse(pixel)
	refresh()


func _input(event: InputEvent):
	if is_queued_for_deletion():
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:
			return
		match event.physical_keycode:
			KEY_M,KEY_ESCAPE:
				close_map()
				return
			KEY_EQUAL,KEY_KP_ADD: magnify(1.3,PANEL.size*.5)
			KEY_MINUS,KEY_KP_SUBTRACT: magnify(1./1.3,PANEL.size*.5)
			KEY_0,KEY_HOME: reset_view()
			KEY_PAGEUP,KEY_BRACKETRIGHT: floor_id = clampi(floor_id+1,-1,6)
			KEY_PAGEDOWN,KEY_BRACKETLEFT: floor_id = maxi(-1,floor_id-1)
			KEY_T: action("Trail")
			KEY_DELETE,KEY_BACKSPACE: action("Remove")
			KEY_TAB: action("Next")
			KEY_SPACE: action("Center")
			KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP:
				center += {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[event.physical_keycode]*85./(fit*zoom)
		hover = {}
		terrain_cursor = Vector2.INF
		refresh()
	elif event is InputEventMouse:
		get_viewport().set_input_as_handled()
		var mouse: Vector2 = (event.position-root.position)/root.scale
		var local := mouse-PANEL.position
		terrain_cursor = local if PANEL.has_point(mouse) and not held else Vector2.INF
		if event is InputEventMouseMotion:
			if held and mouse.distance_to(origin)>5:
				center -= (mouse-previous)/(fit*zoom)
				hover = {}
			elif PANEL.has_point(mouse):
				hover = nearest(local)
			else:
				hover = {}
			previous = mouse
			refresh()
			return
		if not event is InputEventMouseButton:
			return
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:
				if held and mouse.distance_to(origin)<=5 and PANEL.has_point(mouse):
					inspect(local,false)
				held = false
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			for item in actions:
				if item.rect.has_point(mouse):
					action(item.id)
					return
		if not PANEL.has_point(mouse):
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: magnify(1.22,local)
			MOUSE_BUTTON_WHEEL_DOWN: magnify(1./1.22,local)
			MOUSE_BUTTON_LEFT:
				held = true
				origin = mouse
				previous = mouse
			MOUSE_BUTTON_RIGHT: inspect(local,true,event.shift_pressed)



func action(id: String):
	message = ""
	match id:
		"Close":
			close_map()
			return
		"Center":
			center = mini.actor.global_position-Vector2.DOWN*mini.actor.height
		"Fit": reset_view()
		"Trail": mini.trail_on = not mini.trail_on
		"Remove":
			if mini.pins:
				mini.pins.pop_front()
				mini.repath()
		"Next":
			if mini.pins:
				mini.pins.append(mini.pins.pop_front())
				mini.repath()
				center = mini.CityPath.screen(mini.pins[0])
		"Zoom in": magnify(1.3,PANEL.size*.5)
		"Zoom out": magnify(1./1.3,PANEL.size*.5)
		_:
			floor_id = int(id)
	hover = {}
	refresh()


func block_at(pos: Vector2):
	if mini.arena_id:
		return mini.director.arena
	var grid := Patrol.block(pos)
	for block in mini.blocks:
		if block.get_meta("grid")==grid:
			return block
	return null


func marker_pos(m: Dictionary) -> Vector2:
	var at := project(m.pos,m.lift)
	var here := project(mini.actor.global_position,mini.actor.height)
	if matches(mini.actor.height) and at.distance_to(here)<25:
		if m.kind in ["exit","chest","supply","objective"]:
			return here+Vector2(0,32)
		if m.kind in ["secret","district","shop","subway","station"]:
			return here+Vector2(0,-32)
	return at


func nearest(pixel: Vector2) -> Dictionary:
	var best := 17.
	var found := {}
	for m in mini.marks:
		if matches(m.lift):
			var d := marker_pos(m).distance_to(pixel)
			if d<best:
				best = d
				found = m
	return found


func matches(lift: float) -> bool:
	return floor_id<0 or roundi(lift/CB.Elevation.STEP)==floor_id


func pick(pixel: Vector2) -> Dictionary:
	var q := inverse(pixel)
	# Invert the actual projected ramp parallelogram, including its rise.
	for index in range(mini.blocks.size()-1,-1,-1):
		var block: Node2D = mini.blocks[index]
		var surfaces: Array = mini._surfaces(block)
		surfaces.reverse()
		for deck in surfaces:
			var art = deck.get_node("Sprite")
			var uv := Transform2D(art.top[1]-art.top[0],art.top[3]-art.top[0],art.top[0])
			if absf(uv.determinant())<.001:
				continue
			var unit: Vector2 = uv.affine_inverse()*art.to_local(q)
			if Rect2(0,0,1,1).has_point(unit):
				var local: Vector2 = art.base[0]+(art.base[1]-art.base[0])*unit.x+(art.base[3]-art.base[0])*unit.y
				var place: Dictionary = mini.director.routes.stop(deck.to_global(local),deck)
				if place.lift>=0 and matches(place.lift):
					return place
		var lift: float = block.get_meta("piece",{}).get("base_level",0)*CB.Elevation.STEP
		var pos := q+Vector2.DOWN*lift
		if matches(lift) and Geometry2D.is_point_in_polygon(block.to_local(pos),mini._outline()):
			var ground: Dictionary = mini.route.floor_at(pos)
			if absf(ground.lift-lift)<2:
				return ground
	return {}


func inspect(pixel: Vector2,place_pin: bool,append := false):
	message = ""
	var mark := nearest(pixel)
	var place := pick(pixel)
	if mark:
		# A symbol below a bridge belongs to the floor that owns it.
		var base: Dictionary = mini.route.floor_at(mark.pos)
		if absf(base.lift-mark.lift)<2.:
			place = base
		else:
			var owner_block = block_at(mark.pos)
			for surface in mini._surfaces(owner_block) if owner_block else []:
				if absf(surface.height_at(mark.pos)-mark.lift)<1.:
					place = mini.director.routes.stop(mark.pos,surface)
					break
	if not place:
		message = "Choose a visible floor"
	else:
		selected = block_at(place.pos)
		if place_pin:
			if not mini.pin(place,append):
				message = "No walkable surface here"
	refresh()


func text(canvas_item: CanvasItem, pos: Vector2, value: String, size := 18, color := WHITE,width := -1,align := HORIZONTAL_ALIGNMENT_LEFT):
	canvas_item.draw_string(font,pos,value,align,width,size,color)


func button(id: String,label: String,x: float,y: float,w: float,active := false):
	var rect := Rect2(x,y,w,40)
	actions.append({"id":id,"rect":rect})
	root.draw_rect(rect,MINT if active else Color("201932"))
	root.draw_rect(rect,MINT if active else BORDER,false,1.)
	text(root,Vector2(x,y+27),label,17,INK if active else WHITE,w,HORIZONTAL_ALIGNMENT_CENTER)


func _interface():
	actions.clear()
	root.draw_rect(Rect2(30,32,6,48),PINK)
	root.draw_string(Metro.font(),Vector2(56,69),"CITY MAP" if not mini.arena_id else "ARENA MAP",HORIZONTAL_ALIGNMENT_LEFT,-1,34,WHITE)
	text(root,Vector2(303,65),"ROUND %02d" % Run.round_num,18,PINK)
	text(root,Vector2(495,65),"FLOOR",16,SOFT)
	button("-1","ALL",575,39,69,floor_id==-1)
	for i in 7:
		button(str(i),"L%d"%i,652+i*62,39,55,floor_id==i)
	button("Center","Center",1170,39,113)
	button("Fit","Fit",1294,39,80)
	button("Close","M    CLOSE",1385,39,181)
	root.draw_rect(PANEL.grow(1),BORDER)
	root.draw_rect(Rect2(1168,105,398,683),Color("151126"))
	root.draw_rect(Rect2(1168,105,398,683),BORDER,false,1.)
	_details()
	button("Zoom out","−",30,810,50)
	button("Zoom in","+",89,810,50)
	text(root,Vector2(158,838),"%d%%"%roundi(100*zoom),18,MINT)
	text(root,Vector2(250,838),"Drag to pan     /     Wheel to zoom     /     Click to inspect     /     Right-click to mark",19,WHITE)
	text(root,Vector2(250,872),"Shift + right-click to add     •     Tab cycles waypoints     •     [ ] change floor     •     Esc closes",16,SOFT)
	button("Trail","T   TRAIL  "+("ON" if mini.trail_on else "OFF"),1168,810,158,mini.trail_on)
	button("Next","Next",1336,810,94)
	button("Remove","Remove",1440,810,126)


func _details():
	var d = mini.director
	var x := 1191
	text(root,Vector2(x,141),"CURRENT OBJECTIVE",16,PINK)
	var objective := "Clear the wave  /  %d left" % d.alive.size()
	if d.phase==d.Phase.CHEST:
		objective = "Use the exit" if d.chest and d.chest.exit_only else "Open the chest"
	elif d.districts.active!="":
		objective = d.districts.DATA[d.districts.active][5]
	elif d.arena:
		objective = "Defeat the boss"
	elif d.stations.encounter!="":
		objective = "Complete station encounter"
	text(root,Vector2(x,176),objective,clampi(floori(20.*350./maxf(1.,font.get_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)),13,21),WHITE,352)
	root.draw_line(Vector2(x,199),Vector2(1542,199),BORDER)
	text(root,Vector2(x,233),"LOCATION",16,MINT)
	if selected:
		var data: Dictionary = selected.get_meta("piece",{})
		var title := "Arena"
		var extra := "Isolated arena"
		if not mini.arena_id:
			var grid: Vector2i = selected.get_meta("grid")
			title = CB.CellDB.THEMES[data.theme][0] if data.get("kind")=="Standard" else str(data.get("kind","Block")).to_upper()
			if data.has("location"):
				title = data.location.to_upper()
			if data.get("kind")=="Landmark":
				title = "STAR ARCADE"
			extra = "%d, %d   /   L%d   /   %s" % [grid.x,grid.y,data.base_level,"Visited" if mini.visited.has(grid) else "Unvisited"]
			if data.has("rarity"):
				extra += "   /   " + data.rarity
			if data.get("perks",{}).has("shops"):
				title = "SHOPPING DISTRICT"
			if data.has("district_names"):
				title = data.location.to_upper()+"  /  "+" + ".join(data.district_names)
		elif d.districts.active!="":
			title = d.districts.DATA[d.districts.active][0]
		var title_width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		text(root,Vector2(x,269),title,mini(24,floori(24.*350./maxf(1.,title_width))),WHITE,352)
		text(root,Vector2(x,300),extra,18,SOFT,350)
		var seen := {}
		for m in mini.marks:
			if not Art.hostile(m.kind) and block_at(m.pos)==selected:
				seen[m.name] = m.kind
		if not seen:
			text(root,Vector2(x,340),"No marked services or items",17,SOFT)
		var i := 0
		for title_key in seen:
			if i==3:
				break
			Art.icon(root,Vector2(x+10,334+i*29),seen[title_key],true)
			text(root,Vector2(x+32,340+i*29),title_key,17,WHITE,310)
			i += 1
	root.draw_line(Vector2(x,420),Vector2(1542,420),BORDER)
	text(root,Vector2(x,454),"WAYPOINTS   /   %d" % mini.pins.size(),16,PINK)
	var status := "Right-click a destination"
	var next := "Solid path   Walk     /     Dashes   Transit"
	if mini.pins:
		status = "No accessible route"
		next = "Try another floor or open a shortcut"
		if mini.reachable:
			status = "Route  /  %.1f tiles" % (mini.route.distance/CB.tile_pos(1,0).length())
			next = "Walk to destination"
			for leg in mini.route.legs:
				if leg.mode!="Walk":
					next = "Next connection   /   "+leg.mode
					break
	text(root,Vector2(x,490),message if message!="" else status,20,GOLD if message else WHITE,350)
	text(root,Vector2(x,522),next,17,SOFT,350)
	root.draw_line(Vector2(x,546),Vector2(1542,546),BORDER)
	text(root,Vector2(x,580),"MAP KEY",16,MINT)
	var key := {"enemy":"Enemy","elite":"Elite","boss":"Boss","loot":"Pickup","chest":"Chest","shop":"Station","subway":"Subway","district":"District","hazard":"Hazard","pin":"Waypoint"}
	var index := 0
	for kind in key:
		var p := Vector2(x+12+178*(index%2),610+32*(index/2))
		var exit_marker: bool = kind=="chest" and d.chest and d.chest.exit_only
		Art.icon(root,p,"exit" if exit_marker else kind,true)
		text(root,p+Vector2(23,6),"Exit" if exit_marker else key[kind],17,WHITE)
		index += 1
	text(root,Vector2(x,772),"+   Open connection       ✓   Visited",16,SOFT)


func _map(c: Control):
	c.draw_rect(Rect2(Vector2.ZERO,PANEL.size),Color("100e20"))
	for x in 24:
		for y in 15:
			c.draw_circle(Vector2(16+48*x,15+48*y),1.3,Color("342948"))
	pen.draw(mini,c,self,floor_id)
	pen.features(c,mini,floor_id)
	if not mini.arena_id:
		_connections(c)
	mini.draw_route(c,self,4.)
	var here := project(mini.actor.global_position,mini.actor.height)
	for mark in mini.marks:
		if not matches(mark.lift):
			continue
		var p := marker_pos(mark)
		var actual := project(mark.pos,mark.lift)
		if actual!=p:
			c.draw_line(actual,p,GOLD,1.5,true)
		if mark.get("primary",false):
			Art.objective(c,p,15.)
		var arrow := signi(roundi((mark.lift-mini.actor.height)/CB.Elevation.STEP)) if Art.hostile(mark.kind) else 0
		Art.icon(c,p,mark.kind,true,arrow)
	for i in mini.pins.size():
		var pin: Dictionary = mini.pins[i]
		if not matches(pin.lift):
			continue
		var at := project(pin.pos,pin.lift)
		Art.icon(c,at,"pin",true)
		text(c,at+Vector2(13,-9),str(i+1),18,PINK)
	if matches(mini.actor.height):
		Art.player(c,here,mini.actor.facing_vector())
	else:
		c.draw_circle(here,10.,Color("ffffff75"),false,2.)
	if hover and matches(hover.lift):
		var at := marker_pos(hover)
		var tip := "%s   /   L%d" % [hover.name,roundi(hover.lift/CB.Elevation.STEP)]
		var width := font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+24
		var loc := (at+Vector2(14,-52)).clamp(Vector2(8,8),PANEL.size-Vector2(width+8,44))
		c.draw_rect(Rect2(loc,Vector2(width,36)),INK)
		c.draw_rect(Rect2(loc,Vector2(width,36)),MINT,false,1.)
		text(c,loc+Vector2(12,24),tip,17)
	elif terrain_cursor.is_finite():
		pen.details.tooltip(c,terrain_cursor,Rect2(Vector2.ZERO,PANEL.size).grow(-5))


func _connections(c: Control):
	var layout = mini.director.layout
	for block in mini.blocks:
		var grid: Vector2i = block.get_meta("grid")
		var piece: Dictionary = layout.pieces[grid]
		var lift: float = piece.base_level*CB.Elevation.STEP
		var mid := project(block.global_position+CB.tile_pos(3,3),lift)
		if selected==block:
			var ring := PackedVector2Array()
			for corner in mini._outline():
				ring.append(project(block.global_position+corner,lift))
			ring.append(ring[0])
			c.draw_polyline(ring,PINK,3,true)
		if mini.visited.has(grid) and matches(lift):
			var v := mid+Vector2(0,clampf(330.*fit*zoom,14,45))
			c.draw_circle(v,10,INK)
			c.draw_polyline([v+Vector2(-6,0),v+Vector2(-2,4),v+Vector2(6,-4)],MINT,2.5,true)
		var code := PB.levels(piece)
		for j in layout.JOINS:
			if layout.has_piece(grid+j[0]) or not (PB.segment_open(piece,j[1],0) or PB.segment_open(piece,j[1],1)):
				continue
			var level := int(code[CB.CellDB.Network.SIDES.find(j[1])])
			if floor_id!=-1 and level!=floor_id:
				continue
			var side: Vector2 = CB.tile_pos(j[0].x,j[0].y)
			var edge := project(block.global_position+CB.tile_pos(3,3)+side*3.5,level*CB.Elevation.STEP)
			var end := edge+side.normalized()*28
			c.draw_dashed_line(edge,end,MINT,1.5,4.)
			c.draw_circle(end,9,INK)
			text(c,end+Vector2(-6,6),"+",18,MINT)
