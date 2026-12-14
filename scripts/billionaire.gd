extends "res://scripts/npc_wander.gd"
const Guard = preload("res://scenes/characters/guard_h1.tscn")
@export var bonus_scrap := 15
@export var call_delay := 3.0
var _called := false
var _move := ""
var _move_t := 0.0
var _call_in := 0.0
var placement := Vector2.ZERO


func _ready() -> void:
	super._ready()
	_call_in = call_delay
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
		var offset := axis.rotated(angle)*Vector2(174,115)
		if offset.is_zero_approx() or test_move(global_transform,offset):
			continue
		var spot := global_position+offset
		var level := Walkable.level_height(get_tree(),spot,on_piece)
		if absf(level[0]-height) > 8 or (on_piece != null and level[1] == null):
			continue
		var map := get_world_2d().navigation_map
		if on_piece == null and not NavigationServer2D.map_get_regions(map).is_empty():
			if NavigationServer2D.map_get_iteration_id(map) == 0:
				return false
			if NavigationServer2D.map_get_closest_point(map,spot).distance_to(spot) > 12:
				continue
		if player.global_position.distance_to(spot) < 125:
			continue
		placement = spot
		return true
	return false


func _chase(delta: float) -> void:
	if _move == "call":
		var previous := _move_t
		_move_t += delta
		velocity = Vector2.ZERO
		if previous < .6 and _move_t >= .6:
			if is_instance_valid(player) and _find_spot():
				_summon()
			else:
				_call_in = 1
		if _move_t >= 1.05:
			_move = ""
			fire_timer = draw_time
		return
	_call_in -= delta
	if not _called and _call_in <= 0 and _can_see_player(true):
		_call_in = .75
		if _find_spot():
			_move = "call"
			_move_t = 0
			velocity = Vector2.ZERO
			_face(player.global_position-global_position)
			EnemyAudio.play(self,"billionaire_call")
			_say("SECURITY!", "orange")
			return
	super._chase(delta)


func _summon() -> void:
	_called = true
	var guard = Guard.instantiate()
	guard.respawn_time = 0
	guard.max_health *= Run.enemy_health_mult()
	guard.position = get_parent().to_local(placement)
	guard.on_piece = on_piece
	get_parent().add_child(guard)
	guard.player = get_tree().get_first_node_in_group("player")
	guard._update_height()
	if guard.player:
		guard._see_player_at()
		guard._face(guard.player.global_position-placement)
		guard._set_state(State.CHASE)
	get_tree().call_group("run_director","register_reinforcement",self,guard)
	_flash(placement-Vector2.DOWN*guard.height)


func _use_ability(_m: float) -> void:
	if not _called and is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_call_in = 0


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	super._go_down()


func _come_back() -> void:
	_called = false
	_call_in = call_delay
	super._come_back()
