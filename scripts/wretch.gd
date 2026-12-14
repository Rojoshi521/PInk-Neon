extends "res://scripts/npc_wander.gd"

const CONTACT := .31
const WINDUP := .62
const VENOM := Color("baff39")
@export var claw_damage := 13.0
@export var dash_damage := 16.0
@export var poison_dps := 4.0
@export var dash_cooldown := 8.0
var cooldown := 2.0
var action := ""
var elapsed := 0.0
var lead := 1.0
var axis := Vector2.RIGHT
var distance_left := 0.0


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
		"swipe":
			if before < CONTACT and elapsed >= CONTACT:
				EnemyAudio.play(self,"wretch",EnemyAudio.Lane.ATTACK)
			if before < CONTACT and elapsed >= CONTACT and _in_range(128):
				if axis.dot(global_position.direction_to(player.global_position)) > .5:
					_hit_target(false)
			if elapsed >= .94:
				_begin("")
		"windup":
			if root_timer > 0:
				_begin("recover")
			elif elapsed >= WINDUP:
				EnemyAudio.play(self,"wretch_dash")
				_begin("dash")
		"dash":
			_dash(delta)
		"recover":
			if elapsed >= .56:
				_begin("")
		_:
			if not _can_see_player(true):
				super._chase(delta)
				return
			_see_player_at()
			axis = global_position.direction_to(last_seen)
			_face(axis)
			if cooldown <= 0 and root_timer <= 0 and player.is_in_group("player") and _in_range(590):
				distance_left = global_position.distance_to(last_seen)+70
				cooldown = dash_cooldown
				EnemyAudio.play(self,"wretch_warn")
				_begin("windup")
			elif _in_range(111):
				lead *= -1
				_begin("swipe")
			else:
				_move_to(last_seen,chase_speed,delta,last_seen_piece)
				anim_action = "run"


func _dash(delta: float) -> void:
	if root_timer > 0 or not is_instance_valid(player) or player.dead:
		_begin("recover")
		return
	var travel := minf(distance_left,1050*delta)
	# Check short segments so a slow frame cannot skip contact or a ledge.
	while travel > 0:
		var length := minf(10,travel)
		var step := axis*length
		var level := Walkable.level_height(get_tree(),global_position+step,on_piece)
		if not _can_step(step) or absf(level[0]-height)>24:
			_begin("recover")
			return
		velocity = axis*1050
		var collision := move_and_collide(step)
		_update_height()
		distance_left -= length
		travel -= length
		if (not collision or collision.get_collider()==player) and player.is_in_group("player") and _in_range(97):
			_hit_target(true)
			_begin("recover")
			return
		if collision or distance_left <= 0:
			_begin("recover")
			return


func _hit_target(venomous: bool) -> void:
	var mult := Run.enemy_damage_mult()
	var info := {"kind":"melee","attacker":self,"knockback":135.0 if venomous else 65.0}
	if venomous:
		info.poison = poison_dps*mult
	player.hit((dash_damage if venomous else claw_damage)*mult,
		player.global_position-Vector2(0,88+player.height),axis,info)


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
	cooldown = 2
	super._come_back()


func _draw() -> void:
	super._draw()
	draw_set_transform(Vector2.UP*height,0,Vector2.ONE)
	var side := axis.orthogonal()
	if action == "windup":
		var end := axis*distance_left
		draw_line(Vector2.ZERO,end,Color(VENOM,.16),52)
		for s in [-1,1]:
			draw_line(side*25*s,end+side*25*s,Color(VENOM,.7),2,true)
		for i in 5:
			var at := end*(i+elapsed/WINDUP)/5
			draw_polyline(PackedVector2Array([at+side*12,at+axis*13,at-side*12]),VENOM,4,true)
	elif action == "dash":
		for i in 4:
			var at := Vector2.UP*(28+i*19)
			draw_line(at,at-axis*(75+i*19),Color(VENOM,.68),5,true)
