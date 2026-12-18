extends Node2D
## All cables sharing a roof use one powered mast. The moving trolley rides
## the same curve as the cable, including when approaching from the other end.
const ANCHOR = preload("res://art/terrain/zip_anchor.svg")
const CAR = preload("res://art/terrain/zip_trolley.svg")
const HEIGHT := 240.
const CYAN := Color("6ff3ff")
const INK := Color("0c1028")
const GOLD := Color("ffb64e")
var docks := {}
var wires := Node2D.new()
var trolley := Sprite2D.new()
var sling := Node2D.new()
var clock := 0.
var origin := Vector2.INF
var destination := Vector2.INF
var progress := 0.
var rotation_phase := 0.
var travel := Vector2.ZERO
var rider := Vector2.ZERO
var arrival := 0.
var redraw_in := 0.
var lit := Vector2.INF
var target := Vector2.INF


func _ready():
	material = get_parent().material
	wires.material = material
	wires.show_behind_parent = true
	trolley.name = "Trolley"
	trolley.texture = CAR
	trolley.offset.y = 14
	trolley.z_index = 3
	trolley.material = material
	trolley.hide()
	sling.material = material
	add_child(sling)
	sling.add_child(trolley)
	sling.draw.connect(_draw_sling)
	trolley.draw.connect(_rollers)


func mount(stop: Vector2):
	if docks.has(stop): return
	var post := Sprite2D.new()
	post.name = "ZipAnchor"
	post.texture = ANCHOR
	post.centered = false
	post.scale = Vector2(-.5,.5)
	# The socket in the artwork is at (107,35), the foot at (39,275).
	# Put the column opposite the rooftop light and above the deck.
	post.position = stop+Vector2(107,-HEIGHT-35)
	post.material = material
	post.z_index = 1
	add_child(post)
	docks[stop] = post


static func on_wire(a: Vector2, b: Vector2, u: float) -> Vector2:
	var sag := minf(23.,a.distance_to(b)*.019)
	return a.lerp(b,u)+Vector2(0,4.*sag*u*(1.-u)-HEIGHT)


# The sag and sockets never move. Keep the three long strokes until a
# cable changes brightness. Only the traveling sparks need regular draws.
func mount_cable(a: Vector2, b: Vector2) -> Node2D:
	var wire := Node2D.new()
	wire.use_parent_material = true
	wire.set_meta("bright", false)
	var line := PackedVector2Array()
	for i in 25:
		line.append(on_wire(a,b,i/24.))
	wire.draw.connect(_draw_wire.bind(wire,line))
	wires.add_child(wire)
	return wire


func _draw_wire(wire: Node2D, line: PackedVector2Array):
	var bright: bool = wire.get_meta("bright")
	wire.draw_polyline(line,Color(CYAN,.29 if bright else .12),16,true)
	wire.draw_polyline(line,INK,8,true)
	wire.draw_polyline(line,CYAN if bright else Color("63c6da"),3,true)


func cable(canvas: Node2D, wire: Node2D, a: Vector2, b: Vector2):
	var active := (a==origin and b==destination) or (a==destination and b==origin)
	var selected := (a==lit and b==target) or (a==target and b==lit)
	var bright := active or selected
	if wire.get_meta("bright") != bright:
		wire.set_meta("bright", bright)
		wire.queue_redraw()
	var reverse := b==lit or b==origin
	for i in 4:
		var u := fposmod(clock*(.68 if bright else .33)+.25*i,1.)
		var v := minf(u+.025,1.)
		if reverse:
			u = 1.-u
			v = 1.-v
		canvas.draw_line(on_wire(a,b,u),on_wire(a,b,v),Color.WHITE,4,true)


func depart(p, a: Vector2, b: Vector2):
	origin = a
	destination = b
	arrival = 0.
	if not p.zip_motion.is_connected(_move):
		p.zip_motion.connect(_move)
	_move(0.,p.global_position-Vector2(0,p.height))
	sling.reset_physics_interpolation()


# The cable and player must interpolate from the same two physics ticks.
func _move(u: float, feet: Vector2):
	progress = u
	var center := on_wire(origin,destination,u)
	travel = (on_wire(origin,destination,u+.001)-on_wire(origin,destination,u-.001)).normalized()
	var down := travel.orthogonal()
	if down.y<0: down = -down
	sling.position = center
	trolley.transform = Transform2D(travel*.5,down*.5,Vector2.ZERO)
	rotation_phase = origin.distance_to(destination)*u/13.
	rider = feet-center-Vector2(0,95)
	sling.show()
	sling.queue_redraw()
	trolley.show()
	trolley.queue_redraw()


func _process(delta: float):
	var routes = get_parent()
	visible = not routes.director.arena
	wires.visible = visible
	if not visible or docks.is_empty(): return
	clock += delta
	arrival = maxf(0.,arrival-delta)
	var p = routes.director._player()
	if not p: return
	var feet: Vector2 = p.global_position-Vector2(0,p.height+p._vault_lift)
	for stop in docks:
		var offset: Vector2 = feet-stop
		var blocked := absf(offset.x-68.)<54. and offset.y<110. and offset.y>-HEIGHT
		var post: Sprite2D = docks[stop]
		post.self_modulate.a = move_toward(post.self_modulate.a,.23 if blocked else 1.,delta*9.)
	lit = Vector2.INF
	target = Vector2.INF
	if routes.choices:
		var choice: Dictionary = routes.choices[routes.selected]
		if choice.kind=="Zip line":
			lit = routes.point(choice.a)
			target = routes.point(choice.b)
	if trolley.visible and not p._vaulting:
		sling.hide()
		trolley.hide()
		origin = Vector2.INF
		arrival = .32
	elif not trolley.visible and arrival<=0.:
		destination = Vector2.INF
	redraw_in -= delta
	if redraw_in<=0. or trolley.visible or arrival>0.:
		redraw_in = 1./30.
		queue_redraw()


func _draw():
	var bounds := get_canvas_transform().affine_inverse()*get_viewport_rect().grow(380.)
	for stop in docks:
		if not bounds.has_point(stop): continue
		var socket: Vector2 = stop-Vector2(0,HEIGHT)
		var pulse := .5+.5*sin(clock*5+stop.x*.042)
		var selected: bool = stop==lit or stop==target
		var color := Color.WHITE if selected else CYAN
		var beacon := socket+Vector2(68,-26)
		draw_circle(beacon,15.+pulse*8,Color(color,.12+.15*pulse))
		draw_circle(beacon,6,color)
		draw_arc(socket,24,clock*3.,clock*3.+4.,24,color,3,true)
		if stop==destination and arrival>0.:
			draw_arc(socket,28+(.32-arrival)*150,0,TAU,40,Color(CYAN,arrival/.32),5,true)
		if trolley.visible and (stop==origin or stop==destination): continue
		# A gently swinging empty handle makes the boarding point legible.
		var angle := sin(clock*2.5+stop.x*.013)*.13
		draw_set_transform(socket,angle)
		for side in [-1,1]:
			var end := Vector2(side*20,46)
			draw_line(Vector2(side*6,14),end,INK,8,true)
			draw_line(Vector2(side*6,14),end,color,3,true)
		draw_line(Vector2(-26,46),Vector2(26,46),INK,13,true)
		draw_line(Vector2(-23,46),Vector2(23,46),GOLD,6,true)
		draw_set_transform(Vector2.ZERO)


# Keep straps and sparks in the same interpolated space as the pulley.
func _draw_sling():
	if not trolley.visible: return
	var pivot := trolley.transform*Vector2(0,66)
	for side in [-1,1]:
		var harness := rider+Vector2(23*side,4)
		sling.draw_line(pivot,harness,INK,8,true)
		sling.draw_line(pivot,harness,CYAN,3,true)
		sling.draw_circle(harness,6,GOLD)
	for i in 8:
		var age := fposmod(clock*3.7+i*.375,1.)
		var spark := -travel*(29.+age*106.)+Vector2(0,(sin(i*12.3)*35.+27.*age)*age)
		sling.draw_line(spark,spark-travel*(16.-age*12.),Color(GOLD if i%3 else CYAN,1.-age),3,true)


func _rollers():
	for x in [-64,64]:
		var hub := Vector2(x,-14)
		trolley.draw_arc(hub,22,0,TAU,24,CYAN,4,true)
		for spoke in 3:
			var dir := Vector2.from_angle(rotation_phase+spoke*TAU/3.)
			trolley.draw_line(hub+dir*5,hub+dir*19,Color.WHITE,5,true)
		trolley.draw_circle(hub,7,GOLD)
