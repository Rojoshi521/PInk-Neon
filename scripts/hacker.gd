extends "res://scripts/npc_wander.gd"
const HackGrenade = preload("res://scripts/effects/hack_grenade.gd")
@export var hack_radius := 260.0
@export var hack_duration := 4.0
@export var hack_cooldown := 12.0
const RELEASE := .48
const RECOVERY := .88
var _move := ""
var _move_t := 0.0
var _hack_cd := 2.5
var _landing := Vector2.ZERO
var _lift := 0.0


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


func _chase(delta: float) -> void:
	_hack_cd = maxf(0,_hack_cd-delta)
	if _move == "throw":
		var previous := _move_t
		_move_t += delta
		velocity = Vector2.ZERO
		if previous < RELEASE and _move_t >= RELEASE:
			sprite.pose(self,0)
			EnemyAudio.play(self,"hacker_throw")
			var g := HackGrenade.new()
			g.thrower = self
			g.from = global_position + Vector2(sprite.throw_hand.x,0)
			g.from_height = height - sprite.throw_hand.y
			g.to = _landing
			g.to_height = _lift
			g.radius = hack_radius
			g.duration = hack_duration
			g.fuse = 1.1
			get_parent().add_child(g)
		if _move_t >= RECOVERY:
			_move = ""
			anim_action = aim_anim
			fire_timer = draw_time
		return
	if _hack_cd <= 0 and _burst_n == 0 and _can_see_player(true) and player.is_in_group("player") and global_position.distance_to(player.global_position) <= 690:
		_move = "throw"
		_move_t = 0
		_hack_cd = hack_cooldown
		velocity = Vector2.ZERO
		anim_action = "throw"
		_landing = player.global_position
		_lift = player.height
		_face(_landing-global_position)
		_say("HACK", "pink")
		return
	super._chase(delta)


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	super._go_down()


func _come_back() -> void:
	_hack_cd = 2.5
	_burst_n = 0
	super._come_back()
