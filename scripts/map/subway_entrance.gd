extends Node2D
## The stop stays at the threshold. All artwork is in the entrance sprite's
## coordinates, with the canopy above the rider and the stairwell at their feet.
const ENTRANCE = preload("res://art/terrain/subway_entrance.svg")
const MARQUEE = preload("res://art/terrain/subway_marquee.svg")
const Metro = preload("res://scripts/metro_ui.gd")
const ORIGIN := Vector2(160,267)
const SIZE := Vector2(320,310)
const GOLD := Color("ffda58")
const MINT := Color("69ffe0")
const INK := Color("090e22")
const STEPS := [187,195,205,216,229,244]
var station: Dictionary
var routes
var clock := 0.
var gate := 0.
var pulse := 0.
var message := ""
var message_time := 0.


func mount(parent, stop: Dictionary):
	routes = parent
	station = stop
	name = "Subway%02d" % stop.id
	position = routes.point(stop)
	# Use the same draw layer as the jump pads and elevators.
	material = routes.material
	clock = stop.id*.37
	parent.add_child(self)


func announce(text: String, arriving := false):
	message = text
	message_time = 1.4
	if arriving:
		gate = 1.
		pulse = .8


func _process(delta: float):
	visible = not routes.director.arena
	if not visible: return
	pulse = maxf(0.,pulse-delta)
	message_time = maxf(0.,message_time-delta)
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect().grow(380.)
	if not view.has_point(global_position):
		gate = 0.
		return
	clock += delta
	# Keep moving enemies visible even when they pass behind the canopy.
	var bounds := Rect2(global_position-ORIGIN,SIZE).grow_individual(45,0,45,140)
	modulate.a = 1.
	for enemy in routes.director.alive:
		if is_instance_valid(enemy) and bounds.has_point(enemy.global_position-Vector2.DOWN*enemy.height):
			modulate.a = .32
			break
	var p = routes.director._player()
	var open: bool = p and not p.dead and not p._vaulting and routes.close_to(p,station)
	gate = move_toward(gate,float(open),delta*3.8)
	queue_redraw()


func _draw():
	var status := MINT if station.visited else GOLD
	var wave := .5+.5*sin(clock*4.)
	draw_set_transform(-ORIGIN)
	draw_texture_rect(ENTRANCE,Rect2(Vector2.ZERO,SIZE),false)
	# Chase the stair nosings down into the tunnel.
	for i in STEPS.size():
		var f := fposmod(clock*1.12+i/6.,1.)
		var w := 42.+4.*i
		var y: int = STEPS[i]
		draw_line(Vector2(160-w,y),Vector2(160+w,y),Color(status,.18+.8*pow(1.-f,3.)),3,true)
	for side in [-1,1]:
		var lamp := Vector2(160+127*side,151)
		draw_circle(lamp,34.+wave*8.,Color(GOLD,.09+.07*wave))
		draw_circle(lamp,22.,Color(GOLD,.16+.15*wave))
		draw_circle(lamp-Vector2(0,5),10.,Color("fff7cf",.42+wave*.48))
		# The two glass fare gates retract into the stairwell walls.
		var hinge := Vector2(160+50*side,179)
		var edge := Vector2(160+side*(3.+47.*smoothstep(0.,1.,gate)),179)
		if gate<.96:
			draw_line(hinge,edge,Color("438393",.76),23)
			draw_line(hinge-Vector2(0,11),edge-Vector2(0,11),status,4)
			draw_line(edge-Vector2(0,11),edge+Vector2(0,10),status,3)
		var indicator := Vector2(160+side*92,205)
		draw_circle(indicator,8,INK)
		draw_circle(indicator,5,status)
	draw_texture_rect(MARQUEE,Rect2(0,21,320,72),false)
	var code := "M%02d" % station.id
	var font_size := mini(27,84/code.length())
	draw_string(Metro.font(),Vector2(235,66),code,HORIZONTAL_ALIGNMENT_CENTER,68,font_size,status)
	for x in [26,42]:
		draw_circle(Vector2(x,60),3.,GOLD.lerp(Color.WHITE,wave))
	var tick := fposmod(clock*.54,1.)
	var x := 25.+tick*220.
	draw_line(Vector2(x,30),Vector2(x+48,30),Color.WHITE,3,true)
	if message_time>0.:
		var fade := minf(message_time*4.,1.)
		var pos := Vector2(-60,-14)
		draw_string_outline(ThemeDB.fallback_font,pos,message,HORIZONTAL_ALIGNMENT_CENTER,440,22,7,Color(INK,fade))
		draw_string(ThemeDB.fallback_font,pos,message,HORIZONTAL_ALIGNMENT_CENTER,440,22,Color(status,fade))
	if pulse>0.:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
		draw_circle(Vector2.ZERO,82.+(.8-pulse)*142.,Color(MINT,pulse),false,6,true)
