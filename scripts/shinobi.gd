extends "res://scripts/npc_wander.gd"
const Star = preload("res://scripts/effects/shuriken.gd")
const RELEASE := .36
const WINDUP := .45
const FLIGHT := .64
const LAND := WINDUP+FLIGHT
const RADIUS := 98.0
@export var leap_damage := 28.0
@export var leap_cooldown := 9.0
var _move := ""
var _move_t := 0.0
var _leap_cd := 3.0
var _start := Vector2.ZERO
var _landing := Vector2.ZERO
var _mark := Vector2.ZERO
var _level := 0.0
var lift := 0.0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _new_bullet() -> Bullet:
	return Star.new()


func _muzzle_offset() -> Vector2:
	return sprite.hand


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.position.y -= lift
	nameplate.position.y = -nameplate_height-height-lift
	$Hitbox.position.y = -height-lift
	sprite.pose(self,delta)
	queue_redraw()


func _shoot() -> void:
	_move = "throw"
	_move_t = 0
	velocity = Vector2.ZERO


func _start_leap() -> bool:
	if not _can_see_player(true) or not player.is_in_group("player") or absf(player.height-height) >= 40:
		return false
	var offset := player.global_position-global_position
	if offset.length() > 515 or offset.length() < 80:
		return false
	_start = global_position
	_mark = player.global_position
	_level = player.height
	# Leave space for both feet at the near edge of the strike.
	_landing = _mark-offset.normalized()*65
	EnemyAudio.play(self,"shinobi_leap")
	_move = "leap"
	_move_t = 0
	_leap_cd = leap_cooldown
	velocity = Vector2.ZERO
	_face(offset)
	return true


func _chase(delta: float) -> void:
	_leap_cd -= delta
	if _move == "":
		if _leap_cd <= 0 and root_timer <= 0 and _start_leap():
			return
		super._chase(delta)
		return
	var previous := _move_t
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "throw":
		if previous < RELEASE and _move_t >= RELEASE and _can_see_player(true):
			_face(player.global_position-global_position)
			sprite.pose(self,0)
			super._shoot()
		if _move_t >= .7:
			_move = ""
		return
	if _move == "leap" and previous < LAND:
		if root_timer > 0:
			_cancel()
			return
		var t := clampf((_move_t-WINDUP)/FLIGHT,0,1)
		lift = 4*111*t*(1-t)
		var step := _start.lerp(_landing,t)-global_position
		if not step.is_zero_approx():
			if not _can_step(step):
				_cancel()
				return
			var contact := move_and_collide(step)
			_update_height()
			if contact and contact.get_collider() != player:
				_cancel()
				return
		if _move_t >= LAND:
			EnemyAudio.play(self,"shinobi_strike")
			_strike()
	if _move_t >= LAND+.68:
		_cancel()


func _strike() -> void:
	if not _can_see_player(true) or not player.is_in_group("player"):
		return
	if absf(player.height-height) >= 40 or absf(player.height-_level) >= 40:
		return
	if ((player.global_position-_mark)*Vector2(1,2)).length() > RADIUS or global_position.distance_to(player.global_position) > 160:
		return
	player.hit(leap_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,95+player.height),
		(_mark-_start).normalized(),{"kind":"melee","attacker":self,"knockback":165.0})


func _cancel() -> void:
	_move = ""
	lift = 0
	fire_timer = draw_time


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	if _move == "leap":
		_cancel()
	super.stagger(seconds,push)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_leap_cd = 0


func _teleport(light: Node) -> Node:
	_cancel()
	return super._teleport(light)


func _go_down() -> void:
	_cancel()
	super._go_down()


func _come_back() -> void:
	_leap_cd = 3
	super._come_back()


func _draw() -> void:
	super._draw()
	if _move != "leap":
		return
	var center := _mark-global_position-Vector2.DOWN*_level
	var k := minf(1,_move_t/LAND)
	var fade := 1-smoothstep(LAND,LAND+.3,_move_t)
	draw_set_transform(center,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,RADIUS,Color(1,.04,.39,(.12+.14*k)*fade))
	draw_arc(Vector2.ZERO,RADIUS,0,TAU,48,Color(1,.09,.52,fade),5,true)
	draw_arc(Vector2.ZERO,RADIUS*(1-k),0,TAU,48,Color(1,.84,.93,fade),3,true)
	for i in 4:
		var dir := Vector2.from_angle(i*PI/2+.78)
		draw_line(dir*76,dir*113,Color(1,.9,1,fade),4,true)
