extends "res://scripts/npc_wander.gd"
## Henchman 4, the grenade launcher. Hunts you like the others, but fights with explosives:
##  - Launcher shot: he stops, aims the launcher at you for a moment, and fires a grenade that
##    arcs to where you were. A red ring shows where it landed; it goes off a moment later.
##  - His ability, the roll: every so often he does a combat roll toward you - and the moment
##    he's back on his feet he fires the launcher straight away, with no aiming pause.
## Coloured lights buff him like the other henchmen (purple = an instant roll and shot).

const Grenade = preload("res://scripts/effects/grenade.gd")

@export_group("Grenade Launcher")
@export var shoot_distance := 620.0      ## He stops and fires when you're closer than this...
@export var too_close := 150.0           ## ...but not this close (he'd blow himself up).
@export var aim_time := 0.65             ## Seconds he aims before firing.
@export var shot_cooldown := 2.6         ## Seconds between shots.
@export var launcher_damage := 35.0
@export var blast_radius := 130.0
@export var fuse := 0.7                  ## Seconds on the floor before it goes off.
@export var flight_time := 0.55          ## Seconds in the air.
@export var recoil := 18.0               ## How far the shot kicks him back (pixels).

@export_group("Roll Ability")
@export var roll_cooldown := 10.0        ## Seconds between rolls.
@export var roll_first_delay := 5.0      ## He won't roll until he's been hunting you this long.
@export var roll_distance := 260.0       ## How far one roll carries him.
@export var roll_min_distance := 240.0   ## He only rolls toward you if you're further than this.
@export var roll_move_from := 0.22       ## Part of the roll animation where he's actually moving (0-1)...
@export var roll_move_to := 0.8
@export var roll_angle := 25.0           ## Rolls a little to one side of you (degrees), harder to hit.

var _move := ""              # "" / "aim" / "roll"
var _move_t := 0.0
var _move_len := 0.0
var _aim_t := 0.0            # how long this aim lasts
var _fired := false
var _shot_cd := 0.0
var _roll_cd := 0.0
var _roll_dir := Vector2.RIGHT


func _ready() -> void:
	super._ready()
	_roll_cd = roll_first_delay


func _update_animation(delta: float) -> void:
	# Keep the roll on the same clock as its travel, even through slow time,
	# stasis and flinches. Damage still flashes and shakes the sprite.
	super(delta)
	if _move == "roll" and sprite.animation == "roll_" + facing and _move_len > 0.0:
		var count := sprite.sprite_frames.get_frame_count(sprite.animation)
		sprite.speed_scale = 0.0
		sprite.set_frame_and_progress(mini(floori(count * _move_t / _move_len), count - 1), 0.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	recoil_offset = recoil_offset.move_toward(Vector2.ZERO, recoil * 5.0 * delta)


func _chase(delta: float) -> void:
	nameplate.status = "!"
	_shot_cd = maxf(_shot_cd - delta, 0.0)
	_roll_cd = maxf(_roll_cd - delta, 0.0)
	if _move != "":
		_do_move(delta)
		return
	if _can_see_player(true):
		_see_player_at()
		lost_timer = 0.0
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		var same_level: bool = last_seen_piece == null or on_piece == last_seen_piece
		_face(to_player)
		if _roll_cd <= 0.0 and dist >= roll_min_distance and same_level:
			_start_roll(to_player)
		elif _shot_cd <= 0.0 and dist <= shoot_distance and dist >= too_close:
			_start_aim(aim_time)
		elif dist > shoot_distance * 0.85 or not same_level:
			_move_to(last_seen, chase_speed, delta, last_seen_piece)
			anim_action = "run"
		else:
			velocity = Vector2.ZERO
			anim_action = aim_anim
	else:
		lost_timer += delta
		var arrived := _move_to(last_seen, chase_speed, delta, last_seen_piece)
		anim_action = "run"
		if arrived or (lost_timer > 0.6 and stuck_timer > 0.4):
			_set_state(State.SEARCH)


func _start_aim(t: float) -> void:
	_move = "aim"
	_move_t = 0.0
	_aim_t = t
	_move_len = t + 0.4
	_fired = false
	velocity = Vector2.ZERO
	anim_action = aim_anim


func _start_roll(to_player: Vector2) -> void:
	EnemyAudio.play(self,"h4_roll")
	_move = "roll"
	_move_t = 0.0
	_fired = false
	_roll_dir = to_player.normalized().rotated(deg_to_rad(roll_angle * (1.0 if randf() < 0.5 else -1.0)))
	# _face ignores subpixel vectors, which can include a rounded unit diagonal.
	_face(_roll_dir * roll_distance)
	anim_action = "roll"
	var anim := "roll_" + facing
	sprite.stop()
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
		_move_len = sprite.sprite_frames.get_frame_count(anim) / maxf(sprite.sprite_frames.get_animation_speed(anim), 1.0)
	else:
		_move_len = 1.0
	_roll_cd = roll_cooldown + _move_len


func _do_move(delta: float) -> void:
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "aim":
		if _move_t < _aim_t and player and player.get("dead") != true:
			_face(player.global_position - global_position)
		elif not _fired:
			_fired = true
			_fire()
		if _move_t >= _move_len:
			_shot_cd = shot_cooldown
			_move = ""
	elif _move == "roll":
		var k := _move_t / maxf(_move_len, 0.01)
		if k >= roll_move_from and k <= roll_move_to:
			var speed := roll_distance / (_move_len * (roll_move_to - roll_move_from))
			velocity = _roll_dir * speed
			_keep_off_ledges(delta)
			move_and_slide()
			_update_height()
			velocity = Vector2.ZERO
		if _move_t >= _move_len:
			# back on his feet: fire straight away
			if player and player.get("dead") != true:
				_face(player.global_position - global_position)
				_start_aim(0.08)
			else:
				_move = ""


func _fire() -> void:
	if player == null or player.get("dead") == true:
		return
	var muzzle := _muzzle_offset()
	var target: Vector2 = player.global_position
	var to_target := target - global_position
	if to_target.length() > shoot_distance * 1.2:
		target = global_position + to_target.normalized() * shoot_distance * 1.2
	EnemyAudio.play(self,"h4",EnemyAudio.Lane.ATTACK)
	var g := Grenade.new()
	g.detonation_sound = "h4_blast"
	g.from = global_position + Vector2(muzzle.x, 0)
	g.from_height = -muzzle.y + height
	g.to = target
	g.to_height = float(player.get("height"))
	g.arc_height = 90.0
	g.flight_time = flight_time
	g.fuse = fuse
	g.radius = blast_radius
	g.thrower = self
	g.damage = launcher_damage * (1.0 + _damage_boost if buffs.has("gun") else 1.0)
	get_parent().add_child(g)
	var dir := to_target.normalized()
	var flash := MuzzleFlash.new()
	flash.size = 1.5
	flash.color = Color(1, 0.7, 0.3)
	flash.position = muzzle + Vector2(0, -height)
	flash.rotation = dir.angle()
	flash.z_index = -1 if facing == "n" else 1
	add_child(flash)
	recoil_offset = -dir * recoil
	for h in get_tree().get_nodes_in_group("npc"):
		if h != self:
			h.heard_gunshot(player.global_position)


# Purple light for him: roll and fire right now.
func _use_ability(_m: float) -> void:
	_say("ROLL!", "purple")
	if player and player.get("dead") != true:
		_see_player_at()
		_set_state(State.CHASE)
		if _move == "":
			_start_roll(player.global_position - global_position)
		else:
			_roll_cd = 0.0


func _teleport(from_light: Node) -> Node:
	_move = ""
	return super._teleport(from_light)


func _come_back() -> void:
	_move = ""
	super._come_back()


func _go_down() -> void:
	_move = ""
	super._go_down()
