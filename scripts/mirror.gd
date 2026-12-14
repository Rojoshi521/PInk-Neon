extends "res://scripts/npc_wander.gd"

const Shard = preload("res://scripts/effects/mirror_shard.gd")
var is_copy := false
var life := 8.
var copies := []
var reflect_cd := 3.5
var split_cd := 8.
var reflect_left := 0.
var split_left := 0.


func _ready() -> void:
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/mirror.gdshader")
	hit_material.set_shader_parameter("replica",is_copy)
	sprite.pose(self,0.)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	hit_material.set_shader_parameter("guard",sprite.guard)
	hit_material.set_shader_parameter("phase",sprite.split)
	hit_material.set_shader_parameter("sweep",sprite.clock*.34)


func _can_aim_walk() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if not dead:
		if is_copy:
			life -= delta
			if life <= 0:
				_go_down()
				return
		if frozen_time <= 0:
			var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
			reflect_left = maxf(0.,reflect_left-dt)
			if split_left > 0:
				var before := split_left
				split_left = maxf(0.,split_left-dt)
				if before > .36 and split_left <= .36:
					_spawn_copies()
			if state == State.CHASE:
				reflect_cd -= dt
				split_cd -= dt
	super._physics_process(delta)


func _chase(delta: float) -> void:
	if not is_copy and reflect_left <= 0 and split_left <= 0 and emp_timer <= 0 and _can_see_player(true):
		if split_cd <= 0:
			EnemyAudio.play(self,"mirror_split")
			split_left = .72
			split_cd = 20.
			_shatter(50)
		elif reflect_cd <= 0:
			EnemyAudio.play(self,"mirror_guard")
			reflect_left = 3.
			reflect_cd = 12.
	if reflect_left > 0 or split_left > 0:
		velocity = Vector2.ZERO
		anim_action = "idle"
		nameplate.status = "REFLECT" if reflect_left > 0 else ""
		return
	super._chase(delta)


func _use_ability(_m: float) -> void:
	if not is_copy:
		reflect_cd = 0.


func _shoot() -> void:
	if reflect_left > 0 or split_left > 0:
		return
	sprite.flick = 1.
	sprite.pose(self,0.)
	super._shoot()


func _muzzle_offset() -> Vector2:
	return sprite.hand


func _new_bullet() -> Bullet:
	return Shard.new()


func _shot_directions(dir: Vector2) -> Array[Vector2]:
	return [dir.rotated(-.18),dir,dir.rotated(.18)]


func reflect_shot(shot: Node2D, impact_height: float) -> bool:
	if dead or reflect_left <= 0 or frozen_time > 0:
		return false
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	if not hero or hero.dead:
		return false
	var offset := hero.global_position - (shot.global_position+Vector2.DOWN*impact_height)
	EnemyAudio.play(self,"mirror_reflect")
	var reflected := Shard.new()
	reflected.bounced = true
	reflected.direction = offset.normalized()
	reflected.damage = shot.damage*.4
	reflected.speed = 950
	reflected.height = impact_height
	reflected.height_rate = (hero.height+85-impact_height)/maxf(60,offset.length())
	reflected.info = {"kind":"bullet","attacker":self}
	for npc in get_tree().get_nodes_in_group("npc"):
		reflected.exclude.append(npc.get_rid())
		for part in ["Hitbox","FeetHitbox"]:
			if npc.has_node(part):
				reflected.exclude.append(npc.get_node(part).get_rid())
	get_parent().add_child(reflected)
	reflected.global_position = shot.global_position
	return true


func _spawn_copies() -> void:
	var nav := get_world_2d().navigation_map
	var lateral := (player.global_position-global_position).normalized().orthogonal() if is_instance_valid(player) else Vector2.RIGHT
	for sign_side in [-1,1]:
		var echo = load("res://scenes/characters/mirror.tscn").instantiate()
		echo.is_copy = true
		echo.respawn_time = 0.
		echo.shoot_damage = shoot_damage*.3
		echo.max_health = max_health
		echo.keep_distance = keep_distance+sign_side*72
		echo.position = position
		echo.on_piece = on_piece
		echo.height = height
		if not on_piece and NavigationServer2D.map_get_iteration_id(nav) > 0:
			var dest := NavigationServer2D.map_get_closest_point(nav,global_position+lateral*sign_side*155)
			var route := NavigationServer2D.map_get_path(nav,global_position,dest,true)
			if not route.is_empty() and route[-1].distance_to(dest) < 5:
				echo.position = get_parent().to_local(dest)
		get_parent().add_child(echo)
		echo.player = player
		echo.facing = facing
		echo._set_state(State.CHASE)
		echo._shatter(28)
		copies.append(echo)


func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if dead:
		return
	if is_copy:
		_go_down()
		return
	sprite.crack = .45
	super.hit(damage,point,direction,info)


func _on_eliminated() -> void:
	sprite.hide()
	_shatter(45 if is_copy else 160)
	if is_copy:
		queue_free()
		return
	for echo in copies:
		if is_instance_valid(echo) and not echo.dead:
			echo._go_down()
	copies.clear()
	super._on_eliminated()


func _come_back() -> void:
	reflect_left = 0
	split_left = 0
	reflect_cd = 3.5
	split_cd = 8.
	sprite.show()
	super._come_back()


func _shatter(count: int) -> void:
	var burst := Glass.new()
	burst.count = count
	burst.position = position-Vector2.DOWN*height
	get_parent().add_child(burst)


class Glass extends Node2D:
	var count := 0
	var t := 0.

	func _process(delta: float) -> void:
		t += delta*1.35
		if t >= 1:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		for i in count:
			var angle := i*2.4
			var pos := Vector2(sin(i*13.7)*27,-fmod(i*61.,155.))
			pos += Vector2(cos(angle)*151,sin(angle)*112-85)*t+Vector2.DOWN*188*t*t
			var dir := Vector2.RIGHT.rotated(angle+t*9)*(4+fmod(i*7.3,10.))
			var color := Color.from_hsv(fmod(.86+i*.114,1.),.58,1.,1.-t)
			draw_colored_polygon([pos-dir,pos+dir,pos+dir.orthogonal()*.44],color)
			draw_line(pos-dir,pos+dir,Color(1,1,1,1.-t),1.,true)
