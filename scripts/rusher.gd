extends "res://scripts/npc_wander.gd"

const Trail = preload("res://scripts/effects/rusher_trail.gd")
const Sparks = preload("res://scripts/effects/sparks.gd")
var action := ""
var elapsed := 0.
var rush_dir := Vector2.RIGHT
var dashes_left := 0
var tagged := false
var trail: Node2D
var blitz_cd := 3.8
var dump_cd := 9.
var boost := 0.
var exhausted := 0.
var overlit := 0.
var orbit := 1.
var pass_through := []


func _ready() -> void:
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/rusher.gdshader")
	_sync_orange()
	sprite.pose(self,0.)


func _sync_orange() -> void:
	if exhausted > 0 or dead:
		buffs.erase("speed")
	else:
		buffs["speed"] = INF
		_speed_boost = light_speed_boost*(2. if overlit > 0 else 1.)


func light_hit(colour: String, light: Node) -> Variant:
	if light is Trail and light.runner == self:
		return null
	var result = super.light_hit(colour,light)
	if colour == "orange" and not dead and frozen_time <= 0 and emp_timer <= 0 and not (light and light.has_method("is_friendly") and light.is_friendly()):
		overlit = 4.
		_sync_orange()
	return result


func _speed_mult() -> float:
	return super._speed_mult()*(1.4 if boost > 0 else 1.)


func _physics_process(delta: float) -> void:
	if not dead and frozen_time <= 0:
		if boost > 0:
			stasis_timer = 0.
		var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
		overlit = maxf(0.,overlit-dt)
		exhausted = maxf(0.,exhausted-dt)
		if boost > 0:
			boost = maxf(0.,boost-dt)
			if boost <= 0:
				exhausted = 3.
		_sync_orange()
		if state == State.CHASE:
			blitz_cd -= dt
			dump_cd -= dt
			fire_timer -= dt*(2. if boost > 0 else 1.)
	super._physics_process(delta)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	hit_material.set_shader_parameter("charge",sprite.charge)
	hit_material.set_shader_parameter("pulse",.5+.5*sin(sprite.clock*6.))
	hit_material.set_shader_parameter("dimmed",exhausted > 0)
	queue_redraw()


func _shot_directions(dir: Vector2) -> Array[Vector2]:
	var spread: Array[Vector2] = []
	for i in 8:
		spread.append(dir.rotated((i-3.5)*.098))
	return spread


func _muzzle_offset() -> Vector2:
	return sprite.shot_origin()


func _shoot() -> void:
	if action != "slide" or not _can_see_player(true):
		return
	_face(player.global_position-global_position)
	sprite.prepare_shot(self)
	super._shoot()


func _use_ability(_m: float) -> void:
	blitz_cd = 0.


func _begin(move: String) -> void:
	_restore_collisions()
	if move in ["inject","slide","dash","stun"]:
		EnemyAudio.play(self,"rusher_"+move)
	action = move
	elapsed = 0.
	velocity = Vector2.ZERO
	match move:
		"slide","dash":
			# A rushing enemy passes through actors, while terrain still blocks the rush.
			var existing := get_collision_exceptions()
			for body in get_tree().get_nodes_in_group("player")+get_tree().get_nodes_in_group("npc"):
				if body is PhysicsBody2D and body != self and body not in existing:
					add_collision_exception_with(body)
					pass_through.append(body)
					body.tree_exiting.connect(_forget_body.bind(body), CONNECT_ONE_SHOT)
			rush_dir = global_position.direction_to(player.global_position)
			if rush_dir.is_zero_approx():
				rush_dir = Vector2.RIGHT
			_face(rush_dir)
			if move == "dash":
				tagged = false
				trail = Trail.new()
				trail.runner = self
				trail.position = position
				trail.mount_lift = height
				get_parent().add_child(trail)
				trail.extend_to(global_position,height)
			else:
				fire_timer = fire_interval_min
				orbit *= -1.
		"windup":
			_face(player.global_position-global_position)
			nameplate.status = "BLITZ"
		"inject":
			dump_cd = 22.
			nameplate.status = "ADRENALINE"
		"stun":
			dashes_left = 0
			nameplate.status = "STUNNED"
		"":
			nameplate.status = "!"


func _forget_body(body: PhysicsBody2D) -> void:
	# Summons can be destroyed mid-dash. Remove the exception while their
	# physics body still exists, before the next rush enumerates exceptions.
	remove_collision_exception_with(body)
	pass_through.erase(body)


func _restore_collisions() -> void:
	for body in pass_through:
		if is_instance_valid(body):
			if body.tree_exiting.is_connected(_forget_body.bind(body)):
				body.tree_exiting.disconnect(_forget_body.bind(body))
			remove_collision_exception_with(body)
	pass_through.clear()


func _set_state(s: State) -> void:
	if s != State.CHASE and action != "":
		_begin("")
	super._set_state(s)


func _chase(delta: float) -> void:
	if not is_instance_valid(player) or player.get("dead") == true:
		_begin("")
		return
	if action != "":
		_advance(delta)
		return
	var dist := global_position.distance_to(player.global_position)
	var visible_target := _can_see_player(true)
	if not visible_target or absf(height-float(player.get("height"))) > 38 or dist > 530:
		if visible_target:
			_see_player_at()
			_move_to(last_seen,chase_speed,delta,last_seen_piece)
			anim_action = "run"
		else:
			super._chase(delta)
		return
	_see_player_at()
	lost_timer = 0.
	if emp_timer <= 0 and dump_cd <= 0:
		_begin("inject")
	elif emp_timer <= 0 and blitz_cd <= 0:
		dashes_left = 3
		blitz_cd = 14.
		_begin("windup")
	elif dist <= aim_range and fire_timer <= 0:
		_begin("slide")
	else:
		anim_action = "run"
		var goal := last_seen
		if dist < aim_range and fire_timer > .3 and on_piece == null and last_seen_piece == null:
			goal += global_position.direction_to(last_seen).orthogonal()*orbit*keep_distance
		_move_to(goal,chase_speed,delta,last_seen_piece)


func _advance(delta: float) -> void:
	var before := elapsed
	elapsed += delta
	match action:
		"inject":
			if before < .42 and elapsed >= .42:
				boost = 6.
				fire_timer = minf(.45,fire_timer)
				_burst()
			if elapsed >= .7:
				_begin("")
		"stun":
			if elapsed >= 1.5:
				_begin("")
		"windup":
			if elapsed >= (.48 if dashes_left == 3 else .23):
				if _can_see_player(true):
					_begin("dash")
				else:
					_begin("")
		"slide":
			_travel(260.*(1.-smoothstep(.22,.53,elapsed)))
			if before < .19 and elapsed >= .19:
				_shoot()
			if elapsed >= .53:
				_begin("")
		"dash":
			var blocked := _travel(840.)
			if is_instance_valid(trail):
				trail.extend_to(global_position,height)
			var offset := (player.global_position-global_position)*Vector2(1,2)
			if not tagged and offset.length() < 76 and absf(height-float(player.get("height"))) < 38 and _can_see_player(true):
				tagged = true
				player.hit(12*Run.enemy_damage_mult(),player.global_position-Vector2(0,85+height),rush_dir,{"attacker":self,"kind":"melee"})
			if blocked:
				_burst()
				_begin("stun")
			elif elapsed >= .34:
				dashes_left -= 1
				_begin("windup" if dashes_left > 0 else "")


func _travel(speed: float) -> bool:
	velocity = rush_dir*speed*Pace.MOVEMENT*_speed_mult()
	if velocity.is_zero_approx():
		return false
	if not _can_step(velocity*get_physics_process_delta_time()):
		velocity = Vector2.ZERO
		return true
	var blocked := move_and_slide()
	_update_height()
	return blocked


func _burst() -> void:
	for i in 3:
		var sparks := Sparks.take(Sparks) as Sparks
		sparks.position = position-Vector2.DOWN*(height+95)
		sparks.direction = Vector2.from_angle(TAU*i/3)
		sparks.life = .45
		sparks.color = bullet_color
		get_parent().add_child(sparks)


func _go_down() -> void:
	_burst()
	var steam := Vapor.new()
	steam.position = position+Vector2(-sprite.forward.x*sprite.mirror*28,-height-96)
	get_parent().add_child(steam)
	var skid := velocity.normalized()*48.
	if not skid.is_zero_approx() and _can_step(skid) and not test_move(global_transform,skid):
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(self,"position",position+skid,.34)
	_restore_collisions()
	action = ""
	boost = 0
	super._go_down()


func _come_back() -> void:
	super._come_back()
	exhausted = 0
	overlit = 0
	blitz_cd = 3.8
	dump_cd = 9.
	_sync_orange()


func _draw() -> void:
	super._draw()
	if action == "windup" and is_instance_valid(player):
		var at := Vector2.UP*height
		var dir := global_position.direction_to(player.global_position)
		draw_line(at,at+dir*380,Color(1,.44,.05,.36),7,true)
		draw_line(at,at+dir*380,Color(1,.8,.28,.8),1.5,true)


class Vapor extends Node2D:
	var age := 0.

	func _process(delta: float) -> void:
		age += delta
		if age >= .9:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		for i in 20:
			var t := clampf((age-i*.012)/.64,0.,1.)
			if t <= 0 or t >= 1:
				continue
			var p := Vector2(sin(i*2.4)*68,-45-fmod(i*19.,82.))*t
			draw_circle(p,7+t*24,Color(1,.31+.36*t,.05,.24*(1.-t)))
