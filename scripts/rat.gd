extends "res://scripts/npc_wander.gd"

const CONTACT := .26
const WINDUP := .72
const RADIUS := 92.0
const REACH := 390.0
@export var bite_damage := 11.0
@export var shock_damage := 23.0
@export var shock_cooldown := 7.0
var cooldown := 1.5
var action := ""
var elapsed := 0.0
var mark := Vector2.ZERO
var axis := Vector2.RIGHT
var connected := false


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _begin(next: String) -> void:
	action = next
	elapsed = 0
	velocity = Vector2.ZERO


func _in_range(radius: float) -> bool:
	if not _can_see_player(true) or absf(player.height-height) > 36:
		return false
	var offset := player.global_position-global_position
	if (offset*Vector2(1,1.6)).length() > radius:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position,player.global_position,17,
		_target_exclusions())
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _chase(delta: float) -> void:
	cooldown -= delta
	var before := elapsed
	elapsed += delta
	match action:
		"bite":
			if before < CONTACT and elapsed >= CONTACT:
				EnemyAudio.play(self,"rat_bite",EnemyAudio.Lane.ATTACK)
			if before < CONTACT and elapsed >= CONTACT and _in_range(104):
				if axis.dot(global_position.direction_to(player.global_position)) > .45:
					player.hit(bite_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,48+player.height),
						axis,{"kind":"melee","attacker":self})
			if elapsed >= .88:
				_begin("")
		"shock":
			if before < WINDUP and elapsed >= WINDUP:
				EnemyAudio.play(self,"rat_shock")
				if _in_range(REACH+RADIUS) and ((player.global_position-mark)*Vector2(1,2)).length() <= RADIUS:
					connected = true
					player.hit(shock_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,75+player.height),
						axis,{"kind":"beam","attacker":self,"knockback":110.0})
			if elapsed >= WINDUP+.52:
				_begin("")
		_:
			if not _can_see_player(true):
				super._chase(delta)
				return
			_see_player_at()
			axis = global_position.direction_to(last_seen)
			_face(axis)
			if cooldown <= 0 and _in_range(REACH):
				mark = last_seen
				connected = false
				cooldown = shock_cooldown
				_begin("shock")
			elif _in_range(88):
				_begin("bite")
			else:
				_move_to(last_seen,chase_speed,delta,last_seen_piece)
				anim_action = "run"


func _shoot() -> void:
	pass


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		cooldown = 0


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	_begin("")
	super.stagger(seconds,push)


func _teleport(light: Node) -> Node:
	_begin("")
	return super._teleport(light)


func _go_down() -> void:
	_begin("")
	super._go_down()


func _come_back() -> void:
	cooldown = 1.5
	super._come_back()


func _draw() -> void:
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,33,Color(0,0,0,.48))
	if action!="shock" or elapsed>=WINDUP:
		return
	var center := (mark-global_position)*Vector2(1,2)
	draw_circle(center,RADIUS,Color(1,.1,.55,.18))
	draw_arc(center,RADIUS,0,TAU,56,Color("ff35a2"),4,true)
	draw_arc(center,RADIUS*(1-elapsed/WINDUP),0,TAU,56,Color("96faff"),4,true)
