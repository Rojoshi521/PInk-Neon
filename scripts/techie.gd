extends "res://scripts/npc_wander.gd"
const Drone = preload("res://scripts/effects/techie_drone.gd")
const PulseLine = preload("res://scripts/effects/techie_line.gd")
const RELEASE := .44
const RECOVERY := .86
@export var line_cooldown := 10.0
@export var line_damage := 18.0
var _line_cd := 4.0
var _move := ""
var _move_t := 0.0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func _shoot() -> void:
	_begin("throw")


func _begin(action: String) -> void:
	_move = action
	_move_t = 0
	velocity = Vector2.ZERO
	anim_action = aim_anim
	_face(player.global_position-global_position)


func _chase(delta: float) -> void:
	_line_cd -= delta
	if _move != "":
		var previous := _move_t
		_move_t += delta
		velocity = Vector2.ZERO
		if previous < RELEASE and _move_t >= RELEASE and _can_see_player(true):
			_release()
		if _move_t >= RECOVERY:
			_move = ""
		return
	if _line_cd <= 0 and _can_see_player(true) and global_position.distance_to(player.global_position) <= aim_range:
		_begin("aim")
		_line_cd = line_cooldown
		_say("PULSE", "cyan")
		return
	super._chase(delta)


func _release() -> void:
	var mult := 1.0 + _damage_boost if buffs.has("gun") else 1.0
	if _move == "aim":
		EnemyAudio.play(self,"techie_pulse")
		var wave := PulseLine.new()
		wave.source = self
		wave.damage = line_damage * mult
		wave.setup(global_position,player.global_position,player.height)
		get_parent().add_child(wave)
		return
	sprite.pose(self,0)
	EnemyAudio.play(self,"techie")
	for wing in [-1,1]:
		var drone := Drone.new()
		drone.thrower = self
		drone.wing = wing
		drone.from = global_position + Vector2(sprite.throw_hand.x,0)
		drone.from_height = height - sprite.throw_hand.y
		drone.to = player.global_position
		drone.to_height = player.height
		drone.flight_time = 1.15 if wing < 0 else 1.52
		drone.fuse = 0
		drone.radius = 82
		drone.damage = shoot_damage * mult
		get_parent().add_child(drone)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_line_cd = 0


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	super._go_down()


func _come_back() -> void:
	_line_cd = 4
	super._come_back()
