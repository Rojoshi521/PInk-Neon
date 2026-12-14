extends "res://scripts/npc_wander.gd"
const Turret = preload("res://scripts/effects/gravity_turret.gd")
const RELEASE := .39
@export var deploy_cooldown := 11.0
var turret: Node2D
var _deploy_cd := 3.0
var _move := ""
var _move_t := 0.0
var placement := Vector2.ZERO


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func _muzzle_offset() -> Vector2:
	return sprite.hand


func _new_bullet() -> Bullet:
	return preload("res://scripts/effects/wrench.gd").new()


func _shoot() -> void:
	_move = "throw"
	_move_t = 0
	velocity = Vector2.ZERO


func _find_spot() -> bool:
	var axis := (player.global_position-global_position).normalized()
	if not player.is_in_group("player") or absf(player.height-height) > 32:
		return false
	for angle in [0.0,.55,-.55]:
		var offset := axis.rotated(angle)*105
		if offset.is_zero_approx() or test_move(global_transform,offset):
			continue
		var spot := global_position+offset
		var level := Walkable.level_height(get_tree(),spot,on_piece)
		if absf(level[0]-height) > 8 or (on_piece != null and level[1] == null):
			continue
		if ((player.global_position-spot)*Vector2(1,2)).length() > Turret.FIELD:
			continue
		if player.global_position.distance_to(spot) < 45:
			continue
		placement = spot
		return true
	return false


func _chase(delta: float) -> void:
	_deploy_cd -= delta
	if _move == "throw":
		var before := _move_t
		_move_t += delta
		velocity = Vector2.ZERO
		if before < RELEASE and _move_t >= RELEASE and _can_see_player(true):
			_face(player.global_position-global_position)
			sprite.pose(self,0)
			super._shoot()
		if _move_t >= .74:
			_move = ""
		return
	if _move == "deploy":
		velocity = Vector2.ZERO
		var previous := _move_t
		_move_t += delta
		if previous < .56 and _move_t >= .56:
			if is_instance_valid(player) and _find_spot():
				EnemyAudio.play(self,"gearhead_deploy")
				turret = Turret.new()
				turret.position = get_parent().to_local(placement)
				turret.height = height
				turret.source = self
				turret.player = player
				get_parent().add_child(turret)
				_deploy_cd = deploy_cooldown
			else:
				_deploy_cd = 1
		if _move_t >= 1:
			_move = ""
			fire_timer = draw_time
		return
	if _deploy_cd <= 0 and not is_instance_valid(turret) and _can_see_player(true) and _find_spot():
		_move = "deploy"
		_move_t = 0
		velocity = Vector2.ZERO
		_face(placement-global_position)
		_say("GRAVITY","orange")
		return
	super._chase(delta)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_deploy_cd = 0


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	if is_instance_valid(turret):
		turret.queue_free()
	super._go_down()


func _come_back() -> void:
	_deploy_cd = 3
	super._come_back()


func _exit_tree() -> void:
	if is_instance_valid(turret):
		turret.queue_free()
