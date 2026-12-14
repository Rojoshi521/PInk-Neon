extends "res://scripts/npc_wander.gd"

const CONTACT := .24
const BITE_RADIUS := 44.0
const WINDUP := .58
@export var swipe_damage := 10.0
@export var bite_damage := 17.0
@export var bite_cooldown := 7.0
@export var slow_strength := .35
@export var slow_duration := 2.5
var cooldown := 1.5
var action := ""
var elapsed := 0.0
var axis := Vector2.RIGHT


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
	if action != "":
		var biting := action == "bite"
		var contact := WINDUP if biting else CONTACT
		var before := elapsed
		elapsed += delta
		if before < contact and elapsed >= contact:
			EnemyAudio.play(self,"ferret_bite" if biting else "ferret_swipe",EnemyAudio.Lane.ATTACK)
		if before < contact and elapsed >= contact and _in_range(150 if biting else 100):
			var offset := player.global_position-global_position
			var inside := ((offset-_bite_center())*Vector2(1,2)).length() <= BITE_RADIUS if biting else axis.dot(offset.normalized()) > .42
			if inside:
				_strike(biting)
		if elapsed >= contact+.58:
			_begin("")
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	axis = global_position.direction_to(last_seen)
	_face(axis)
	if cooldown <= 0 and _in_range(101):
		cooldown = bite_cooldown
		_begin("bite")
	elif _in_range(85):
		_begin("swipe")
	else:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
		anim_action = "run"


func _strike(biting: bool) -> void:
	var target := player
	if target.is_in_group("player") and target.invulnerable > 0:
		return
	var damage := bite_damage if biting else swipe_damage
	target.hit(damage*Run.enemy_damage_mult(),target.global_position-Vector2(0,58+target.height),
		axis,{"kind":"melee","attacker":self})
	if biting and target.is_in_group("player") and not target.dead:
		target._start_debuff("ferret_slow",slow_duration,slow_strength)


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


func _bite_center() -> Vector2:
	return (axis*Vector2(1,1.6)).normalized()*78*Vector2(1,.625)


func _draw() -> void:
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,33,Color(0,0,0,.48))
	if action != "bite" or elapsed >= WINDUP:
		return
	var center := _bite_center()*Vector2(1,2)
	draw_circle(center,BITE_RADIUS,Color(1,.07,.46,.23))
	draw_arc(center,BITE_RADIUS,0,TAU,40,Color("ff409c"),4,true)
	draw_arc(center,BITE_RADIUS*(1-elapsed/WINDUP),0,TAU,40,Color.WHITE,3,true)
