extends "res://scripts/npc_wander.gd"
const SoundWave = preload("res://scripts/effects/celebrity_wave.gd")
@export var encore_radius := 410.0
@export var encore_duration := 5.0
@export var encore_cooldown := 10.0
var _encore_cd := 2.6
var _move := ""
var _move_t := 0.0
var _target := Vector2.ZERO


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func _shoot() -> void:
	_move = "aim"
	_move_t = 0
	velocity = Vector2.ZERO
	_target = player.global_position


func _allies() -> Array:
	var nearby := []
	for ally in get_tree().get_nodes_in_group("npc"):
		if ally == self or ally.dead or not ally.has_method("_speed_mult"):
			continue
		var offset: Vector2 = (ally.global_position-global_position)*Vector2(1,2)
		if offset.length() <= encore_radius:
			nearby.append(ally)
	return nearby


func _chase(delta: float) -> void:
	_encore_cd -= delta
	if _move != "":
		var previous := _move_t
		_move_t += delta
		velocity = Vector2.ZERO
		if previous < .43 and _move_t >= .43:
			_release()
		if _move_t >= .87:
			_move = ""
		return
	if _encore_cd <= 0 and _can_see_player(true):
		_encore_cd = .4
		if not _allies().is_empty():
			_move = "encore"
			_move_t = 0
			velocity = Vector2.ZERO
			_face(player.global_position-global_position)
			_say("ENCORE","orange")
			return
	super._chase(delta)


func _release() -> void:
	var wave := SoundWave.new()
	wave.source = self
	wave.lift = height
	if _move == "encore":
		for ally in _allies():
			ally.buffs["encore"] = maxf(ally.buffs.get("encore",0),encore_duration)
		_encore_cd = encore_cooldown
		wave.radius = encore_radius
	else:
		if not is_instance_valid(player) or not _can_see_player(true):
			wave.free()
			return
		sprite.pose(self,0)
		wave.mic = sprite.mic
		wave.target = player
		wave.target_lift = float(player.get("height")) if player.get("height") != null else 0.0
		wave.target_distance = maxf(1,global_position.distance_to(_target))
		wave.axis = (_target-global_position).normalized()
		if wave.axis.is_zero_approx():
			wave.axis = Vector2.RIGHT
		wave.damage = shoot_damage*(1+_damage_boost if buffs.has("gun") else 1)
	EnemyAudio.play(self,"celebrity_encore" if wave.radius > 0 else "celebrity")
	wave.position = position
	get_parent().add_child(wave)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_encore_cd = 0


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	super._go_down()


func _come_back() -> void:
	_encore_cd = 2.6
	super._come_back()
