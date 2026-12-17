extends Node2D
## The rider stands partway down the entry apron. Mirror the architecture
## on opposite curbs, but keep the train lightbox readable on both.
const ENTRANCE = preload("res://art/terrain/subway_entrance.svg")
const MARQUEE = preload("res://art/terrain/subway_marquee.svg")
const Metro = preload("res://scripts/metro_ui.gd")
const SIZE := Vector2(360,322)
const PIVOT := Vector2(180,225)
const APRON := Vector2(48,24)
const CYAN := Color("52f3fa")
const PINK := Color("ff369a")
const GOLD := Color("ffda58")
const MINT := Color("69ffe0")
const INK := Color("090e22")
var facing := 1.
var bounds: Rect2
var station := {"id":0,"visited":false}
var routes
var clock := 0.
var gate := 0.
var pulse := 0.
var message := ""
var message_time := 0.


func place(at: Vector2, center_x: float):
	position = at
	facing = -1. if position.x>center_x else 1.
	bounds = Rect2(position-PIVOT-Vector2(APRON.x*facing,APRON.y),SIZE)


func mount(parent, stop: Dictionary, center_x: float):
	routes = parent
	station = stop
	name = "Subway%02d" % stop.id
	place(routes.point(stop),center_x)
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
	var cover := bounds.grow_individual(32,-10,32,104)
	modulate.a = 1.
	for enemy in routes.director.alive:
		if is_instance_valid(enemy) and cover.has_point(enemy.global_position-Vector2.DOWN*enemy.height):
			modulate.a = .32
			break
	var p = routes.director._player()
	var open: bool = p and not p.dead and not p._vaulting and routes.close_to(p,station)
	gate = move_toward(gate,float(open),delta*3.8)
	queue_redraw()


func _draw():
	var status := MINT if station.visited else GOLD
	var base := -Vector2(APRON.x*facing,APRON.y)
	# Light from the fare readers reflects on the pavement in front of the stairs.
	draw_set_transform(base+Vector2(99*facing,49.5),0,Vector2(1,.5))
	for i in 8:
		draw_circle(Vector2.ZERO,94.-i*9.,Color(CYAN,.018+.022*gate))
	draw_set_transform(base,0,Vector2(facing,1))
	draw_texture_rect(ENTRANCE,Rect2(-PIVOT,SIZE),false)
	# Sequential tread lighting leads from the pavement down into the tunnel.
	for i in 6:
		var at := Vector2(-68,30)+Vector2(14,5)*i
		var chase := pow(1.-fposmod(clock*.94+i/6.,1.),3.)
		for x in [4.,87.]:
			var a := at+Vector2(x,-x*.5)
			draw_line(a,a+Vector2(13,-6.5),Color(CYAN,.22+.78*chase),3,true)
	_fare_gate(status)
	_handrail(status)
	# An illuminated roundel on the side, with a slow neon pulse.
	var glow := .5+.5*sin(clock*3.6)
	draw_circle(Vector2(-126,-44),45.,Color(PINK,.045+.09*glow))
	# Project the lightbox onto the arch face instead of the screen plane.
	var face := Transform2D(Vector2(1,-.5*facing),Vector2.DOWN,base+Vector2(-12*facing,-99))
	draw_set_transform_matrix(face)
	draw_texture_rect(MARQUEE,Rect2(-78,-27,156,54),false)
	var code := "M%02d" % station.id if station.id else "METRO"
	draw_string(Metro.font(),Vector2(-18,10),code,HORIZONTAL_ALIGNMENT_CENTER,81,mini(30,90/code.length()),status)
	var scan := fposmod(clock*.56,1.)
	draw_line(Vector2(-10+scan*45,-17),Vector2(8+scan*45,-17),Color.WHITE,3,true)
	draw_set_transform(Vector2.ZERO)
	if message_time>0.:
		var fade := minf(message_time*4.,1.)
		var pos := Vector2(-220,bounds.position.y-position.y-10)
		draw_string_outline(ThemeDB.fallback_font,pos,message,HORIZONTAL_ALIGNMENT_CENTER,440,22,7,Color(INK,fade))
		draw_string(ThemeDB.fallback_font,pos,message,HORIZONTAL_ALIGNMENT_CENTER,440,22,Color(status,fade))
	if pulse>0.:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
		draw_circle(Vector2.ZERO,82.+(.8-pulse)*142.,Color(MINT,pulse),false,6,true)


func _fare_gate(status: Color):
	# Two translucent wings retract into the sides of the portal.
	if gate>=.99: return
	for side in [-1,1]:
		var pivot: Vector2 = Vector2(52,-26)*side
		var edge := pivot.lerp(Vector2(2,-1)*side,1.-smoothstep(0.,1.,gate))
		var top := Vector2.UP*37.
		var bottom := Vector2.DOWN*4.
		draw_colored_polygon([pivot+top,edge+top,edge+bottom,pivot+bottom],Color("26618eb5"))
		draw_polyline([pivot+top,edge+top,edge+bottom],status,3,true)


func _handrail(status: Color):
	# Foreground glass, fittings and readers sit above the gate and stair lights.
	var glass := PackedVector2Array([Vector2(-75,-19),Vector2(10,23.5),Vector2(10,65),Vector2(-75,22.5)])
	draw_colored_polygon(glass,Color("275177c9"))
	draw_polyline(glass,INK,4,true)
	draw_line(Vector2(-72,15),Vector2(9,55.5),CYAN,3,true)
	for x in [-67,-33]:
		var foot := Vector2(x,60+x*.5)
		draw_line(foot,foot+Vector2.UP*42,INK,7,true)
		draw_line(foot,foot+Vector2.UP*42,Color("818aa5"),3,true)
	var rail := PackedVector2Array([Vector2(-81,-23),Vector2(3,19),Vector2(10,29),Vector2(10,60)])
	draw_polyline(rail,INK,13,true)
	draw_polyline(rail,PINK,7,true)
	draw_polyline(rail,Color("ffe4fa"),2,true)
	for foot in [Vector2(8,69),Vector2(138,4)]:
		var lid: Vector2 = foot-Vector2(0,54)
		draw_colored_polygon([lid+Vector2(-13,0),lid+Vector2(13,0),foot+Vector2(13,0),foot+Vector2(0,7),foot+Vector2(-13,0)],INK)
		draw_line(lid+Vector2(-6,6),foot+Vector2(-6,-3),Color("454865"),9,true)
		draw_line(lid+Vector2(6,13),foot+Vector2(6,-8),status,4,true)
		draw_colored_polygon([lid+Vector2(-13,0),lid+Vector2(0,-7),lid+Vector2(13,0),lid+Vector2(0,7)],Color("899bb5"))
		draw_line(lid-Vector2(6,-3),lid+Vector2(6,-3),INK,6,true)
		draw_circle(lid,3.5,status)
