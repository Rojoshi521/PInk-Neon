extends Node2D
const Metro = preload("res://scripts/metro_ui.gd")
## Positions in the city are already projected at 2:1. Lift each corner by
## the same vertical offset used in the world, then scale both axes equally.
const CB = preload("res://scripts/map/cell_builder.gd")
const SIZE := Vector2(348,244)
const CENTER := Vector2(174,135)
const INK := Color("#0b081a")
const CYAN := Color("#56ede4")
const GOLD := Color("#ffda60")
const PINK := Color("#ff579f")
@onready var director = $"../../CellDirector"
@onready var actor = $"../../Player"
@onready var world = $"../../World"
# Bake terrain and route stops together. Light colors and actors stay live.
var permanent := {}
var last_revision := -1
var last_links := -1
var last_stations := -1
var last_machines := -1
var terrain := Node2D.new()
var atlas := SubViewport.new()
var brush := Node2D.new()
var sheet := Sprite2D.new()
var visits := Node2D.new()
var piece_count := -1
var arena_id := 0
var bounds := Rect2()
var zoom := 1.0
var show_map := true
var blocks := []

const Art = preload("res://scripts/run/city_symbols.gd")
const MapInk = preload("res://scripts/run/city_cartography.gd")
const CityPath = preload("res://scripts/run/city_path.gd")
const Atlas = preload("res://scripts/run/city_atlas.gd")
const CLIP := Rect2(0,32,348,212)
const Layout = preload("res://scripts/run/minimap_markers.gd")
const DENSE_BLOCKS := 9
const STREET_WIDTH := 126.
var visited := {}
var marks := []
var pins := []
var city_pins := []
var expanded
var route := CityPath.new()
var reachable := false
var trail_on := true
var trail := Node2D.new()
var factor := 1.
var auto_zoom := true
var street_zoom := 1.
var focus := Vector2.ZERO
var painted_focus := Vector2.ZERO
var symbols := Node2D.new()
var tooltip := Node2D.new()
var pointer_position := Vector2.INF
var pen := MapInk.new()
var timer := 0.
var last_pos := Vector2.INF
var last_nav := -1
var displayed_level := -1
var next_sample := 0.


func _ready():
	var clip := Control.new()
	clip.position = CLIP.position
	clip.size = CLIP.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	for item in [terrain,symbols]:
		item.position = -CLIP.position
		clip.add_child(item)
	terrain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	atlas.disable_3d = true
	atlas.transparent_bg = true
	atlas.gui_disable_input = true
	atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(atlas)
	atlas.add_child(brush)
	pen.begin(brush,self)
	brush.draw.connect(_paint_ground)
	sheet.centered = false
	sheet.texture = atlas.get_texture()
	terrain.add_child(sheet)
	terrain.add_child(visits)
	visits.draw.connect(_paint_visits)
	symbols.draw.connect(_markers)
	add_child(tooltip)
	tooltip.draw.connect(_draw_tooltip)
	get_window().mouse_exited.connect(func(): pointer_position = Vector2.INF)
	trail.z_as_relative = false
	trail.z_index = 1
	trail.draw.connect(_trail)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	trail.material = mat
	director.add_child(trail)


func _unhandled_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_M:
			if is_instance_valid(expanded):
				expanded.close_map()
			elif event.shift_pressed:
				show_map = not show_map
			elif not get_tree().paused and not actor.dead and director.phase in [director.Phase.FIGHT,director.Phase.CHEST]:
				refresh()
				if route.sync(director):
					repath()
				expanded = Atlas.new()
				expanded.mini = self
				visible = false
				get_parent().add_child(expanded)
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			_step_zoom(event.physical_keycode==KEY_BRACKETRIGHT)
		KEY_T:
			trail_on = not trail_on
			trail.queue_redraw()
		_:
			return
	get_viewport().set_input_as_handled()


func _step_zoom(closer: bool):
	# The street view is always one step from the full-city view.
	if closer:
		if factor==1. and street_zoom>1.:
			set_zoom(street_zoom,true)
		elif factor<8.:
			set_zoom(factor*2.)
	elif factor<=street_zoom:
		set_zoom(1.,street_zoom==1.)
	elif factor*.5<=street_zoom:
		set_zoom(street_zoom,true)
	else:
		set_zoom(factor*.5)


func set_zoom(value: float, automatic := false):
	auto_zoom = automatic
	factor = clampf(value,1.,8.)
	focus = actor.global_position-Vector2.DOWN*actor.height
	_repaint()
	symbols.queue_redraw()
	queue_redraw()


func _repaint():
	# Bound memory even at maximum zoom. A larger scale keeps thin edges crisp.
	var extent := (bounds.size*zoom*factor+Vector2.ONE*64.).ceil()
	var scale_px := minf(2.,2688./maxf(extent.x,extent.y))
	atlas.size = Vector2i((extent*scale_px).ceil())
	sheet.scale = Vector2.ONE/scale_px
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	brush.queue_redraw()


func _paint_ground():
	painted_focus = focus
	terrain.position = -CLIP.position
	pen.details.region_offset = Vector2.ZERO
	sheet.position = project(bounds.position)-Vector2.ONE*32.
	# Apply the projection in this draw pass. A node transform set here can
	# arrive a frame too late for a viewport that updates only once.
	brush.draw_set_transform(-sheet.position/sheet.scale,0.,Vector2.ONE/sheet.scale)
	pen.draw(self,brush,self)
	pen.travel(brush,self,-1,dense_city())
	pen.details.travel_icons = pen.details.icons
	pen.details.icons = []
	visits.queue_redraw()


# Entering a street changes a translucent diamond and a checkmark. Keep
# the terrain viewport and the tooltip coordinates intact while moving.
func _paint_visits():
	for grid in visited:
		if not pen.visit_regions.has(grid):
			continue
		var top: PackedVector2Array = pen.visit_regions[grid]
		visits.draw_colored_polygon(top,Color("3fedce13"))
		if not dense_city():
			var v := (top[0]+top[2])*.5
			visits.draw_polyline([v+Vector2(-5,0),v+Vector2(-2,3),v+Vector2(5,-4)],CYAN,2,true)


func _process(delta: float):
	position = Vector2(get_viewport_rect().size.x-SIZE.x-24,74)
	var live: bool = director.phase in [director.Phase.FIGHT,director.Phase.CHEST]
	visible = live and show_map and not is_instance_valid(expanded)
	trail.visible = live and trail_on and not pins.is_empty() and not is_instance_valid(expanded)
	if not live:
		return
	timer -= delta
	next_sample -= delta
	# Refresh icons and terrain panning together. Force a fresh map on a transition.
	if next_sample>0. and piece_count==director.order.size() and arena_id==(director.arena.get_instance_id() if director.arena else 0):
		return
	next_sample = 1./30.
	refresh()
	if pins and not actor._vaulting:
		if actor.global_position.distance_to(pins[0].pos)<68. and absf(actor.height-pins[0].lift)<28.:
			pins.pop_front()
			repath()
		elif timer<=0 and (actor.global_position.distance_to(last_pos)>46 or route.sync(director)):
			repath()
	if timer<=0:
		timer = .38
	if trail.visible:
		trail.queue_redraw()
	if visible:
		var level := roundi(actor.height/CB.Elevation.STEP)
		if level!=displayed_level:
			displayed_level = level
			queue_redraw()
		symbols.queue_redraw()
		tooltip.queue_redraw()


func _input(event: InputEvent):
	# Observe the same viewport coordinates as aiming without claiming input.
	if event is InputEventMouseMotion:
		pointer_position = event.position


func _draw_tooltip():
	if not pointer_position.is_finite():
		return
	var mouse := get_global_transform_with_canvas().affine_inverse()*pointer_position
	if CLIP.has_point(mouse):
		var screen := Rect2(-position,get_viewport_rect().size).grow(-10)
		pen.details.tooltip(tooltip,mouse,screen)


func refresh():
	var key: int = director.arena.get_instance_id() if director.arena else 0
	if key!=arena_id or piece_count!=director.order.size():
		if key!=arena_id:
			if not arena_id:
				city_pins = pins
			pins = [] if key else city_pins
		arena_id = key
		piece_count = director.order.size()
		_rebuild()
		repath()
	var iteration := NavigationServer2D.map_get_iteration_id(get_world_2d().navigation_map)
	var revision: int = director.terrain.revision
	var links: int = director.routes.links.size()
	if last_nav!=iteration or last_links!=links or last_revision!=revision:
		last_nav = iteration
		last_links = links
		last_revision = revision
		permanent.clear()
		_repaint()
		if pins:
			repath()
	var here := preload("res://scripts/run/city_patrol.gd").block(actor.global_position)
	if not arena_id and not actor._vaulting and director.layout.has_piece(here) and not visited.has(here):
		visited[here] = true
		visits.queue_redraw()
	var center: Vector2 = actor.global_position-Vector2.DOWN*actor.height
	if factor>1.:
		focus = center
		# Pan the cached drawing and its hit regions together. Rebuilding all
		# the city's terrain polygons on every step is costly in a long run.
		pen.details.region_offset = (painted_focus-focus)*zoom*factor
		terrain.position = -CLIP.position+pen.details.region_offset
	if permanent.is_empty() or last_stations!=director.routes.stations.size() or last_machines!=director.stations.machines.size():
		last_stations = director.routes.stations.size()
		last_machines = director.stations.machines.size()
		permanent = Art.permanent(director)
	marks = Art.collect(director,permanent)


func repath():
	route.legs.clear()
	reachable = false
	last_pos = actor.global_position
	if pins:
		route.sync(director)
		reachable = route.find(actor,pins[0])
	trail.queue_redraw()


func pin(place: Dictionary, append := false) -> bool:
	route.sync(director)
	var goal := route.snap(place)
	if not goal:
		return false
	if not append:
		pins.clear()
	pins.append(goal)
	repath()
	return true


func _rebuild() -> void:
	permanent.clear()
	blocks.clear()
	if arena_id:
		blocks.append(director.arena)
	else:
		for piece in world.get_children():
			if piece.has_meta("grid"):
				blocks.append(piece)
	blocks.sort_custom(func(a,b): return a.global_position.y < b.global_position.y)
	var first := true
	for block in blocks:
		var origin: Vector2 = block.global_position
		var high: float = block.get_meta("piece",{}).get("base_level",0) * CB.Elevation.STEP
		for corner in _outline():
			var at: Vector2 = origin + corner
			bounds = Rect2(at, Vector2.ZERO) if first else bounds.expand(at)
			first = false
			bounds = bounds.expand(at - Vector2(0,high))
		for surface in _surfaces(block):
			for point in surface.get_node("Sprite").top:
				bounds = bounds.expand(surface.get_node("Sprite").to_global(point))
	zoom = minf((SIZE.x-36)/maxf(1,bounds.size.x), (SIZE.y-64)/maxf(1,bounds.size.y))
	var block_width := CB.TILE_W*2.*CB.CellDB.Network.SIZE*zoom
	street_zoom = 1.
	if dense_city() and block_width<82.:
		street_zoom = clampf(STREET_WIDTH/block_width,1.,8.)
	set_zoom(street_zoom if auto_zoom else factor,auto_zoom)


func dense_city() -> bool:
	return not arena_id and piece_count>=DENSE_BLOCKS


func _outline() -> PackedVector2Array:
	return CB.outline(CB.CellDB.BossCells.SIZE if arena_id else CB.CellDB.Network.FULL)

func _surfaces(block: Node) -> Array:
	var list := []
	for part in block.find_children("Elevation*", "Node2D", true, false):
		if part.is_in_group("elevation"):
			list.append(part)
	list.sort_custom(func(a,b): return a.global_position.y < b.global_position.y)
	return list

func project(point: Vector2,lift := 0.) -> Vector2:
	var center := bounds.get_center() if factor==1. else focus
	return CENTER+(point-Vector2.DOWN*lift-center)*zoom*factor


func _draw():
	Metro.frame(self,Rect2(Vector2.ZERO,SIZE),10)
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("785ea7"),false,1.5)
	draw_rect(Rect2(0,0,SIZE.x,32),Color("261a3a"))
	draw_rect(Rect2(0,0,5,32),PINK)
	var title := ("DISTRICT" if director.districts.active!="" else "ARENA") if arena_id else "CITY"
	draw_string(Metro.font(),Vector2(14,22),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(109,22),"L%d" % roundi(actor.height/CB.Elevation.STEP),HORIZONTAL_ALIGNMENT_LEFT,-1,16,CYAN)
	var scale_label := ("%.1fx" if factor!=floorf(factor) else "%dx") % factor
	if auto_zoom and factor>1.:
		scale_label = "AUTO"
	draw_string(font,Vector2(158,22),"[ ]  "+scale_label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,GOLD)
	draw_string(font,Vector2(249,22),"[M]  MAP",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("d3bfe8"))


func _markers():
	if not is_instance_valid(actor):
		return
	var here := project(actor.global_position,actor.height)
	var dense := dense_city()
	if dense:
		symbols.draw_rect(CLIP,Color(INK,.22 if factor>1. else .36))
	pen.features(symbols,self,-1,CLIP if dense else Rect2(),true)
	draw_route(symbols,self,2.)
	for item in Layout.arrange(self):
		var m: Dictionary = item.mark
		var at: Vector2 = item.at
		var tint := Color(Art.COLORS[m.kind])
		var hostile := Art.hostile(m.kind)
		var level := 0
		if hostile and absf(m.lift-actor.height)>CB.Elevation.STEP*.5:
			level = signi(roundi(m.lift-actor.height))
		if item.outside:
			pointer(at,item.dir,tint)
		elif hostile and not item.dot:
			var onscreen := get_viewport_rect().has_point(actor.get_global_transform_with_canvas()*(m.pos-actor.global_position-Vector2.DOWN*(m.lift+65)))
			if not onscreen:
				pointer(at,item.dir,tint)
		if item.pos!=at and not item.outside:
			symbols.draw_line(item.pos,at,INK,4.,true)
			symbols.draw_line(item.pos,at,tint,1.5,true)
		if m.get("primary",false):
			Art.objective(symbols,at,10.)
		if item.dot and not level:
			symbols.draw_circle(at,4.5 if hostile else 3.7,INK)
			if m.kind=="hole":
				symbols.draw_circle(at,2.7,tint,false,1.4,true)
			elif m.kind=="station":
				symbols.draw_rect(Rect2(at-Vector2.ONE*4.,Vector2.ONE*8.),INK)
				symbols.draw_rect(Rect2(at-Vector2.ONE*3.,Vector2.ONE*6.),tint,false,1.5)
			else:
				if m.has("scrap"):
					tint = GOLD
				symbols.draw_circle(at,3.2 if hostile else 2.4,tint)
		else:
			Art.icon(symbols,at,m.kind,false,level)
		if not hostile:
			pen.details.marker(at,m,tint,5. if item.dot else 8.)
	Art.player(symbols,here,actor.facing_vector())


static func edge(start: Vector2,dir: Vector2,rect: Rect2) -> Vector2:
	var t := INF
	if absf(dir.x)>.0001:
		t = ((rect.end.x if dir.x>0 else rect.position.x)-start.x)/dir.x
	if absf(dir.y)>.0001:
		t = minf(t,((rect.end.y if dir.y>0 else rect.position.y)-start.y)/dir.y)
	return start+dir*t if is_finite(t) else start


func pointer(at: Vector2,dir: Vector2,color: Color):
	var n := dir.orthogonal()*5
	symbols.draw_colored_polygon([at+dir*14,at+dir*8+n,at+dir*8-n],color)


func draw_route(c: CanvasItem,view,width: float):
	for leg in route.legs:
		var path := PackedVector2Array()
		for point in leg.path:
			path.append(view.project(point))
		if path.size()<2:
			continue
		if leg.mode=="Walk":
			c.draw_polyline(path,INK,width+2,true)
			c.draw_polyline(path,CYAN,width,true)
		else:
			c.draw_dashed_line(path[0],path[-1],PINK,width,6.)
			c.draw_circle(path[0],width+1,PINK)


func _trail():
	if not trail_on or not pins or not reachable:
		return
	var dest := CityPath.screen(pins[0])
	var offset := fmod(Time.get_ticks_msec()*.075,74.)
	for leg in route.legs:
		if leg.mode!="Walk":
			dest = leg.path[0]
			var key := "F" if leg.mode in ["Air vent","Manhole","Neon rail"] else "V"
			if key=="V" and director.routes.choices and director.routes.choices[director.routes.selected].kind==leg.mode:
				break
			var label := "[%s]  %s" % [key,leg.mode.to_upper()]
			var text_at := dest+Vector2(-135,-45)
			trail.draw_string_outline(ThemeDB.fallback_font,text_at,label,HORIZONTAL_ALIGNMENT_CENTER,270,19,5,INK)
			trail.draw_string(ThemeDB.fallback_font,text_at,label,HORIZONTAL_ALIGNMENT_CENTER,270,19,PINK)
			break
		for i in range(1,leg.path.size()):
			var a: Vector2 = leg.path[i-1]
			var b: Vector2 = leg.path[i]
			var dir := a.direction_to(b)
			var n := dir.orthogonal()*7
			var span := a.distance_to(b)
			while offset<span:
				var pt := a+dir*offset
				var chev := PackedVector2Array([pt+n-dir*10,pt,pt-n-dir*10])
				trail.draw_polyline(chev,INK,6,true)
				trail.draw_polyline(chev,CYAN,3,true)
				offset += 74.
			offset -= span
	trail.draw_set_transform(dest,0,Vector2(1,.5))
	trail.draw_circle(Vector2.ZERO,48.,PINK,false,5,true)
	trail.draw_set_transform(Vector2.ZERO)
