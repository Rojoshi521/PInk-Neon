extends "res://scripts/effects/grenade.gd"
const CYAN := Color("32fcfa")
const INK := Color("120e19")
var wing := 1


static func icon(canvas: Node2D, at: Vector2, time: float, size: float) -> void:
	canvas.draw_set_transform(at,.12*sin(time*9),Vector2.ONE*size)
	for s in [-1,1]:
		var hub := Vector2(22*s,-5)
		canvas.draw_line(Vector2.ZERO,hub,INK,9)
		canvas.draw_circle(hub,7,INK)
		canvas.draw_circle(hub,4,CYAN)
		var blade := Vector2.from_angle(time*39*s)*Vector2(15,4)
		hub.y -= 7
		canvas.draw_line(hub-blade,hub+blade,Color.WHITE,3,true)
		canvas.draw_line(hub-Vector2(14,0),hub+Vector2(14,0),Color(CYAN,.55),4,true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-15,-18),Vector2(-6,-11),Vector2(6,-11),Vector2(15,-18),Vector2(16,7),Vector2(8,13),Vector2(-8,13),Vector2(-16,7)]),INK)
	canvas.draw_rect(Rect2(-12,-6,24,13),Color("56424d"))
	for x in [-7,4]:
		canvas.draw_rect(Rect2(x,-4,4,8),CYAN)
	canvas.draw_line(Vector2(-6,10),Vector2(6,10),CYAN,2)
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _process(delta: float) -> void:
	# Stop tracking before the dive so the warning ring stays put.
	if _t < flight_time-.72:
		var target = get_tree().get_first_node_in_group("player")
		if target and not target.dead:
			to = target.global_position
			to_height = target.height
	super._process(delta)


func floor_position() -> Vector2:
	var t := clampf(_t/flight_time,0,1)
	var dir := ((to-from)*Vector2(1,2)).normalized()
	return from.lerp(to,t) + dir.orthogonal()*Vector2(1,.5)*wing*132*sin(t*PI)


func _explode() -> void:
	_damage_barrels()
	EnemyAudio.at(self,to,"techie_blast")
	remove_from_group("enemy_grenade")
	_boom_t = 0
	var p = get_tree().get_first_node_in_group("player")
	if not p or p.dead or absf(p.height-to_height) >= 40:
		return
	if ((p.global_position-to)*Vector2(1,2)).length() <= radius:
		p.hit(damage*Run.enemy_damage_mult(),p.global_position-Vector2(0,100+p.height),
			(to-from).normalized(),{"kind":"explosive","source_name":source_name,"attacker":thrower if is_instance_valid(thrower) else null})


func _draw() -> void:
	var center := to-Vector2.DOWN*to_height
	if _boom_t >= 0:
		var k := _boom_t/.45
		_ellipse(center,radius,Color(CYAN,.42*(1-k)),true)
		_ellipse(center,radius*sqrt(k),Color(Color.WHITE,1-k),false,5)
		return
	var t := _t/flight_time
	var dive := smoothstep(.65,1,t)
	if flight_time-_t <= .72:
		_ellipse(center,radius,Color(CYAN,.12),true)
		_ellipse(center,radius,INK,false,5)
		_ellipse(center,radius,CYAN,false,2)
		_ellipse(center,radius*(flight_time-_t)/.72,Color.WHITE,false,2)
	var lift := lerpf(from_height,to_height+152,t)+52*sin(PI*t)
	var at := floor_position()-Vector2.DOWN*lerpf(lift,to_height,dive)
	draw_line(at,at-Vector2(0,60*dive),Color(CYAN,.6),6)
	icon(self,at,_t+wing,1)
