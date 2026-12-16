extends Node2D
## Route coordinates include deck height. Only the moving car needs physics
## interpolation. Fixed machinery, signs and guide lights can share a canvas.
const BASE = preload("res://art/terrain/jump_base.svg")
const PLATE = preload("res://art/terrain/jump_plate.svg")
const JUMP_SIGN = preload("res://art/terrain/jump_sign.svg")
const DOCK = preload("res://art/terrain/elevator_dock.svg")
const CAR = preload("res://art/terrain/elevator_car.svg")
const LIFT_SIGN = preload("res://art/terrain/elevator_sign.svg")
const ARC := 216.
const MINT := Color("53ffbf")
const PURPLE := Color("c394ff")
const INK := Color("100c26")
var routes
var pads := {}
var lifts := []
var stops := {}
var car := Sprite2D.new()
var clock := 0.
var start := Vector2.INF
var end := Vector2.INF
var elapsed := 0.
var landing := 0.
var jumping := false


func _ready():
	routes = get_parent()
	material = routes.material
	# Use the route layer so a raised deck cannot cover its own landing.
	z_index = 0
	car.texture = CAR
	car.scale = Vector2.ONE*.5
	car.offset.y = -36
	car.material = material
	car.hide()
	add_child(car)
	car.draw.connect(_moving_lights)


func add_route(kind: String, a: Vector2, b: Vector2):
	if kind=="Jump pad":
		pads[a] = b
	elif kind=="Elevator":
		lifts.append({"a":a,"b":b,"parked":a})
		stops[a] = true
		stops[b] = true


func depart(p, kind: String, a: Vector2, b: Vector2):
	jumping = kind=="Jump pad"
	start = a
	end = b
	elapsed = 0.
	landing = 0.
	if not jumping:
		if not p.elevator_motion.is_connected(_ride):
			p.elevator_motion.connect(_ride)
		_ride(a)
		car.reset_physics_interpolation()
		car.show()


func _ride(feet: Vector2):
	car.position = feet
	car.queue_redraw()


func arrive():
	car.hide()
	if not jumping:
		for lift in lifts:
			if (start==lift.a and end==lift.b) or (start==lift.b and end==lift.a):
				lift.parked = end
	landing = .35
	start = Vector2.INF


func _process(delta: float):
	visible = not routes.director.arena
	var player = routes.director._player()
	if player:
		# The machinery sits over the district art. Keep the rider's boots
		# above it on either level without changing collision or deck height.
		var feet: Vector2 = player.global_position-Vector2.DOWN*(player.height+player._vault_lift)
		var above: bool = visible and player.z_index<2 and _overlaps(feet)
		player.sprite.z_index = 2-player.z_index if above else 0
	if not visible: return
	clock += delta
	elapsed += delta
	landing = maxf(0.,landing-delta)
	queue_redraw()


func _overlaps(feet: Vector2) -> bool:
	var rider := Rect2(feet-Vector2(48,184),Vector2(96,190))
	for entry in routes.entrances.values():
		if rider.intersects(Rect2(entry.position-entry.ORIGIN,entry.SIZE)): return true
	var area := Rect2(feet-Vector2(155,244),Vector2(310,404))
	for group in [stops,pads]:
		for pos in group:
			if area.has_point(pos): return true
	return false


func _draw():
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect().grow(280.)
	var focus: Dictionary = routes.choices[routes.selected] if routes.choices else {}
	var here: Vector2 = routes.point(focus.a) if focus else Vector2.INF
	var there: Vector2 = routes.point(focus.b) if focus else Vector2.INF
	var parked := {}
	for lift in lifts:
		var a: Vector2 = lift.a
		var b: Vector2 = lift.b
		if not view.intersects(Rect2(a,Vector2.ONE).expand(b)): continue
		var moving := car.visible and ((start==a and end==b) or (start==b and end==a))
		var selected: bool = focus.get("kind")=="Elevator" and ((here==a and there==b) or (here==b and there==a))
		if selected: lift.parked = here
		if not moving: parked[lift.parked] = true
		if (moving and start==b) or (selected and here==b):
			_guides(b,a,true)
		else:
			_guides(a,b,moving or selected)
	for pos in stops:
		if not view.has_point(pos): continue
		draw_texture_rect(DOCK,Rect2(pos-Vector2(118,59),Vector2(236,136)),false)
		if parked.has(pos):
			draw_texture_rect(CAR,Rect2(pos-Vector2(110,115),Vector2(220,194)),false)
			_lights(self,pos,1.)
		else:
			_ring(pos,PURPLE,.5+.5*sin(clock*5.),78.)
	for pos in pads:
		if not view.has_point(pos): continue
		_pad(pos,jumping and start==pos)
		if here==pos and focus.get("kind")=="Jump pad":
			_preview(pos,pads[pos])
	if landing>0.:
		_ring(end,MINT if jumping else PURPLE,landing/.35,90.+(.35-landing)*164.)


func _ring(pos: Vector2, color: Color, alpha: float, radius: float):
	draw_set_transform(pos,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,radius,Color(color,alpha),false,6,true)
	draw_set_transform(Vector2.ZERO)


func _pad(pos: Vector2, fired: bool):
	var wave := .5+.5*sin(clock*5.)
	var rise := 9.+wave*7.
	if fired:
		rise = 10.+42.*sin(PI*minf(elapsed/.31,1.))
	draw_texture_rect(BASE,Rect2(pos-Vector2(110,52),Vector2(220,120)),false)
	var plate := pos-Vector2(0,rise)
	draw_texture_rect(PLATE,Rect2(plate-Vector2(88,44),Vector2(176,100)),false)
	for side in [-1,1]:
		var nozzle := pos+Vector2(side*91,-5)
		var length := 18.+wave*18.
		if fired: length += 148.*maxf(0.,1.-elapsed/.42)
		draw_line(nozzle,nozzle+Vector2.UP*length,Color(MINT,.26),16,true)
		draw_line(nozzle,nozzle+Vector2.UP*length*.74,MINT,5,true)
	if fired:
		_ring(pos,MINT,maxf(0.,1.-elapsed/.4),98.+elapsed*130.)
		return
	for i in 3:
		var t := fposmod(clock*.95+i/3.,1.)
		var tip := plate-Vector2(0,48.+t*106.)
		var shape := PackedVector2Array([tip+Vector2(-34,18),tip,tip+Vector2(34,18)])
		var fade := sin(t*PI)
		draw_polyline(shape,Color(INK,.8*fade),17,true)
		draw_polyline(shape,Color(MINT.lerp(Color.WHITE,t),fade),9,true)


func _preview(a: Vector2, b: Vector2):
	var count := maxi(9,ceili(a.distance_to(b)/48.))
	for i in count:
		var t := (i+fposmod(clock*3.,1.))/count
		var at := a.lerp(b,t)+Vector2.UP*sin(PI*t)*ARC
		draw_circle(at,7,INK)
		draw_circle(at,4,MINT)
	_ring(b,MINT,1.,87.+sin(clock*6.)*7.)


func _guides(a: Vector2, b: Vector2, active: bool):
	var normal := a.direction_to(b).orthogonal()
	for side in [-1,1]:
		var offset: Vector2 = normal*side*33.
		draw_line(a+offset,b+offset,INK,9,true)
		draw_line(a+offset,b+offset,Color(PURPLE,1. if active else .6),4,true)
		for i in 3:
			var t := fposmod(clock*(.72 if active else .29)+i/3.,1.)
			if not active and side<0: t = 1.-t
			draw_line(a.lerp(b,t)+offset,a.lerp(b,minf(t+.07,1.))+offset,Color.WHITE,5,true)


func _lights(c: Node2D, pos: Vector2, scale_factor: float):
	for side in [-1,1]:
		var post := pos+Vector2(side*93,-100)*scale_factor
		c.draw_circle(post,9.*scale_factor,Color("ffe16d",.55+.4*sin(clock*6.)))
		var t := fposmod(clock*1.6,1.)
		if (car.visible and end.y<start.y) or (not car.visible and side<0): t = 1.-t
		c.draw_circle(post+Vector2.DOWN*(26.+46.*t)*scale_factor,6.*scale_factor,Color.WHITE)


func _moving_lights():
	_lights(car,Vector2.ZERO,2.)
	for side in [-1,1]:
		var at := Vector2(side*129,84)
		car.draw_line(at,at+Vector2.DOWN*(36.+12.*sin(clock*31.)),PURPLE,15,true)


func signs(c: Node2D, feet: Vector2):
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect().grow(220.)
	var body := Rect2(feet-Vector2(47,184),Vector2(94,188))
	for lift in [true,false]:
		var group: Dictionary = stops if lift else pads
		var size := Vector2(216 if lift else 162,56)
		for pos in group:
			if not view.has_point(pos): continue
			var center: Vector2 = pos+Vector2(0,(93. if lift else 85.)+sin(clock*3.5)*3.)
			var box := Rect2(center-size*.5,size)
			if not body.intersects(box):
				c.draw_texture_rect(LIFT_SIGN if lift else JUMP_SIGN,box,false)
