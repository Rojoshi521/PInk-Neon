extends "res://scripts/npc_wander.gd"
@export var unit_scene: PackedScene
@export var deploy_cooldown := 13.0
var unit: Node2D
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
	return sprite.shot_origin()


func _shoot() -> void:
	sprite.prepare_shot(self)
	super._shoot()


func _find_spot() -> bool:
	var axis := (player.global_position-global_position).normalized()
	for angle in [.8,-.8,0.0,1.57,-1.57,PI]:
		var offset := axis.rotated(angle)*Vector2(91,60)
		if offset.is_zero_approx() or test_move(global_transform,offset):
			continue
		var spot := global_position+offset
		var level := Walkable.level_height(get_tree(),spot,on_piece)
		if absf(level[0]-height) > 8 or (on_piece != null and level[1] == null):
			continue
		if player.global_position.distance_to(spot) < 74:
			continue
		placement = spot
		return true
	return false


func _chase(delta: float) -> void:
	_deploy_cd -= delta
	if _move == "deploy":
		velocity = Vector2.ZERO
		var previous := _move_t
		_move_t += delta
		if previous < .56 and _move_t >= .56:
			if is_instance_valid(player) and _find_spot():
				EnemyAudio.play(self,_shot_sound()+"_deploy")
				unit = unit_scene.instantiate()
				unit.position = get_parent().to_local(placement)
				unit.on_piece = on_piece
				unit.player = player
				get_parent().add_child(unit)
				_deploy_cd = deploy_cooldown
			else:
				_deploy_cd = 1
		if _move_t >= 1:
			_move = ""
			fire_timer = draw_time
		return
	if _deploy_cd <= 0 and not is_instance_valid(unit) and _can_see_player(true) and _find_spot():
		_move = "deploy"
		_move_t = 0
		velocity = Vector2.ZERO
		_face(placement-global_position)
		_say("DEPLOY","orange")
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
	if is_instance_valid(unit) and not unit.dead:
		unit._go_down()
	super._go_down()


func _come_back() -> void:
	_deploy_cd = 3
	super._come_back()


func _exit_tree() -> void:
	if is_instance_valid(unit):
		unit.queue_free()
