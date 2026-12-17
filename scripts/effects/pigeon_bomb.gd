extends "res://scripts/effects/grenade.gd"


func _explode() -> void:
	_damage_barrels()
	EnemyAudio.at(self,to,"pigeon_blast")
	remove_from_group("enemy_grenade")
	_boom_t = 0
	var p = get_tree().get_first_node_in_group("player")
	if not p or p.dead or absf(p.height-to_height)>36:
		return
	var offset: Vector2 = p.global_position-to
	if (offset*Vector2(1,2)).length() > radius:
		return
	var ray := PhysicsRayQueryParameters2D.create(to,p.global_position,17,[p.get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return
	p.hit(damage*Run.enemy_damage_mult(),p.global_position-Vector2(0,85+p.height),offset.normalized(),
		{"kind":"explosive","source_name":source_name,"attacker":thrower if is_instance_valid(thrower) else null})


func _draw() -> void:
	if _boom_t >= 0:
		super._draw()
		var k := _boom_t/.45
		for i in 14:
			var point := to-Vector2.DOWN*to_height+Vector2.from_angle(i*2.4)*Vector2(1,.5)*radius*sqrt(k)
			draw_circle(point-Vector2.DOWN*70*sin(k*PI),8*(1-k),Color("ff60aa"))
		return
	var ground := to-Vector2.DOWN*to_height
	var progress := _t/(flight_time+fuse)
	_ellipse(ground,radius,Color(1,.04,.33,.14+.18*progress),true)
	_ellipse(ground,radius,Color("ff397e"),false,2)
	_ellipse(ground,radius*(1-progress),Color("ffea8a"),false,1.5)
	var t := minf(1,_t/flight_time)
	draw_set_transform(ground-Vector2.DOWN*lerpf(from_height-to_height,17,t*t),TAU*t,Vector2.ONE)
	draw_texture_rect_region(preload("res://art/pigeon/pigeon.png"),Rect2(-17,-21,34,42),Rect2(1141,716,186,230))
