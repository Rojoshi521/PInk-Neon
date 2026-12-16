extends RefCounted
## One continuous beam for both street and rooftop grinds. Points are projected
## floor positions, so supports stay upright even on sloping routes.
const MOUNT = preload("res://art/terrain/grind_mount.svg")
const SIGN = preload("res://art/terrain/grind_sign.svg")
const PINK := Color("ff2794")
const HOT := Color("ff88cd")
const INK := Color("170e29")
const HEIGHT := 38.
const RIDE_HEIGHT := HEIGHT + 21.


static func draw_run(c: Node2D, a: Vector2, b: Vector2, time: float, active: bool, riding: bool):
	beam(c,a,b,time,active)
	if riding: return
	var distance := a.distance_to(b)
	if distance<700.:
		sign_at(c,(a+b)*.5,time,active)
	else:
		sign_at(c,a.move_toward(b,260.),time,active)
		sign_at(c,b.move_toward(a,260.),time,active)


static func beam(c: Node2D, a: Vector2, b: Vector2, time: float, active := false, preview := false):
	var length := a.distance_to(b)
	if length<1.: return
	var dir := a.direction_to(b)
	var lift := Vector2.UP*HEIGHT
	var pulse := .5+.5*sin(time*5.)
	var count := maxi(1,ceili(length/346.))
	for i in count+1:
		var foot := a.lerp(b,float(i)/count)
		var size := 1. if i==0 or i==count else .72
		var socket := foot+lift
		c.draw_texture_rect(MOUNT,Rect2(socket-Vector2(50,11)*size,Vector2(100,76)*size),false)
		c.draw_circle(socket+Vector2.DOWN*19*size,6*size,HOT.lerp(Color.WHITE,pulse))
	# A dark underside separates the bright rail from pink shop windows.
	a += lift
	b += lift
	c.draw_line(a,b,Color(PINK,.14+.09*pulse),54 if active else 44,true)
	c.draw_line(a+Vector2.DOWN*5,b+Vector2.DOWN*5,INK,31,true)
	c.draw_line(a+Vector2.DOWN*9,b+Vector2.DOWN*9,Color("a62264"),14,true)
	c.draw_line(a,b,INK,24,true)
	c.draw_line(a,b,PINK,17,true)
	c.draw_line(a,b,HOT if not active else Color.WHITE,7,true)
	c.draw_line(a-Vector2.DOWN*4,b-Vector2.DOWN*4,Color("ffe3fa"),3,true)
	for end in [a,b]:
		c.draw_circle(end,20,INK)
		c.draw_circle(end,15,PINK)
		c.draw_circle(end,10,INK)
		c.draw_circle(end,6,Color.WHITE)
		c.draw_arc(end,20.+pulse*9.,0,TAU,32,Color(HOT,1.-pulse),3,true)
	# Both ends accept riders. At rest the arrows run outward in pairs.
	# On selection they sweep the entire length towards the chosen exit.
	if active or preview:
		arrows(c,a,dir,length,time,active)
	else:
		for side in [-1,1]:
			arrows(c,(a+b)*.5,dir*side,length*.5,time,false)


static func arrows(c: Node2D, start: Vector2, dir: Vector2, length: float, time: float, active: bool):
	var count := maxi(1,roundi(length/265.))
	var spacing := length/count
	var normal := dir.orthogonal()*14.
	for i in count:
		var distance := i*spacing+fposmod(time*(410. if active else 158.),spacing)
		var alpha := smoothstep(0.,48.,minf(distance,length-distance))
		var point := start+dir*distance
		for j in 2:
			var tip := point+dir*(20.-j*20.)
			var shape := PackedVector2Array([tip-dir*14.-normal,tip,tip-dir*14.+normal])
			c.draw_polyline(shape,Color(INK,alpha),14,true)
			c.draw_polyline(shape,Color(Color("ffed8b") if active else Color.WHITE,alpha),7,true)


static func sign_at(c: Node2D, foot: Vector2, time: float, selected: bool):
	var y := 114.+sin(time*4.)*4.
	var point := foot-Vector2(0,y)
	c.draw_line(foot-Vector2(0,HEIGHT),point,INK,8,true)
	c.draw_line(foot-Vector2(0,HEIGHT),point,HOT,3,true)
	c.draw_texture_rect(SIGN,Rect2(point-Vector2(83,30),Vector2(166,60)),false)
	if selected:
		c.draw_line(point+Vector2(-59,20),point+Vector2(-17,20),Color("ffec70"),4,true)
		c.draw_line(point+Vector2(17,20),point+Vector2(59,20),Color("ffec70"),4,true)
