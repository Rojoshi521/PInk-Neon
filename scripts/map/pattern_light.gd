extends "res://scripts/lamp_colors.gd"
## The fixture controls power and hue. Fields handle the actual light cast
## on the street, on a landing, or on each segment of a sloping bridge.
const Catalog = preload("res://scripts/map/light_patterns.gd")
const Grid = preload("res://scripts/map/cell_grid.gd")
const Elevation = Catalog.Elevation
const Graphics = preload("res://scripts/graphics.gd")
static var glow: GradientTexture2D
const Field = preload("res://scripts/map/light_field.gd")
const UNIT := 2.55
var _coverage: Rect2
var _visual: Rect2
var kind: String
var fields: Array[Field] = []
var tile: Vector2
var _time := 0.0
var _elapsed := 0.0
var _power := 0.
var _fx := Node2D.new()
var _parts: Array[Sprite2D] = []
const WALLS := ["Light Fins","Horizon","Equalizer","Corner Pocket"]
var recessed := false
var _deck := false
var _stale := false


func setup(pr: Array, lift: float) -> void:
	kind = pr[0]
	tile = Vector2(pr[1],pr[2])
	mount_lift = lift
	position = Grid.project(tile.x,tile.y)-Vector2.DOWN*lift
	mirrored = pr[4]
	atlas_light = true
	_deck = Catalog.NAMES.find(kind)>=14
	var sprite := Catalog.sprite(kind)
	sprite.name = "Sprite"
	add_child(sprite)
	# A circular PointLight would spill into the safe gaps. Use the standard
	# energy/color controller and draw the actual light through the masks.
	var light := PointLight2D.new()
	light.name = "Light"
	light.enabled = false
	add_child(light)
	_fx.name = "Motion"
	_fx.scale.x = -1. if mirrored else 1.
	_fx.draw.connect(_draw_motion)
	add_child(_fx)
	var parts: Array = {"Night Watch":["Search"],"Fireflies":["Drone","Drone","Drone"],
		"Switchback":["Horn","Horn"],"Dance Floor":["Cube"]}.get(kind,[])
	for key in parts:
		var part := Catalog.sprite(key)
		part.material = sprite.material
		_fx.add_child(part)
		_parts.append(part)
	_add_target()
	if pr.back() is Dictionary and pr.back().has("hue"):
		colours.assign([pr.back().hue])


func _add_target() -> void:
	var hitbox := Area2D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	add_child(hitbox)
	var height := 72. if _deck else (180. if kind=="Fireflies" else 340.)
	var posts := [Vector2.ZERO]
	if kind=="Tollgate":
		posts = [Grid.project(0,1.22),Grid.project(0,-1.22)]
	if kind in WALLS:
		posts.clear()
		for k in 9:
			var d := k*.57
			if kind=="Corner Pocket":
				posts.append(Grid.project(d,0))
				posts.append(Grid.project(0,d))
			else:
				posts.append(Grid.project(d-2.28,0) if kind=="Horizon" else Grid.project(0,d-2.28))
		height = 205.
	for p in posts:
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(92 if posts.size()>2 or _deck else 48,height)
		shape.position = p-Vector2.DOWN*height*.5
		if mirrored:
			shape.position.x *= -1.
		hitbox.add_child(shape)


## The facade disappears when its neighbor is built. Recess its lights
## into two curb strips, keeping the color cycle and exposure field intact.
func open_street(north: bool, west: bool):
	var lower := (north and kind in ["Horizon","Corner Pocket"]) or (west and kind in ["Light Fins","Equalizer","Corner Pocket"])
	if lower==recessed or destroyed: return
	recessed = lower
	$Sprite.visible = not lower
	var h := 46. if lower else 205.
	for shape in $Hitbox.get_children():
		shape.position.y += (shape.shape.size.y-h)*.5
		shape.shape.size.y = h
	_fx.queue_redraw()


func _curb_strips(c: Color):
	for i in $Hitbox.get_child_count():
		var pos: Vector2 = $Hitbox.get_child(i).position + Vector2.DOWN*23.
		var axis := Grid.project(.24,0) if kind=="Horizon" or (kind=="Corner Pocket" and i%2==0) else Grid.project(0,.24)
		var a := pos-axis
		var b := pos+axis
		var pulse := .5+.5*sin(_time*4.-i*.7)
		_fx.draw_line(a,b,Color("080c1c"),23.,true)
		_fx.draw_line(a,b,Color("525973"),16.,true)
		_fx.draw_line(a,b,c.darkened(.45-.4*pulse),10.,true)
		_fx.draw_line(a,b,c.lightened(pulse*.65),4.,true)


## Called after every walkable is built, including those placed later in the editor.
func bind_surfaces(cell: Node2D, base: float) -> void:
	var here := Grid.project(tile.x,tile.y)
	var site: Node2D
	var spans := []
	for child in cell.get_children():
		var art := child.get_node_or_null("Sprite") as Elevation
		if not art:
			continue
		if art.suspended:
			spans.append(child)
		if Geometry2D.is_point_in_polygon(here-child.position,art.base):
			site = child
	if _deck and site and kind!="Underpass":
		var surface := site.get_node("Sprite") as Elevation
		var axis := surface.along
		var route := [site]
		if surface.suspended and kind in ["Skyrail","Relay Bridge"]:
			# Join only the contiguous, collinear spans of this crossing.
			for direction in [-1,1]:
				var end := site
				while true:
					var next := _neighbor(end,axis*direction,spans)
					if next==null:
						break
					route.insert(0 if direction<0 else route.size(),next)
					end = next
		var length := 0.
		for part in route:
			var art := part.get_node("Sprite") as Elevation
			var field := Field.new()
			var top: float = (part.height+part.base_height)*.5
			var grade: float = (part.height-part.base_height)*art.along.dot(axis)/art.length_tiles
			field.setup(kind,part.position,axis,axis.orthogonal(),top,grade)
			field.half = Vector2(art.length_tiles,art.width_tiles)*.5
			field.route_start = length
			length += art.length_tiles
			field.position = -part.position
			part.add_child(field)
			fields.append(field)
		for field in fields:
			field.route_length = length
		var anchor := fields[route.find(site)]
		mount_lift = anchor.lift + (anchor.ground.affine_inverse()*here).x*anchor.slope
		position.y = here.y-mount_lift
		z_index = 1
		return
	var field := Field.new()
	var along := Vector2.DOWN if mirrored else Vector2.RIGHT
	var across := Vector2.RIGHT if mirrored else Vector2.DOWN
	if kind=="Underpass":
		mount_lift = base
		position.y = here.y-base
		if site:
			var art := site.get_node("Sprite") as Elevation
			along = art.across
			across = art.along
			$Sprite.position = art.project(.5,1.)+Vector2.DOWN*24.
			$Hitbox.position = $Sprite.position
			z_index = 1
	field.setup(kind,here,along,across,mount_lift)
	field.half = Vector2(1.8,1.8)
	if kind in ["Skyrail","Relay Bridge","Underpass"]:
		field.half = Vector2(2.76,1.02)
		field.route_length = 5.52
	elif kind=="Step Sequence":
		field.half = Vector2(2.25,1.88)
	elif kind=="Turntable":
		field.half = Vector2(2.25,2.25)
	if site and mount_lift>base:
		field.position = -site.position
		site.add_child(field)
	else:
		field.position = -position
		field.z_index = -7-z_index
		add_child(field)
	fields.append(field)


func _neighbor(part: Node2D, direction: Vector2, spans: Array) -> Node2D:
	var art := part.get_node("Sprite") as Elevation
	var end: float = part.height if direction==art.along else part.base_height
	for other in spans:
		var next := other.get_node("Sprite") as Elevation
		if absf(next.along.dot(direction))<.99 or next.width_tiles!=art.width_tiles:
			continue
		var start: float = other.base_height if direction==next.along else other.height
		var d := direction*(next.length_tiles+art.length_tiles)*.5
		if start==end and part.position+Grid.project(d.x,d.y)==other.position:
			return other
	return null


func _ready() -> void:
	super._ready()
	_time = randf_range(0.,6.)
	_animate()
	# Bound the entire sweep, including the far end of multi-piece bridges.
	_coverage = Rect2(position,Vector2.ZERO)
	for field in fields:
		var box := field.bounds
		match kind:
			"Relay Bridge","Step Sequence","Turntable":
				box = field.ground*Rect2(-field.half,2.*field.half)
			"Night Watch","Switchback","Fireflies","Sakura","Dance Floor":
				var extent := Vector2(Grid.W,Grid.H)*6.
				box = Rect2(field.ground.origin-extent,2.*extent)
			"High Tide","Equalizer":
				box = field.ground*Rect2(-3.,-2.5,7.5,7.5)
		_coverage = _coverage.merge(box)
	_coverage = _coverage.grow(3.)
	_visual = _coverage.grow_individual(70.,Elevation.STEP*Elevation.MAX_LEVEL+80.,70.,80.)
	_visual = _visual.merge(Rect2(position-Vector2(500,650),Vector2(1000,820)))
	reset_physics_interpolation()


func contact_bounds() -> Rect2:
	return get_parent().global_transform*_coverage


func _set_colour(c: String) -> void:
	super._set_colour(c)
	_refresh()


func _set_power(p: float) -> void:
	super._set_power(p)
	_power = 0. if _grid_dark or mutation_dark else p
	_refresh()


func _refresh() -> void:
	_fx.self_modulate.a = _power
	_fx.queue_redraw()
	for field in fields:
		field.tint = LIGHT.get(colour,Color.WHITE)
		field.modulate.a = _power
		if destroyed: field.hide()
		field.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	_elapsed += delta
	if _elapsed < 1./30. or _power<=0.:
		return
	_time += _elapsed
	_elapsed = 0.
	# Skip off-screen drawing and tessellation on large maps. Exposure and
	# targeting queries below can still request this frame's geometry.
	if not is_visible_in_tree():
		_stale = true
		return
	var view: Transform2D = get_parent().get_global_transform_with_canvas()
	_stale = not get_viewport_rect().intersects(view*_visual)
	if _stale:
		return
	_animate()


func _animate(paint := true) -> void:
	_stale = false
	for field in fields:
		field.update_pattern(_time,paint)
	if not paint: return
	_fx.queue_redraw()
	var t := _time
	match kind:
		"Night Watch":
			var a := -PI/4.+.57*sin(t*.83)
			var aim := Grid.project(cos(a),sin(a))
			_parts[0].rotation = aim.angle()
			_parts[0].position = Vector2(34,-125)*UNIT+Vector2(0,aim.y*.3)
		"Fireflies":
			for k in 3:
				var a := k*TAU/3.+t*.57+.6
				_parts[k].position = Grid.project(cos(a)*1.57,sin(a)*1.57)-Vector2.DOWN*(83.+9.*sin(a*3.+t))*UNIT
		"Switchback":
			for k in 2:
				var a := t*.51-.34+k*PI
				_parts[k].position = Vector2.UP*129.*UNIT
				_parts[k].rotation = Grid.project(cos(a),sin(a)).angle()
		"Dance Floor":
			Catalog.frame(_parts[0],"Cube" if floori(t/2.)%2==0 else "Flip")
			_parts[0].position.y = (-122.+sin(t*2.)*6.)*UNIT


func _halo(p: Vector2, r: float, c: Color) -> void:
	if not glow:
		glow = GradientTexture2D.new()
		glow.width = 128
		glow.height = 128
		glow.fill = GradientTexture2D.FILL_RADIAL
		glow.fill_from = Vector2(.5,.5)
		glow.fill_to = Vector2(1.,.5)
		glow.gradient = Gradient.new()
		glow.gradient.offsets = PackedFloat32Array([0.,.2,.4,.6,.8,1.])
		glow.gradient.colors = PackedColorArray([Color(1,1,1,.426),Color(1,1,1,.358),Color(1,1,1,.283),Color(1,1,1,.199),Color(1,1,1,.105),Color(1,1,1,0.)])
	_fx.draw_texture_rect(glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.),false,c)
	_fx.draw_circle(p,r*.13,c.lightened(.75))


func _draw_motion() -> void:
	if not colour or _power<=0. or fields.is_empty():
		return
	var c: Color = LIGHT[colour]
	if recessed:
		_curb_strips(c)
		return
	if Graphics.lighting == 0: return
	var t := _time
	var src := Vector2.UP*125.*UNIT
	var field := fields[0]
	if not _deck:
		for k in field.zones.size():
			var a := src
			var target: Vector2 = field.samples[k]-field.ground.origin
			target.x *= _fx.scale.x
			match kind:
				"Fireflies":
					a = _parts[k].position
					var cable := PackedVector2Array()
					for j in 13:
						var u := j/12.
						cable.append((Vector2.UP*72.*UNIT).lerp(a,u)+Vector2.DOWN*58.*sin(PI*u))
					_fx.draw_polyline(cable,Color("171528"),7.,true)
					_fx.draw_polyline(cable,c,2.,true)
				"Night Watch","Switchback":
					a = _parts[k].position+Vector2.from_angle(_parts[k].rotation)*UNIT*(18. if kind=="Night Watch" else 51.)
				"Tollgate": a.y = -600.
				"Light Fins","Equalizer":
					a = Grid.project(0,field.zones[k][0].y+(.341 if kind=="Light Fins" else .39))-Vector2.DOWN*210.
				"Horizon": a.y = -310.
				"Corner Pocket": a = target*.75-Vector2.DOWN*238.
				"Sakura","Crossroads": a += target*.51
			var spread := Vector2.RIGHT*minf(175.,60.+target.length()*.28)
			_fx.draw_polygon(PackedVector2Array([a-Vector2.RIGHT*12.,a+Vector2.RIGHT*12.,target+spread,target-spread]),
				PackedColorArray([Color(c,.24),Color(c,.24),Color(c,.012),Color(c,.012)]))
			_halo(a,55.+8.*sin(t*3.+k),c)
	if Graphics.lighting < 2: return
	match kind:
		"Sunburst":
			for k in 4:
				var a := k*PI*.5+t*1.2
				_halo(Vector2(cos(a)*47.,-130.+sin(a)*18.)*UNIT,32.,c)
		"Sakura":
			for k in 12:
				var f := fmod(t*.25+k*.27,1.)
				var p := Vector2(61.*cos(k*7.+f),-112.+f*124.)*UNIT
				_fx.draw_line(p,p+Vector2.from_angle(k+f*6.)*12.,c.lightened(.5),6.,true)
		"Eclipse":
			for k in 3:
				_halo((Vector2.UP*124.+Vector2.from_angle(t*.9+k*TAU/3.)*25.)*UNIT,46.,c)
		"High Tide":
			_halo(Vector2.UP*(65.+fmod(t*55.,66.))*UNIT,55.,c)
		"Light Fins","Horizon","Corner Pocket","Equalizer":
			_wall(c)
		"Underpass":
			for side in [-1,1]:
				var a: Vector2 = $Sprite.position+Vector2(side*22.,-30.)
				_halo(a,54.,c)
				_fx.draw_colored_polygon(PackedVector2Array([a,Vector2(side*310.,110.),Vector2(side*30.,-20.)]),Color(c,.14))


func _wall(c: Color) -> void:
	var unit := Grid.W/35.
	match kind:
		"Light Fins":
			for k in 4:
				_halo(Grid.project(0,k*1.3-1.95)-Vector2.DOWN*(16.+fmod(_time*34.+k*17.,64.))*unit,66.,c)
		"Horizon":
			_halo(Grid.project(fmod(_time*1.6,4.1)-2.05,0)-Vector2.DOWN*52.*unit,78.,c)
		"Equalizer":
			for k in 6:
				var count := roundi(fields[0].zones[k][1].x*2.)
				for j in count:
					var p := Grid.project(0,k*.8-2.)-Vector2.DOWN*(22.+j*8.)*unit
					var d := Grid.project(0,.25)
					_fx.draw_line(p-d,p+d,c,17.,true)
					_fx.draw_line(p-d,p+d,c.lightened(.68),6.,true)
		"Corner Pocket":
			var s := fmod(_time*2.,5.)
			for p in [Grid.project(0,s),Grid.project(s,0)]:
				_halo(p-Vector2.DOWN*48.*unit,62.,c)


func covers(point: Vector2, height := 0.) -> bool:
	if destroyed: return false
	var p: Vector2 = get_parent().to_local(point)
	if not _coverage.has_point(p): return false
	if _stale:
		_animate(false)
	for field in fields:
		if field.covers(p,height):
			return true
	return false


func zone_points() -> Array:
	if _stale:
		_animate()
	var points := []
	for field in fields:
		for p in field.samples:
			points.append(get_parent().to_global(p))
	return points


func zone_center() -> Vector2:
	if _stale:
		_animate()
	for field in fields:
		if field.samples:
			return get_parent().to_global(field.samples[0])
	return global_position+Vector2.DOWN*mount_lift


func projected_center() -> Vector2:
	if _stale:
		_animate()
	for field in fields:
		if field.samples:
			return get_parent().to_global(field.screen*(field.ground.affine_inverse()*field.samples[0]))
	return global_position
