extends "res://scripts/npc_wander.gd"
## Henchman 3, the sniper. Hunts you like the others, but fights from a distance:
##  - Sniper shot: he raises the rifle and a red laser sight follows you. A moment before he
##    fires, the laser stops following and blinks - step out of its line! Then one heavy shot.
##  - Grenade: when you're at middle distance he throws a grenade at where you're standing. It
##    lands, a red ring shows on the floor, and it goes off a moment later - get out of the ring.
## Coloured lights buff him like the other henchmen (purple = an instant extra sniper shot).

const SniperTracer = preload("res://scripts/effects/sniper_tracer.gd")
const Grenade = preload("res://scripts/effects/grenade.gd")

@export_group("Sniper Shot")
@export var snipe_range := 1100.0        ## How far the shot reaches.
@export var snipe_damage := 45.0         ## Damage when it hits you (red light buffs raise it).
@export var snipe_distance := 900.0      ## He stops and aims when you're closer than this.
@export var aim_time := 1.3              ## Seconds the laser follows you.
@export var lock_time := 0.4             ## Then it stops following and blinks for this long, then he fires.
@export var snipe_cooldown := 2.2        ## Seconds between shots.
@export var recoil := 14.0               ## How far the shot kicks him back (pixels).
@export var laser_color := Color(1.0, 0.15, 0.25)

@export_group("Grenade")
@export var grenade_cooldown := 9.0      ## Seconds between grenades.
@export var grenade_first_delay := 3.0   ## He won't throw one until he's been hunting you this long.
@export var grenade_min_distance := 170.0  ## Too close: he doesn't throw (he'd hit himself).
@export var grenade_max_distance := 560.0  ## How far he can throw.
@export var grenade_release := 0.72      ## How far through the throw animation his hand lets go (0-1).
@export var grenade_damage := 40.0
@export var grenade_radius := 120.0      ## Blast size.
@export var grenade_fuse := 0.9          ## Seconds on the floor before it goes off.
@export var grenade_flight := 0.7        ## Seconds in the air.

var _move := ""              # "" / "snipe" / "throw"
var _move_t := 0.0
var _move_len := 0.0
var _aim := Vector2.RIGHT
var _aim_point := Vector2.ZERO   # floor point the laser is on
var _aim_h := 110.0              # how high above that floor point (your chest)
var _fired := false
var _snipe_cd := 0.0
var _grenade_cd := 0.0
var _laser: Node2D


class Laser extends Node2D:
	var hench: Node = null
	func _ready() -> void:
		z_index = 29
		z_as_relative = false
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if hench == null or not is_instance_valid(hench) or hench.dead or hench._move != "snipe" or hench._fired:
			return
		var start: Vector2 = hench.muzzle_world()
		var end: Vector2 = hench._aim_point - Vector2(0, hench._aim_h)
		var locked: bool = hench._move_t >= hench.aim_time
		var col: Color = hench.laser_color
		var a := 0.55
		if locked:
			a = 1.0 if fmod(hench._move_t, 0.1) < 0.05 else 0.35
		draw_line(start, end, Color(col, 0.18 * a), 6.0)
		draw_line(start, end, Color(col, 0.8 * a), 1.5)
		draw_circle(end, 5.0 if locked else 3.5, Color(col, 0.9 * a))


func _ready() -> void:
	super._ready()
	_grenade_cd = grenade_first_delay
	_laser = Laser.new()
	_laser.hench = self
	_laser.top_level = true
	add_child(_laser)


## Where the rifle tip is drawn, in world space.
func muzzle_world() -> Vector2:
	return global_position + _muzzle_offset() + Vector2(0, -height)


func _muzzle_offset() -> Vector2:
	# Tracking may turn the guard before this tick's animation update.
	var pose := aim_anim + "_" + facing
	if sprite.animation == "hurt_aim_" + facing:
		pose = sprite.animation
	var frames := sprite.sprite_frames
	if frames.has_animation(pose):
		var tex := frames.get_frame_texture(pose, sprite.frame if sprite.animation == pose else 0)
		if tex and tex.has_meta("effect_origin"):
			return tex.get_meta("effect_origin") * sprite.scale
	var art: Vector2 = muzzle_px.get(facing, MUZZLE[facing]) if not muzzle_px.is_empty() else MUZZLE[facing]
	return (art - ART_FEET) * sprite.scale


func _update_animation(delta: float) -> void:
	super(delta)
	# A flinch can interrupt playback. Resume the matching pose on the
	# move's clock, including when a status effect slows or pauses it.
	if _move == "throw" and sprite.animation == "throw_" + facing and _move_len > 0.0:
		var count := sprite.sprite_frames.get_frame_count(sprite.animation)
		var frame := mini(floori(count * _move_t / _move_len), count - 1)
		if _fired:
			frame = maxi(frame, mini(ceili(count * grenade_release), count - 1))
		sprite.speed_scale = 0.0
		sprite.set_frame_and_progress(frame, 0.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	recoil_offset = recoil_offset.move_toward(Vector2.ZERO, recoil * 6.0 * delta)


func _chase(delta: float) -> void:
	nameplate.status = "!"
	_snipe_cd = maxf(_snipe_cd - delta, 0.0)
	_grenade_cd = maxf(_grenade_cd - delta, 0.0)
	if _move != "":
		_do_move(delta)
		return
	if _can_see_player(true):
		_see_player_at()
		lost_timer = 0.0
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		_face(to_player)
		if _grenade_cd <= 0.0 and dist >= grenade_min_distance and dist <= grenade_max_distance:
			_start_move("throw")
		elif _snipe_cd <= 0.0 and dist <= snipe_distance:
			_start_move("snipe")
		elif dist > snipe_distance * 0.9 or (last_seen_piece != null and on_piece != last_seen_piece):
			_move_to(last_seen, chase_speed, delta, last_seen_piece)
			anim_action = "run"
		else:
			velocity = Vector2.ZERO
			anim_action = aim_anim     # rifle up, waiting for the next shot
	else:
		lost_timer += delta
		var arrived := _move_to(last_seen, chase_speed, delta, last_seen_piece)
		anim_action = "run"
		if arrived or (lost_timer > 0.6 and stuck_timer > 0.4):
			_set_state(State.SEARCH)


func _start_move(kind: String) -> void:
	_move = kind
	_move_t = 0.0
	_fired = false
	velocity = Vector2.ZERO
	if kind == "snipe":
		anim_action = aim_anim
		_move_len = aim_time + lock_time + 0.45
		_track_player()
	else:
		anim_action = "throw"
		var anim := "throw_" + facing
		sprite.stop()
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)
			_move_len = sprite.sprite_frames.get_frame_count(anim) / maxf(sprite.sprite_frames.get_animation_speed(anim), 1.0)
		else:
			_move_len = 1.5
		_grenade_cd = grenade_cooldown + _move_len


func _track_player() -> void:
	if player == null or player.get("dead") == true:
		return
	var from_floor := global_position + Vector2(_muzzle_offset().x, 0)
	_aim_point = player.global_position
	_aim_h = 110.0 + float(player.get("height"))
	_aim = (_aim_point - from_floor).normalized()
	_face(player.global_position - global_position)


func _do_move(delta: float) -> void:
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "snipe":
		if _move_t < aim_time:
			_track_player()          # the laser follows you...
		elif not _fired and _move_t >= aim_time + lock_time:
			_fired = true            # ...then locks, blinks, and he fires
			_fire_snipe()
	elif _move == "throw":
		if not _fired and _move_t >= _move_len * grenade_release:
			_fired = true
			_throw_grenade()
	if _move_t >= _move_len:
		if _move == "snipe":
			_snipe_cd = snipe_cooldown
		_move = ""


func _fire_snipe() -> void:
	var muzzle := _muzzle_offset()
	var start_floor := global_position + Vector2(muzzle.x, 0)
	var end_floor := start_floor + _aim * snipe_range
	var skip: Array[RID] = [get_rid()]
	for h in get_tree().get_nodes_in_group("npc"):
		if confuse_timer > 0.0 and h != self:
			continue               # confused / hijacked: his shots can hit other enemies
		skip.append(h.get_rid())
		skip.append(h.get_node("Hitbox").get_rid())
		skip.append(h.get_node("FeetHitbox").get_rid())
	var q := PhysicsRayQueryParameters2D.create(start_floor, end_floor, 1 | 8, skip)
	q.collide_with_areas = true
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	var end_height := _aim_h
	var target: Object = null
	if not hit.is_empty():
		end_floor = hit.position
		target = hit.collider
		if target != null and not target.has_method("hit") and target.get_parent() != null:
			target = target.get_parent()
		if target != null and target.is_in_group("player"):
			end_height = 110.0 + float(target.get("height"))
	var damage := snipe_damage * (1.0 + _damage_boost if buffs.has("gun") else 1.0) * Run.enemy_damage_mult()
	if target != null and target.has_method("hit"):
		target.hit(damage, end_floor - Vector2(0, end_height), _aim, {"kind": "bullet", "attacker": self, "bleed": 5.0, "knockback": 260.0})
	var tracer := SniperTracer.new()
	tracer.from = muzzle_world()
	tracer.to = end_floor - Vector2(0, end_height)
	tracer.color = laser_color
	tracer.sparks = not hit.is_empty()
	get_parent().add_child(tracer)
	var flash := MuzzleFlash.new()
	flash.size = 1.4
	flash.color = Color(1, 0.8, 0.5)
	flash.position = muzzle + Vector2(0, -height)
	flash.rotation = _aim.angle()
	flash.z_index = -1 if facing == "n" else 1
	add_child(flash)
	recoil_offset = -_aim * recoil
	for h in get_tree().get_nodes_in_group("npc"):
		if h != self and player:
			h.heard_gunshot(player.global_position)


func _throw_grenade() -> void:
	if player == null or player.get("dead") == true:
		return
	var target: Vector2 = player.global_position
	var to_target := target - global_position
	if to_target.length() > grenade_max_distance * 1.15:
		target = global_position + to_target.normalized() * grenade_max_distance * 1.15
	var g := Grenade.new()
	g.from = global_position + to_target.normalized() * 20.0
	g.from_height = 190.0 + height
	var clip := "throw_" + facing
	var frames := sprite.sprite_frames
	if frames.has_animation(clip):
		var count := frames.get_frame_count(clip)
		var held := clampi(floori(count * grenade_release), 0, count-1)
		var tex := frames.get_frame_texture(clip, held)
		if tex and tex.has_meta("effect_origin"):
			var hand: Vector2 = tex.get_meta("effect_origin") * sprite.scale
			g.from = global_position + Vector2(hand.x, 0)
			g.from_height = height - hand.y
	g.to = target
	g.to_height = float(player.get("height"))
	g.thrower = self
	g.damage = grenade_damage * (1.0 + _damage_boost if buffs.has("gun") else 1.0)
	g.radius = grenade_radius
	g.fuse = grenade_fuse
	g.flight_time = grenade_flight
	get_parent().add_child(g)


# Purple light (Rush) for him: an instant extra sniper shot.
func _use_ability(_m: float) -> void:
	_say("RUSH!", "purple")
	_snipe_cd = 0.0
	if player and player.get("dead") != true:
		_see_player_at()
		_set_state(State.CHASE)


func _teleport(from_light: Node) -> Node:
	_move = ""
	return super._teleport(from_light)


func _come_back() -> void:
	_move = ""
	super._come_back()


func _go_down() -> void:
	_move = ""
	super._go_down()
