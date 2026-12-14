extends "res://scripts/npc_wander.gd"
const Vial = preload("res://scripts/effects/poison_grenade.gd")
const RELEASE := .46
const RECOVERY := .9
const WINDUP := .8
const RANGE := 565.0
@export var rage_cooldown := 10.0
@export var melee_damage := 26.0
@export var charge_speed := 790.0
var _move := ""
var _move_t := 0.0
var _rage_cd := 4.0
var _direction := Vector2.ZERO
var _remaining := 0.0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _begin(action: String) -> void:
	_move = action
	_move_t = 0
	velocity = Vector2.ZERO


func _shoot() -> void:
	_begin("throw")


func _throw_vial() -> void:
	sprite.pose(self,0)
	EnemyAudio.play(self,"hermit")
	var vial := Vial.new()
	vial.thrower = self
	vial.from = global_position+Vector2(sprite.throw_hand.x,0)
	vial.from_height = height-sprite.throw_hand.y
	vial.to = player.global_position
	vial.to_height = float(player.get("height")) if player.get("height") != null else 0.0
	vial.damage = shoot_damage*(1+_damage_boost if buffs.has("gun") else 1)
	vial.radius = 155
	vial.arc_height = 102
	vial.fuse = .6
	get_parent().add_child(vial)


func _chase(delta: float) -> void:
	_rage_cd -= delta
	var previous := _move_t
	_move_t += delta
	match _move:
		"throw":
			if previous < RELEASE and _move_t >= RELEASE and _can_see_player(true):
				_throw_vial()
			if _move_t >= RECOVERY:
				_begin("")
		"rage":
			if _move_t >= WINDUP:
				EnemyAudio.play(self,"hermit_charge")
				_begin("charge")
		"charge":
			_charge(delta)
		"recover":
			if _move_t >= .75:
				_begin("")
				fire_timer = draw_time
		_:
			if _rage_cd <= 0 and _can_see_player(true) and player.is_in_group("player"):
				var offset := player.global_position-global_position
				if offset.length() <= RANGE and absf(player.height-height) < 40:
					EnemyAudio.play(self,"hermit_rage")
					_begin("rage")
					_rage_cd = rage_cooldown
					_direction = offset.normalized() if offset.length() > 0 else Vector2.RIGHT
					_remaining = minf(RANGE,offset.length()+85)
					_face(_direction)
					_say("RAGE","red")
					return
			super._chase(delta)


func _charge(delta: float) -> void:
	if not is_instance_valid(player) or player.get("dead") == true or root_timer > 0 or _move_t > 1.2:
		_begin("recover")
		return
	# Delta already includes enemy time and stasis. Stop on contact instead of sliding.
	velocity = _direction*charge_speed
	var distance := minf(_remaining,charge_speed*delta)
	var step := _direction*distance
	if distance <= 0:
		return
	if not _can_step(step):
		_begin("recover")
		return
	var collision := move_and_collide(step)
	_update_height()
	_remaining -= distance
	var offset := player.global_position-global_position
	var touched := collision != null and collision.get_collider() == player
	if not collision and (offset*Vector2(1,2)).length() <= 75 and _can_see_player(true):
		touched = true
	if touched and player.is_in_group("player") and absf(player.height-height) < 40:
		player.hit(melee_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,100+player.height),
			_direction,{"kind":"melee","attacker":self,"knockback":230.0})
	if touched or collision or _remaining <= 0:
		_begin("recover")


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_rage_cd = 0


func _teleport(light: Node) -> Node:
	_begin("")
	return super._teleport(light)


func _go_down() -> void:
	_begin("")
	super._go_down()


func _come_back() -> void:
	_rage_cd = 4
	super._come_back()


func _draw() -> void:
	super._draw()
	if _move != "rage":
		return
	var start := Vector2.UP*height
	var end := start+_direction*_remaining
	var k := _move_t/WINDUP
	var across := _direction.orthogonal()
	draw_line(start,end,Color(1,.12,.09,.16),56)
	for s in [-1,1]:
		draw_line(start+across*28*s,end+across*28*s,Color(1,.24,.12,.5+k*.5),2,true)
	for i in 5:
		var at := start.lerp(end,(i+k)/5)
		draw_polyline(PackedVector2Array([at+across*14,at+_direction*14,at-across*14]),Color("ff7247"),4,true)
