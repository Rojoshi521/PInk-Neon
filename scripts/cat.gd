extends "res://scripts/npc_wander.gd"

const CONTACT := .26
const WINDUP := .68
@export var claw_damage := 13.0
@export var hairball_cooldown := 7.0
var cooldown := 1.5
var action := ""
var elapsed := 0.0
var axis := Vector2.RIGHT
var start := Vector2.ZERO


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
		var before := elapsed
		elapsed += delta
		if action=="hairball":
			if before < WINDUP and elapsed >= WINDUP and is_instance_valid(player) and not player.dead:
				sprite.pose(self,0)
				super._shoot()
			if elapsed >= WINDUP+.46:
				_begin("")
		else:
			if before < CONTACT and elapsed >= CONTACT:
				EnemyAudio.play(self,"cat_claw",EnemyAudio.Lane.ATTACK)
			if before < CONTACT and elapsed >= CONTACT and _in_range(105):
				if axis.dot(global_position.direction_to(player.global_position)) > .45:
					player.hit(claw_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,58+player.height),
						axis,{"kind":"melee","attacker":self})
			if elapsed >= .92:
				_begin("")
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	axis = global_position.direction_to(last_seen)
	_face(axis)
	if cooldown <= 0 and _in_range(620):
		cooldown = hairball_cooldown
		_begin("hairball")
		# Lock the ground path to the mouth position at release.
		start = Vector2(sprite.release_x(self),0)
		axis = (last_seen-global_position-start).normalized()
	elif _in_range(88):
		_begin("claw")
	else:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
		anim_action = "run"


func _new_bullet() -> Bullet:
	return preload("res://scripts/effects/hairball.gd").new()


func _muzzle_offset() -> Vector2:
	return Vector2(start.x,sprite.mouth.y)


func _shot_directions(_dir: Vector2) -> Array[Vector2]:
	return [axis]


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
	if action != "hairball" or elapsed >= WINDUP:
		return
	draw_set_transform(Vector2.UP*height,0,Vector2.ONE)
	var end := start+axis*bullet_range
	draw_line(start,end,Color(1,.08,.52,.22),12,true)
	draw_dashed_line(start,end,Color(1,.36,.78,.9),2,14)
	draw_line(start,start.lerp(end,elapsed/WINDUP),Color("fff3a6"),3,true)
