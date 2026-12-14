extends "res://scripts/npc_wander.gd"

const Bolt = preload("res://scripts/effects/neon_fist.gd")
const WINDUP := .78
@export var rocket_damage := 31.0
@export var rocket_cooldown := 9.0
var cooldown := 3.0
var charge := 0.0
var remaining := 0
var interval := 0.0
var rocket: Node2D
var recall := 0.0
var return_from := Vector2.ZERO


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	recall = maxf(0,recall-delta*2.6)
	sprite.pose(self,delta)


func _can_aim_walk() -> bool:
	return true


func _muzzle_offset() -> Vector2:
	return sprite.hand*Vector2(sprite.mirror,1)


func _shot_sound() -> String:
	return "surge_rocket" if charge >= WINDUP else "surge"


func _new_bullet() -> Bullet:
	var shot := Bolt.new()
	if charge >= WINDUP:
		shot.rocket = true
		rocket = shot
		shot.tree_exiting.connect(_recall)
	return shot


func _recall() -> void:
	if not dead and is_inside_tree():
		return_from = rocket.global_position
		recall = 1
	rocket = null


func _shoot() -> void:
	if charge == 0 and remaining == 0 and not is_instance_valid(rocket) and recall == 0:
		remaining = 3
		_fire()


func _fire() -> void:
	_face(player.global_position-global_position)
	sprite.aim = 1
	sprite.pose(self,0)
	var normal := shoot_damage
	if charge >= WINDUP:
		shoot_damage = rocket_damage
	else:
		remaining -= 1
		interval = .14
	super._shoot()
	shoot_damage = normal
	sprite.kick = 1


func _chase(delta: float) -> void:
	cooldown -= delta
	if is_instance_valid(rocket) or recall > 0:
		velocity = Vector2.ZERO
		return
	if charge > 0 or remaining > 0:
		velocity = Vector2.ZERO
		if not _can_see_player(true):
			_cancel()
			return
		if remaining > 0:
			interval -= delta
			if interval <= 0:
				_fire()
		else:
			_face(player.global_position-global_position)
			charge += delta
			if charge >= WINDUP:
				_fire()
				charge = 0
				cooldown = rocket_cooldown
				fire_timer = draw_time
		return
	if cooldown <= 0 and _can_see_player(true) and global_position.distance_to(player.global_position) <= aim_range:
		velocity = Vector2.ZERO
		_face(player.global_position-global_position)
		anim_action = aim_anim
		EnemyAudio.play(self,"surge_charge")
		charge = delta
		return
	super._chase(delta)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		cooldown = 0


func _cancel() -> void:
	if charge > 0:
		cooldown = 1
	charge = 0
	remaining = 0


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	_cancel()
	super.stagger(seconds,push)


func _go_down() -> void:
	_cancel()
	recall = 0
	if is_instance_valid(rocket):
		rocket.queue_free()
	super._go_down()


func _come_back() -> void:
	cooldown = 3
	super._come_back()
