extends "res://scripts/effects/grenade.gd"
const LIME := Color("caff20")
const VIAL := Rect2(1310,762,113,225)
var poison_dps := 3.0


func _explode() -> void:
	_damage_barrels("toxic")
	EnemyAudio.at(self,to,"hermit_cloud")
	remove_from_group("enemy_grenade")
	_boom_t = 0
	var p = get_tree().get_first_node_in_group("player")
	if not p or p.dead or absf(p.height-to_height) >= 40:
		return
	if ((p.global_position-to)*Vector2(1,2)).length() <= radius:
		var mult := Run.enemy_damage_mult()
		p.hit(damage*mult,p.global_position-Vector2(0,100+p.height),(to-from).normalized(),
			{"kind":"explosive","poison":poison_dps*mult,"source_name":source_name,"attacker":thrower if is_instance_valid(thrower) else null})


func _draw() -> void:
	var center := to-Vector2.DOWN*to_height
	if _boom_t >= 0:
		var k := _boom_t/.45
		_ellipse(center,radius,Color(LIME,.42*(1-k)),true)
		_ellipse(center,radius*sqrt(k),Color(LIME,1-k),false,5)
		for i in 22:
			var pos := center+Vector2.from_angle(i*2.4)*Vector2(1,.5)*radius*sqrt(k*i/22.0)
			pos.y -= k*(30+i%5*16)
			draw_circle(pos,12+25*k,Color("86e52b",.45*(1-k)))
			draw_circle(pos,5+7*k,Color(LIME,1-k),false,2,true)
		return
	var progress := _t/(flight_time+fuse)
	_ellipse(center,radius,Color(LIME,.08+.12*progress),true)
	_ellipse(center,radius,Color("242118"),false,5)
	_ellipse(center,radius,LIME,false,2)
	_ellipse(center,radius*(1-progress),Color.WHITE,false,1.5)
	var k := minf(1,_t/flight_time)
	var lift := lerpf(from_height,to_height+14,k)+arc_height*4*k*(1-k)
	draw_set_transform(floor_position()-Vector2.DOWN*lift,TAU*k,Vector2.ONE)
	draw_circle(Vector2.ZERO,21,Color(LIME,.26))
	draw_texture_rect_region(preload("res://art/hermit/hermit.png"),Rect2(-9,-18,18,36),VIAL)
