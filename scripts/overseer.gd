extends "res://scripts/npc_wander.gd"
## The Overseer. Tougher than a henchman, not quite an elite. Hunts you like the henchmen, with a
## heavy revolver: he walks toward you aiming it and fires slow, hard-hitting single shots.
##  - Teleport: the moment he first sees you, he glows pink, breaks apart into sparkles and comes
##    back together beside or behind you, then fires straight away. He does it once more when
##    he drops to half health. While he's gone he can't be hurt.
## Coloured lights buff him like the henchmen (purple = an extra teleport right now).

@export_group("Teleport")
@export var teleport_on_sight := true       ## Teleport the moment he first spots you.
@export var teleport_at_health := 0.5       ## ...and again when his health drops to this much (0.5 = half). 0 = never.
@export var teleport_min_distance := 230.0  ## How far from you he comes back...
@export var teleport_max_distance := 330.0  ## ...between these.
@export var teleport_side_min := 100.0      ## Where around you he comes back, in degrees from where he
@export var teleport_side_max := 200.0      ## was: 90 = beside you, 180 = right behind you.
@export var gone_time := 0.35               ## Seconds he stays invisible between vanishing and coming back.
@export var appear_speed := 1.4             ## How fast the coming-back animation plays (1 = same as vanishing).
@export var shot_after_teleport := 0.15     ## Seconds after he's back before he fires.
@export var recoil := 10.0                  ## How far each revolver shot kicks him back (pixels).

var _move := ""              # "" / "vanish" / "gone" / "appear"
var _move_t := 0.0
var _move_len := 0.0
var _seen_once := false      # used the on-sight teleport
var _half_used := false      # used the half-health teleport
var _half_pending := false
var _hidden := false


func _ready() -> void:
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/overseer_phase.gdshader")
	sprite.pose(self, 0.0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self, delta)


func _muzzle_offset() -> Vector2:
	return sprite.shot_origin()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	recoil_offset = recoil_offset.move_toward(Vector2.ZERO, recoil * 6.0 * delta)


func _chase(delta: float) -> void:
	if _move != "":
		nameplate.status = "!"
		_do_move(delta)
		return
	if teleport_on_sight and not _seen_once and _can_see_player(true):
		_seen_once = true
		_see_player_at()
		_start_teleport()
		return
	if _half_pending:
		_half_pending = false
		if player and player.get("dead") != true:
			_start_teleport()
			return
	super._chase(delta)


func _start_teleport() -> void:
	EnemyAudio.play(self,"overseer_warp")
	_move = "vanish"
	_move_t = 0.0
	velocity = Vector2.ZERO
	_burst_n = 0
	if player:
		_face(player.global_position - global_position)
	anim_action = "teleport"
	_move_len = 1.0 # Original 28 frames at 28 fps.
	_say("TELEPORT", "pink")


func _do_move(delta: float) -> void:
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "vanish":
		if _move_t >= _move_len * 0.6:
			_set_hittable(false)       # mostly sparkles by now: bullets go through
		if _move_t >= _move_len:
			_move = "gone"
			_move_t = 0.0
			_set_hidden(true)
			_pink_flash(global_position - Vector2.DOWN * height)
	elif _move == "gone":
		if _move_t >= gone_time:
			_reappear()
	elif _move == "appear":
		if _move_t >= _move_len:
			_move = ""
			anim_action = aim_anim
			fire_timer = shot_after_teleport   # back: fires almost at once


func _reappear() -> void:
	var spot := global_position
	if player and player.get("dead") != true:
		spot = _flank_spot()
	EnemyAudio.at(self,spot,"overseer_return")
	global_position = spot
	on_piece = null
	_update_height()
	if player:
		_see_player_at()
		_face(player.global_position - global_position)
	_set_hidden(false)
	_set_hittable(true)
	_pink_flash(spot - Vector2.DOWN * height)
	_move = "appear"
	_move_t = 0.0
	anim_action = "teleport"
	_move_len = 1.0 / appear_speed


## A walkable spot beside or behind the player, that he can see them from.
func _flank_spot() -> Vector2:
	var p: Vector2 = player.global_position
	var from_player := global_position - p
	if from_player.length() < 1.0:
		from_player = Vector2.RIGHT
	from_player = from_player.normalized()
	var nav_map := get_world_2d().navigation_map
	var space := get_world_2d().direct_space_state
	for attempt in 24:
		var lo := teleport_side_min if attempt < 16 else 0.0      # later tries: anywhere around you
		var hi := teleport_side_max if attempt < 16 else 180.0
		var ang := deg_to_rad(randf_range(lo, hi)) * (1.0 if randf() < 0.5 else -1.0)
		var want := p + from_player.rotated(ang) * randf_range(teleport_min_distance, teleport_max_distance)
		var spot := NavigationServer2D.map_get_closest_point(nav_map, want)
		if spot.distance_to(want) > 40.0 or spot.distance_to(p) < teleport_min_distance * 0.7:
			continue
		var q := PhysicsRayQueryParameters2D.create(spot, p, 1, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == player or (hit.collider as Node).is_in_group("npc"):
			return spot
	return global_position


func _set_hidden(h: bool) -> void:
	_hidden = h
	sprite.visible = not h
	nameplate.visible = not h
	queue_redraw()


func _set_hittable(on: bool) -> void:
	$Hitbox/Shape.set_deferred("disabled", not on)
	$FeetHitbox/Shape.set_deferred("disabled", not on)
	$FeetCollision.set_deferred("disabled", not on)


func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if _move == "gone":
		return
	super.hit(damage, point, direction, info)
	if dead or _half_used or teleport_at_health <= 0.0:
		return
	if health <= max_health * teleport_at_health:
		_half_used = true
		if _move == "":
			_half_pending = true
		if state != State.CHASE:
			_set_state(State.CHASE)


func _shoot() -> void:
	sprite.prepare_shot(self)
	super._shoot()
	if player:
		recoil_offset = -(player.global_position - global_position).normalized() * recoil


func _draw() -> void:
	if not _hidden:
		super._draw()


# Purple light for him: teleport beside you right now.
func _use_ability(_m: float) -> void:
	if player == null or player.get("dead") == true:
		_say("TELEPORT", "purple")
		return
	_see_player_at()
	_set_state(State.CHASE)
	if _move == "":
		_start_teleport()


func _end_move() -> void:
	if _move != "":
		_set_hidden(false)
		_set_hittable(true)
	_move = ""
	_half_pending = false


func _teleport(from_light: Node) -> Node:
	_end_move()
	return super._teleport(from_light)


func _come_back() -> void:
	_end_move()
	_seen_once = false
	_half_used = false
	super._come_back()


func _go_down() -> void:
	_move = ""
	_half_pending = false
	_set_hidden(false)
	super._go_down()


func _set_state(s: State) -> void:
	if s == State.WANDER:
		_seen_once = false        # gave up on you: next time he sees you is a new fight
	super._set_state(s)


func _pink_flash(at: Vector2) -> void:
	var f := PinkFlash.new()
	get_parent().add_child(f)
	f.global_position = at


## A pink ring and a column of light where he vanishes / comes back.
class PinkFlash extends Node2D:
	var _t := 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.5:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := _t / 0.5
		var col := Color(1.0, 0.35, 0.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 30.0 + 90.0 * k, 0.0, TAU, 40, Color(col, 1.0 - k), 6.0 * (1.0 - k) + 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(-18 * (1.0 - k), -220, 36 * (1.0 - k), 220), Color(col, 0.45 * (1.0 - k)))
