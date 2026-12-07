extends "res://scripts/npc_wander.gd"
## The Light Addict: hunts you like a henchman, but instead of a pistol he fires a prismatic
## beam from his helmet. He braces first (aiming at you), locks his aim a moment before he
## fires - that's your chance to step out of the way - then the beam hits whatever's first in
## its path. Every so often he uses his ability: his helmet lights up and he gets 3 different
## random light buffs (the same ones the coloured lights give henchmen).
## Standing in coloured lights buffs him too, like the henchmen.

const PrismBeam = preload("res://scripts/effects/prism_beam.gd")

@export_group("Beam Attack")
@export var beam_range := 620.0          ## How far the beam reaches.
@export var beam_damage := 25.0          ## Damage when it hits you (red light buffs raise it).
@export var attack_distance := 520.0     ## He stops and attacks when you're closer than this.
@export var aim_lock_time := 0.7         ## Seconds into the attack when he stops following you with his aim.
@export var fire_time := 0.95            ## Seconds into the attack when the beam fires (the jolt in the animation).
@export var attack_cooldown := 1.8       ## Seconds between attacks.
@export var helmet_height := 180.0       ## How high his helmet is above his feet (where the beam starts).

@export_group("Light Ability")
@export var ability_cooldown := 14.0     ## Seconds between uses.
@export var ability_first_delay := 4.0   ## He won't use it until he's been hunting you this long.
@export var buffs_time := 1.0            ## Seconds into the ability when the buffs arrive (helmet at full light).
@export var buff_gap := 0.35             ## Seconds between the 3 buffs (so you can read each one).

const COLOURS := ["pink", "red", "orange", "blue", "purple", "green"]

var _move := ""              # "" / "attack" / "ability": a move in progress
var _move_t := 0.0
var _move_len := 0.0
var _aim := Vector2.RIGHT
var _fired := false
var _attack_cd := 0.0
var _ability_cd := 0.0
var _hunt_t := 0.0
var _pending_buffs: Array = []
var _next_buff_t := 0.0
var _quick_attack := false   # purple light (Rush): attack again straight away


func _ready() -> void:
	super._ready()
	_ability_cd = ability_first_delay


func _chase(delta: float) -> void:
	nameplate.status = "!"
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_ability_cd = maxf(_ability_cd - delta, 0.0)
	_hunt_t += delta
	if _move != "":
		_do_move(delta)
		return
	var sees := _can_see_player(true)
	if sees:
		_see_player_at()
		lost_timer = 0.0
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		_face(to_player)
		if _ability_cd <= 0.0:
			_start_move("ability")
		elif (_attack_cd <= 0.0 or _quick_attack) and dist <= attack_distance:
			_quick_attack = false
			_start_move("attack")
		elif dist > attack_distance * 0.8 or (last_seen_piece != null and on_piece != last_seen_piece):
			_move_to(last_seen, chase_speed, delta, last_seen_piece)
			anim_action = "run"
		else:
			velocity = Vector2.ZERO
			anim_action = "idle"
	else:
		lost_timer += delta
		var arrived := _move_to(last_seen, chase_speed, delta, last_seen_piece)
		anim_action = "run"
		if arrived or (lost_timer > 0.6 and stuck_timer > 0.4):
			_set_state(State.SEARCH)


# Wandering without a walk animation: he jogs (the scene sets wander_running).


func _start_move(kind: String) -> void:
	_move = kind
	_move_t = 0.0
	_fired = false
	velocity = Vector2.ZERO
	anim_action = kind
	var anim := kind + "_" + facing
	sprite.stop()
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
		_move_len = sprite.sprite_frames.get_frame_count(anim) / maxf(sprite.sprite_frames.get_animation_speed(anim), 1.0)
	else:
		_move_len = 2.0
	if kind == "attack":
		_aim = (player.global_position - global_position).normalized()
	else:
		_pending_buffs = []
		_ability_cd = ability_cooldown + _move_len   # (set now: a green buff can teleport him mid-move)


func _do_move(delta: float) -> void:
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "attack":
		# aim follows you while he braces, then locks
		if _move_t < aim_lock_time and player and player.get("dead") != true:
			_aim = (player.global_position - global_position).normalized()
			_face(_aim)
		if not _fired and _move_t >= fire_time:
			_fired = true
			_fire_beam()
	elif _move == "ability":
		if not _fired and _move_t >= buffs_time:
			_fired = true
			_pending_buffs = COLOURS.duplicate()
			_pending_buffs.shuffle()
			_pending_buffs.resize(3)
			_next_buff_t = _move_t
		while not _pending_buffs.is_empty() and _move_t >= _next_buff_t:
			light_hit(_pending_buffs.pop_front(), null)
			_next_buff_t += buff_gap
			if _move == "":
				return               # a green buff teleported him and ended the move
	if _move_t >= _move_len:
		if _move == "attack":
			_attack_cd = attack_cooldown
		else:
			_ability_cd = ability_cooldown     # counted from when it finished
		_move = ""


## The beam: straight out from his helmet along his aim, hits the first wall or person.
func _fire_beam() -> void:
	var start_floor := global_position + _aim * 20.0
	var end_floor := global_position + _aim * beam_range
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
	var end_height := 110.0
	var target: Object = null
	if not hit.is_empty():
		end_floor = hit.position
		target = hit.collider
		if target != null and not target.has_method("hit") and target.get_parent() != null:
			target = target.get_parent()
		if target != null and target.is_in_group("player"):
			end_height = 110.0 + float(target.get("height"))
	var start_height := helmet_height + height
	var damage := beam_damage * (1.0 + _damage_boost if buffs.has("gun") else 1.0) * Run.enemy_damage_mult()
	if target != null and target.has_method("hit"):
		target.hit(damage, end_floor - Vector2(0, end_height), _aim, {"kind": "beam", "attacker": self, "poison": 4.0})
	var beam := PrismBeam.new()
	beam.from = start_floor - Vector2(0, start_height)
	beam.to = end_floor - Vector2(0, end_height)
	beam.sparks = not hit.is_empty()
	get_parent().add_child(beam)
	# loud: other henchmen come to look
	for h in get_tree().get_nodes_in_group("npc"):
		if h != self and player:
			h.heard_gunshot(player.global_position)


# Purple light (Rush) for him: fire another beam straight away (no pistol burst).
func _use_ability(_m: float) -> void:
	_say("RUSH!", "purple")
	_quick_attack = true
	_attack_cd = 0.0
	if player and player.get("dead") != true:
		_see_player_at()
		_set_state(State.CHASE)


# A green light can teleport him mid-move: the move ends.
func _teleport(from_light: Node) -> Node:
	_move = ""
	return super._teleport(from_light)


func _come_back() -> void:
	_move = ""
	super._come_back()


func _go_down() -> void:
	_move = ""
	super._go_down()
