extends Node
## The player's four Neural Augments on 1–4.
## Each has its own cooldown; purple chips and synergies change cooldowns, damage, area, duration.
## The augments themselves are listed in scripts/run/augment_db.gd; what each does is below
## (look for its id in _activate).

const AugDB = preload("res://scripts/run/augment_db.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const DamageField = preload("res://scripts/effects/damage_field.gd")
const Walkable = preload("res://scripts/walkable.gd")
const Bullet = preload("res://scripts/effects/bullet.gd")
const StatusFX = preload("res://scripts/effects/status_fx.gd")
const CastFX = preload("res://scripts/effects/cast_fx.gd")

const ACTIONS := ["ability_1", "ability_2", "ability_3", "ability_4", "equipment"]
const PINK := Color(1.0, 0.3, 0.8)
const LIGHT_TINT := {"pink": Color(1.0, 0.3, 0.8), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.2),
	"blue": Color(0.3, 0.7, 1.0), "purple": Color(0.8, 0.4, 1.0), "green": Color(0.4, 1.0, 0.45)}
const EqDB = preload("res://scripts/run/equipment_db.gd")
const EQ := 4                            # the equipment slot

var player: Node
var _drone_target := Vector2.INF
var slots: Array = ["", "", "", "", ""]  # four augment IDs, then the equipment ID
var charges := [1, 1, 1, 1, 1]
var cd_left := [0.0, 0.0, 0.0, 0.0, 0.0] # seconds until the next charge comes back
var last_id := ""                        # Neural Echo repeats this augment
var _used_at := [-99.0, -99.0, -99.0, -99.0]
var _clock := 0.0                        # game seconds for Neural Fusion and Stem Cells
var _stem_cells_ready_at := 0.0          # shared across all four augment slots
var _activations := 0                    # purple Major: every 4th one repeats
var _od_used := [false, false, false, false]   # purple Ascension: which you've used toward Neural Overdrive
var overdrive_ready := false
var overdrive_time := 0.0
var _fracture_time := 0.0
var _beacon: Node2D = null               # Extraction Beacon that's been dropped
var _equipment_scale := 1.0
var _augment_scale := 1.0
var _capacitors := [0, 0, 0, 0]
var _pending_uses := 0
var hacked_time := 0.0
var blackout_time := 0.0


func disrupt_augments(seconds: float) -> void:
	blackout_time = maxf(blackout_time, seconds)
	_pending_uses &= 1 << EQ


func hack(seconds: float) -> void:
	hacked_time = maxf(hacked_time, seconds)
	_pending_uses = 0


func _ready() -> void:
	Run.chips_changed.connect(_sync_chip_bonuses)
	_sync_chip_bonuses()
	refresh()


func _sync_chip_bonuses() -> void:
	# Keep the fraction of a cooldown already earned across a purchase or sale.
	var equip := Run.mult("equip_cd") / (1.75 if Run.has("power_trip") else 1.0)
	cd_left[EQ] *= equip / _equipment_scale
	_equipment_scale = equip
	var augments := Run.mult("ability_cd")
	if Run.chip_set(6,2): augments *= .95
	for i in EQ:
		cd_left[i] *= augments / _augment_scale
		var count := Run.capacitor_slots.count(i)
		charges[i] = mini(1 + count, charges[i] + maxi(0, count - _capacitors[i]))
		_capacitors[i] = count
		if charges[i] == 1 + count:
			cd_left[i] = 0.0
	_augment_scale = augments


## Takes the loadout (Run.augments + Run.equipment, from the loadout screen) and fills every charge.
func refresh() -> void:
	slots = Run.augments.duplicate()
	while slots.size() < 4:
		slots.append("")
	slots.resize(4)
	slots.append(Run.equipment)
	for i in 5:
		charges[i] = max_charges(i)
		cd_left[i] = 0.0


## A new augment was added during the run (Run.augments grew): put it on its key, ready to use,
## without touching the others' cooldowns.
func sync_augments() -> void:
	for i in mini(Run.augments.size(), 4):
		if slots[i] != Run.augments[i]:
			slots[i] = Run.augments[i]
			charges[i] = max_charges(i)
			cd_left[i] = 0.0


## The augment keys that have something on them (fewer than 4 early in a run).
func filled() -> Array:
	var out := []
	for i in Run.augment_limit():
		if slots[i] != "":
			out.append(i)
	return out


func aug(i: int) -> Dictionary:
	return EqDB.get_eq(slots[i]) if i == EQ else AugDB.get_aug(slots[i])


func slot_name(i: int) -> String:
	return aug(i).get("name", "-")


func slot_color(i: int) -> Color:
	return ChipDB.COLORS.get(aug(i).get("color", "purple"), Color(0.8, 0.4, 1.0))


func max_charges(i: int) -> int:
	if i == EQ and Run.equipment_level >= 3:
		return 2
	return 1 + _capacitors[i] if i < EQ else 1


func length(i: int) -> float:
	var a := aug(i)
	if i == EQ:
		return a.get("cd", 20.0) * _equipment_scale * (.8 if Run.equipment_level >= 2 else 1.0)
	return a.get("cd", 10.0) * _augment_scale * (.8 if Run.upgraded_augments.has(slots[i]) else 1.0)


func dmg_mult() -> float:
	var m: float = Run.mult("ability_dmg") * player.flow.POWER[player.flow.rank]
	if overdrive_time > 0.0:
		m *= 1.3
	return m


# Shared by the live loadout and the effects. These are per-hit values
# before target defenses, conditional finishers or automatic repeats.
const DAMAGE := {
	"spectral_pulse":40.0, "life_drain":20.0, "contagion":10.0, "repulsion":15.0,
	"singularity":80.0, "kinetic_slam":50.0, "afterimage_aug":60.0,
	"ricochet_array":18.0, "execution":60.0, "sentry_turret":10.0, "seeker_drone":80.0,
	"rail_cannon":150.0, "nanite_canister":12.0,
}


func damage_for(id: String) -> float:
	if id == "rupture":
		var w: String = player.weapon() if player.weapon() != "" else player.weapon_slots[1]
		return player.weapon_stats[w].damage * 2.5 * Run.mult("dmg") * player.flow.POWER[player.flow.rank]
	var value: float = DAMAGE.get(id,0.0) * dmg_mult()
	if id == "spectral_pulse" and player.last_light_color == "red":
		value *= 1.5
	if Run.equipment_level >= 3 and id in ["sentry_turret","seeker_drone","rail_cannon"]:
		value *= 1.35
	return value


func area_mult() -> float:
	var delivery: bool = player and player.get("sets") and player.sets.casting
	return Run.mult("ability_area") * (1.25 if overdrive_time > 0.0 else 1.0) * (1.25 if delivery else 1.)


func dur() -> float:
	return Run.mult("ability_dur")


func rng() -> float:
	return Run.mult("ability_range") * (1.2 if Run.chip_set(19,2) and player and player.sets.still>=1. else 1.)


func _unhandled_input(event: InputEvent) -> void:
	if hacked_time > 0:
		return
	# Number shortcuts consumed by a picker should never activate a slot.
	for i in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[i]):
			_pending_uses |= 1 << i
			return


func _physics_process(delta: float) -> void:
	var pending_uses := _pending_uses if hacked_time <= 0 else 0
	if blackout_time > 0:
		pending_uses &= 1 << EQ
		blackout_time = maxf(0., blackout_time - delta)
	hacked_time = maxf(0.0, hacked_time - delta)
	_pending_uses = 0
	_clock += delta
	if player == null or player.dead:
		return
	if _fracture_time > 0.0:
		_fracture_time -= delta
		if _fracture_time <= 0.0:
			Run.enemy_time = 1.0
	# how fast cooldowns run right now
	var rate := 1.0
	if Run.has("temporal_shift") and player.velocity.length() < 5.0:
		rate *= 1.0 + Run.power("temporal_shift")
	if Run.has("photonic_charge"):
		rate *= 1.0 + player.exposure / 100.0 * Run.power("photonic_charge")
	if player.debuffs.has("slow_dash"):
		rate /= player.debuff_strength["slow_dash"]
	var aug_rate := rate * (1.1 if "charged" in Run.mutation_perks else 1.)
	if player.get("sets") and player.sets.enabled:
		if player.sets.active("snack3"): aug_rate *= 1.4
		if player.sets.stand>0.: aug_rate *= 3.
	if overdrive_time > 0.0:
		overdrive_time -= delta
		aug_rate *= 3.0                  # Neural Overdrive
	# Extraction Beacon: its cooldown waits until you've used (or lost) the beacon
	if _beacon != null and not is_instance_valid(_beacon):
		_beacon = null
	for i in 5:
		var pressed := (pending_uses & (1 << i)) != 0
		if i < EQ and i >= Run.augment_limit():
			continue
		if charges[i] > max_charges(i):
			charges[i] = max_charges(i)
		if i == EQ and _beacon != null:
			cd_left[i] = length(i)
			if pressed:
				_beacon_return()
			continue
		if charges[i] < max_charges(i):
			cd_left[i] -= delta * (aug_rate if i < EQ else rate)
			if cd_left[i] <= 0.0:
				charges[i] += 1
				cd_left[i] = length(i) if charges[i] < max_charges(i) else 0.0
		else:
			cd_left[i] = 0.0
		if pressed and charges[i] > 0 and not player._vaulting and slots[i] != "":
			if i == EQ:
				use_equipment()
			else:
				use(i)


func use(i: int) -> void:
	if hacked_time > 0 or blackout_time > 0 or i >= Run.augment_limit():
		return
	var a := aug(i)
	var id: String = a.id
	# things that need a target: nothing there = not used up
	var target = null
	if a.target == "enemy":
		target = target_enemy()
		if target == null:
			player._say("NO TARGET", "purple")
			return
	elif a.target == "light":
		target = target_light()
		if target == null:
			player._say("NO LIGHT THERE", "pink")
			return
	if id == "execution" and _nearest_enemy(170.0 * rng()) == null:
		player._say("TOO FAR", "red")
		return
	if id == "neural_echo" and last_id == "":
		player._say("NOTHING TO ECHO", "purple")
		return
	if id == "blink":
		target = _blink_destination(1.0)
		if target.is_empty():
			player._say("NO LANDING", "orange")
			return
	player.motion.cast(id,ChipDB.COLORS[a.color])
	if id!="kinetic_slam" and player.get("impacts"): player.impacts.spell(id,target)
	if player.get("sets"):
		player.sets.casting = player.sets.extra_area
		player.sets.extra_area = false
	Run.augments_used += 1
	if Run.mastery.session.active: Run.mastery.add(Run.character,"casts")
	charges[i] -= 1
	if cd_left[i] <= 0.0:
		cd_left[i] = length(i)
	if id == "reboot_aug":
		for j in Run.augment_limit():
			if j != i:
				charges[j] = max_charges(j)
				cd_left[j] = 0.0
		player.sfx.cast(id)
		player._say("REBOOT", "purple")
		CastFX.play(_world(), id, player.global_position)
	else:
		_activate(id, 1.0, target)
		# purple Major: every 4th use repeats at 60%
		_activations += 1
		if Run.syn("purple", 3) and _activations % 4 == 0:
			_repeat(id, 0.6)
		# purple Ascension, Neural Overdrive: everything echoes at 50%
		if overdrive_time > 0.0:
			_repeat(id, 0.5)
	if "copy_paste" in Run.gold:
		_repeat(id,1.,.5)
	# Only a committed augment use counts. Automatic repeats bypass use().
	if player.get("sets"):
		player.sets.casting = false
		if player.sets.enabled: player.sets.augment(id)
	if Run.has("stem_cells") and _clock + 0.000001 >= _stem_cells_ready_at:
		_stem_cells_ready_at = _clock + 5.0
		player.heal(player.max_health * Run.power("stem_cells") * _healing_bonus())
	if id != "neural_echo" and id != "reboot_aug" and id != "deja_vu":
		last_id = id
	if Run.syn("purple", 2):
		for j in Run.augment_limit():
			if j != i:
				_reduce(j, 1.5)
	# purple Ascension: using all four (all you have, early in a run) charges Neural Overdrive
	if Run.syn("purple", 4) and overdrive_time <= 0.0 and not overdrive_ready:
		_od_used[i] = true
		var all_od := true
		for k in filled():
			if not _od_used[k]:
				all_od = false
		if all_od:
			overdrive_ready = true
			player._say("NEURAL OVERDRIVE READY - G", "purple")
	# Extra copies extend the window. Only one charge is refunded per full cycle.
	var now := _clock
	_used_at[i] = now
	if Run.has("neural_fusion") and filled().size() >= 2:
		var all_used := true
		for k in filled():
			if now - _used_at[k] > Run.power("neural_fusion"):
				all_used = false
		if all_used:
			_used_at = [-99.0, -99.0, -99.0, -99.0]
			reset_random()
			player._say("NEURAL FUSION", "purple")


# Repeat an augment for purple Major or Neural Overdrive.
func _repeat(id: String, eff: float, delay := .35) -> void:
	get_tree().create_timer(delay,false).timeout.connect(func():
		if player and not player.dead and blackout_time <= 0:
			var a := AugDB.get_aug(id)
			var t = null
			if a.target == "enemy":
				t = target_enemy()
				if t == null:
					return
			elif a.target == "light":
				t = target_light()
				if t == null:
					return
			if id == "reboot_aug":
				for j in Run.augment_limit():
					if slots[j] != id:
						charges[j] = max_charges(j)
						cd_left[j] = 0.
			else:
				_activate(id, eff, t))


## G: start Neural Overdrive if it's charged (purple Ascension).
func try_overdrive() -> void:
	if not overdrive_ready or blackout_time > 0:
		return
	overdrive_ready = false
	_od_used = [false, false, false, false]
	overdrive_time = 8.0
	for i in Run.augment_limit():
		charges[i] = max_charges(i)
		cd_left[i] = 0.0
	player.motion.cast("overdrive",LIGHT_TINT.purple)
	player.sfx.cast("overdrive")
	player._say("NEURAL OVERDRIVE", "purple")


# ---------------------------------------------------------------- targeting

func _info() -> Dictionary:
	return {"player": true, "ability": true, "kind": "ability"}


## Where the mouse points, on the floor.
func mouse_floor() -> Vector2:
	if _drone_target.is_finite(): return _drone_target
	return player.aim_point() + Vector2(0, 80.0 + player.height)


## The enemy under the mouse (or the nearest one in that direction).
func target_enemy() -> Node:
	var m: Vector2 = player.aim_point()
	var best: Node = null
	var best_d := 230.0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true or n.get("steam_hidden")==true:
			continue
		var d: float = (n.global_position - Vector2(0, 100.0 + n.height)).distance_to(m)
		if d < best_d:
			best_d = d
			best = n
	if best:
		return best
	# nothing under the mouse: the nearest enemy roughly that way
	var dir: Vector2 = (mouse_floor() - player.global_position).normalized()
	var best_far := 750.0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true or n.get("steam_hidden")==true:
			continue
		var to: Vector2 = n.global_position - player.global_position
		if to.length() < best_far and dir.dot(to.normalized()) > 0.85:
			best_far = to.length()
			best = n
	return best


func target_light() -> Node:
	var m := mouse_floor()
	var best: Node = null
	var best_d := 320.0
	for l in get_tree().get_nodes_in_group("light_fixture"):
		if not l.has_method("force_colour") or l.is_broken():
			continue
		var projected: Vector2 = l.projected_center()
		var d: float = projected.distance_to(m - Vector2.DOWN * player.height)
		if d < best_d and l.global_position.distance_to(player.global_position) < 1000.0:
			best_d = d
			best = l
	return best


func _nearest_enemy(within: float) -> Node:
	var best: Node = null
	var best_d := within
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true or n.get("steam_hidden")==true:
			continue
		var d: float = n.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _world() -> Node:
	return player.get_parent()


# ---------------------------------------------------------------- the augments

func _healing_bonus() -> float:
	return 1.15 if Run.chip_set(28,2) else 1.


# Autonomous casts must not dash the rider, spend charges or count as inputs.
func drone_cast(id: String,target) -> void:
	_drone_target = target.global_position
	if id in ["kinetic_slam","afterimage_aug"]:
		var info := _info()
		info.source = id
		Explosion.blast(_world(),_drone_target,200.*area_mult(),damage_for(id)*.5,LIGHT_TINT.orange,info)
	elif id=="execution":
		player.sets.deal(target,damage_for(id)*.5,20)
		CastFX.play(_world(),id,_drone_target-Vector2.DOWN*(104.+target.height))
	else:
		_activate(id,.5,target)
	_drone_target = Vector2.INF


func _activate(id: String, eff: float, target) -> void:
	if id in ["spectral_pulse","life_drain","contagion","repulsion","singularity","neural_hijack",
			"kinetic_slam","rupture","bullet_storm","deathmark","ricochet_array","execution"] and player.has_method("terrain_attack"):
		player.terrain_attack()
	player.sfx.cast(id,eff < 1.0)
	var p = player
	var info := _info()
	info["source"] = id
	match id:
		# ---- pink
		"blackout":
			var r := 900.0 * area_mult()
			get_tree().call_group("secret_controller","blackout_pulse",p.global_position,r,8.0*dur()*eff)
			CastFX.play(_world(), id, p.global_position, r)
			for l in get_tree().get_nodes_in_group("light_fixture"):
				if l.has_method("switch_off") and l.global_position.distance_to(p.global_position) < r:
					l.switch_off(8.0 * dur() * eff)
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true and n.global_position.distance_to(p.global_position) < r:
					n.clear_light_buffs()
			Explosion.blast(_world(), p.global_position, r * 0.5, 0.0, Color(0.6, 0.2, 0.9), {})
			p._say("BLACKOUT", "pink")
		"refraction":
			p.refraction_time = 6.0 * dur() * eff
			p._say("REFRACTION", "pink")
		"spectral_pulse":
			var r := 210.0 * area_mult()
			var col: String = p.last_light_color if p.last_light_color != "" else "pink"
			CastFX.play(_world(), id, p.global_position, r, LIGHT_TINT.get(col, PINK))
			var dmg := damage_for(id) * eff
			info["stagger"] = 1.0 if col == "orange" else 0.3
			info["knockback"] = 260.0
			Explosion.blast(_world(), p.global_position, r, dmg, LIGHT_TINT.get(col, PINK), info)
			match col:
				"blue": p.add_overshield(30.0 * eff, 6.0)
				"purple": reduce_all(2.0)
				"green": p.heal(15.0 * eff * _healing_bonus())
				"pink":
					for n in get_tree().get_nodes_in_group("npc"):
						if n.get("dead") != true and n.global_position.distance_to(p.global_position) < r:
							n.weak_timer = 5.0
		"chromatic_override":
			var wheel = load("res://scripts/effects/colour_wheel.gd").new()
			wheel.light = target
			wheel.seconds = 10.0 * dur() * eff
			_world().add_child(wheel)
		"false_reality":
			var f = load("res://scripts/effects/illusion_field.gd").new()
			f.radius = 380.0 * area_mult()
			f.life = 6.0 * dur() * eff
			_world().add_child(f)
			f.global_position = p.global_position
			p._say("FALSE REALITY", "pink")
		# ---- green
		"cellular_repair":
			p.add_hot(p.max_health * 0.3 * eff * _healing_bonus(), 6.0)
			p.statuses.clear()
			p._say("CELLULAR REPAIR", "green")
		"life_drain":
			var t = load("res://scripts/effects/tether.gd").new()
			t.player = p
			t.target = target
			t.life = 5.0 * dur()
			t.dps = damage_for(id) * eff
			_world().add_child(t)
		"adrenal_surge":
			p.surge_time = 6.0 * dur()
			p.surge_amt = (0.4 if p.health < p.max_health * 0.3 else 0.2) * eff
			p._say("ADRENAL SURGE", "green")
		"contagion":
			target.infect(damage_for(id) * eff, 6.0 * dur())
		"mutation":
			p.mutation_time = 8.0 * dur()
			p.overheal = maxf(p.overheal, p.max_health * 0.4 * eff)
			p._say("MUTATION", "green")
		# ---- blue
		"hardlight_dome":
			var d = load("res://scripts/effects/hardlight_dome.gd").new()
			d.radius = 170.0 * area_mult()
			d.life = 6.0 * dur() * eff
			_world().add_child(d)
			d.global_position = p.global_position
		"repulsion":
			var r := 260.0 * area_mult()
			info["stagger"] = 0.7
			info["knockback"] = 520.0
			CastFX.play(_world(), id, p.global_position, r, LIGHT_TINT.blue)
			Explosion.blast(_world(), p.global_position, r, damage_for(id) * eff, Color(0.3, 0.7, 1.0), info)
			for b in get_tree().get_nodes_in_group("enemy_bullet"):
				if b.global_position.distance_to(p.global_position - Vector2(0, 100)) < r * 1.2:
					b.queue_free()
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true and n.global_position.distance_to(p.global_position) < r and "_move" in n:
					n._move = ""          # interrupted mid-attack
		"mirror_field":
			p.mirror_time = 3.0 * dur() * eff
			p._say("MIRROR FIELD", "blue")
		"shield_surge":
			p.restore_shield(p.max_shield() * 0.5 * eff)
			p.surge_shield_time = 5.0 * dur()
			p._say("SHIELD SURGE", "blue")
		"singularity":
			var to: Vector2 = mouse_floor() - p.global_position
			var reach := 550.0 * rng()
			if to.length() > reach:
				to = to.normalized() * reach
			var s = load("res://scripts/effects/singularity.gd").new()
			s.radius = 200.0 * area_mult()
			s.damage = damage_for(id) * eff
			_world().add_child(s)
			s.global_position = p.global_position + to
		# ---- purple
		"time_fracture":
			Run.enemy_time = 0.3
			_fracture_time = maxf(_fracture_time, 5.0 * dur() * eff)
			p._say("TIME FRACTURE", "purple")
		"neural_echo":
			if last_id != "" and last_id != "neural_echo":
				var echo_id: String = last_id
				var a := AugDB.get_aug(echo_id)
				var t = null
				if a.target == "enemy":
					t = target_enemy()
				elif a.target == "light":
					t = target_light()
				if a.target == "" or t != null:
					_activate(echo_id, 0.75 * eff, t)
					CastFX.play(_world(), id, p.global_position)
					p._say("ECHO: " + a.name, "purple")
		"neural_hijack":
			if target.get("is_elite") == true:
				target.stagger(2.0 * eff)
				CastFX.play(_world(), "disrupt", target.global_position - Vector2(0, 110 + target.height), 96)
				p._say("DISRUPTED", "purple")
			else:
				target.hijack(8.0 * dur() * eff)
				p._say("HIJACKED", "purple")
		"deja_vu":
			p.rewind(3.0)
		# ---- orange
		"phase_dash":
			p.phase_dash(eff)
		"blink":
			_blink(target if target is Array else _blink_destination(eff))
		"kinetic_slam":
			var to2: Vector2 = mouse_floor() - p.global_position
			var reach2 := 420.0 * rng()
			if to2.length() > reach2:
				to2 = to2.normalized() * reach2
			p.slam_to(p.global_position + to2, damage_for(id) * eff, 210.0 * area_mult(), self)
		"afterimage_aug":
			var d2 = load("res://scripts/effects/exploding_decoy.gd").new()
			d2.texture = p.sprite.sprite_frames.get_frame_texture(p.sprite.animation, p.sprite.frame)
			d2.flip = p.sprite.flip_h
			d2.sprite_offset = p.sprite.offset
			d2.sprite_scale = p.sprite.scale
			d2.damage = damage_for(id) * eff
			d2.radius = 180.0 * area_mult()
			_world().add_child(d2)
			d2.global_position = p.global_position
			p.start_dash(Input.get_vector("move_left", "move_right", "move_up", "move_down"),"Afterimage")
		"velocity":
			p.velocity_origin = p.global_position
			p.velocity_time = 6.0 * dur() * eff
			p._say("VELOCITY", "orange")
		# ---- red
		"rupture":
			var b := Bullet.take(Bullet) as Bullet
			var from: Vector2 = p.global_position + p.muzzle_position()
			b.direction = (mouse_floor() - p.global_position).normalized()
			b.speed = 2400.0
			b.max_distance = 1500.0
			b.damage = damage_for(id) * eff
			b.color = Color(1.0, 0.2, 0.35)
			b.width = 3.0
			b.pierce = 10
			b.info = {"player": true, "ability": true, "kind": "ability", "source": "rupture", "rupture": true}
			b.exclude = [p.get_rid(), p.hitbox.get_rid(), p.feet_hitbox.get_rid()]
			b.height = -p.muzzle_position().y
			_world().add_child(b)
			b.global_position = from
		"bullet_storm":
			p.storm_time = 5.0 * dur() * eff
			p._say("BULLET STORM", "red")
		"deathmark":
			target.deathmark_timer = maxf(target.deathmark_timer,8.0 * dur() * eff)
			StatusFX.attach(target, id)
			p._say("DEATHMARK", "red")
		"ricochet_array":
			var foes := []
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true and n.global_position.distance_to(p.global_position) < 900.0:
					foes.append(n)
			foes.sort_custom(func(a1, b1): return a1.global_position.distance_to(p.global_position) < b1.global_position.distance_to(p.global_position))
			for k in 6:
				var orb = load("res://scripts/effects/homing_orb.gd").new()
				orb.pinball = Run.character=="highscore" and Run.mastery.worn(Run.character,Run.mastery.Slot.AUG2)!=0
				orb.target = foes[k % foes.size()] if not foes.is_empty() else null
				orb.damage = damage_for(id) * eff
				orb.velocity = Vector2.RIGHT.rotated(k * TAU / 6.0) * 500.0
				_world().add_child(orb)
				orb.global_position = p.global_position - Vector2(0, 110.0 + p.height)
		"execution":
			var n2 = _nearest_enemy(170.0 * rng())
			if n2:
				var dmg2 := damage_for(id) * eff
				if n2.get("is_elite") != true and n2.health < n2.max_health * 0.2:
					dmg2 = n2.health + 9999.0
					p._say("EXECUTED", "red")
				elif n2.get("is_elite") == true and n2.health < n2.max_health * 0.5:
					dmg2 *= 2.0
				n2.hit(dmg2, n2.global_position - Vector2(0, 110), (n2.global_position - p.global_position).normalized(), info)
				CastFX.play(_world(), id, n2.global_position - Vector2(0, 104 + n2.height))
				Explosion.blast(_world(), n2.global_position, 80.0, 0.0, Color(1.0, 0.2, 0.3), {})
	if target == null and id in StatusFX.TIMERS:
		StatusFX.attach(p, id)


## Kinetic Slam lands: the shockwave (called by the player when he touches down).
func slam_landed(at: Vector2, dmg: float, r: float) -> void:
	player.invulnerable = maxf(player.invulnerable, 0.35)
	player.motion.cast("landing",LIGHT_TINT.orange)
	player.sfx.cast("landing")
	if player.get("impacts"): player.impacts.spell("kinetic_slam")
	CastFX.play(_world(), "kinetic_slam", at, r)
	var info := _info()
	info["source"] = "kinetic_slam"
	info["stagger"] = 0.6
	info["knockback"] = 420.0
	Explosion.blast(_world(), at, r, dmg, Color(1.0, 0.6, 0.2), info)


# Blink: teleport toward the mouse (not out of the open area).
func _blink_destination(eff: float) -> Array:
	var p = player
	var to: Vector2 = mouse_floor() - p.global_position
	if to.length() < 10.0:
		to = p.facing_vector()
	var dir := to.normalized()
	var dist := minf(420.0 * rng() * eff, maxf(to.length(), 80.0))
	var space: PhysicsDirectSpaceState2D = p.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(p.global_position, p.global_position + dir * dist, 1, [p.get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and (hit.collider as Node).is_in_group("zone_barrier"):
		dist = p.global_position.distance_to(hit.position) - 40.0
	var shape := CircleShape2D.new()
	shape.radius = 34.0
	var d := dist
	while d > 30.0:
		var spot: Vector2 = p.global_position + dir * d
		var sq := PhysicsShapeQueryParameters2D.new()
		sq.shape = shape
		sq.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, spot)
		var floor_at := Walkable.level_height(get_tree(), spot, p.on_piece)
		sq.collision_mask = 1 if floor_at[1] != null else 1 | Walkable.GROUND_BLOCK_LAYER
		sq.exclude = [p.get_rid()]
		if space.intersect_shape(sq, 1).is_empty():
			return [spot, floor_at[1]]
		d -= 15.0
	return []


func _blink(landing: Array) -> void:
	if landing.is_empty():
		return
	var p = player
	var spot: Vector2 = landing[0]
	Explosion.blast(_world(), p.global_position, 70.0, 0.0, Color(1.0, 0.6, 0.2), {})
	CastFX.play(_world(), "exit", p.global_position - Vector2(0,p.height))
	if p.global_position.distance_to(spot)>32.: p.flow.finish("Blink")
	p.global_position = spot
	p.reset_physics_interpolation()
	p.on_piece = landing[1]
	p._update_height()
	CastFX.play(_world(), "blink", spot - Vector2(0,p.height))
	p.invulnerable = maxf(p.invulnerable, 0.25)
	Explosion.blast(_world(), spot, 70.0, 0.0, Color(1.0, 0.6, 0.2), {})
	var cam := p.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()


# ---------------------------------------------------------------- chips that touch cooldowns

func _reduce(i: int, seconds: float) -> void:
	if i < EQ and i >= Run.augment_limit():
		return
	if charges[i] < max_charges(i):
		cd_left[i] -= seconds


## Cuts every running cooldown by this many seconds.
func reduce_all(seconds: float) -> void:
	for i in 5:
		_reduce(i, seconds)


## Neural Fusion immediately restores one charge to a random recharging slot.
func reset_random() -> void:
	var waiting := []
	for i in 5:
		if i < EQ and i >= Run.augment_limit():
			continue
		if charges[i] < max_charges(i):
			waiting.append(i)
	if waiting.is_empty():
		return
	var i: int = waiting.pick_random()
	charges[i] += 1
	cd_left[i] = length(i) if charges[i] < max_charges(i) else 0.0


# ================================================================ Equipment

func _throw(kind: String, to: Vector2, col: Color, on_land: Callable, reach := 520.0) -> void:
	var d: Vector2 = to - player.global_position
	if d.length() > reach * rng():
		d = d.normalized() * reach * rng()
	var t = load("res://scripts/effects/thrown_device.gd").new()
	t.kind = kind
	t.from = player.global_position
	t.to = player.global_position + d
	t.color = col
	t.on_land = on_land
	_world().add_child(t)


func _zone(kind: String, at: Vector2, radius: float, life: float, col: Color) -> Node2D:
	var z = load("res://scripts/effects/zone_device.gd").new()
	z.kind = kind
	z.radius = radius * area_mult()
	z.life = life * dur()
	z.color = col
	z.position = at                    # placed before it starts (it checks what's around it straight away)
	if kind in ["beacon", "launchpad"] and player.on_piece != null:
		z.surface = player.on_piece
		if z.surface.height_at(at) < 0:
			z.position = player.global_position
		z.mount_height = z.surface.height_at(z.position)
	_world().add_child(z)
	return z


func _aim_dir() -> Vector2:
	var d: Vector2 = mouse_floor() - player.global_position
	return d.normalized() if d.length() > 5.0 else player.facing_vector()


func equipment_bonus() -> String:
	return equipment_bonus_for(aug(EQ).get("color",""))


static func equipment_bonus_for(color: String) -> String:
	return {"red":"35% more equipment damage.", "orange":"Recover one dash.",
		"purple":"Reduce augment timers by 4 seconds.", "blue":"Gain 25 overshield for 8 seconds.",
		"green":"Heal 15 HP.", "pink":"Reduce exposure by 35."}.get(color,"")


func use_equipment() -> void:
	if hacked_time > 0:
		return
	var e := aug(EQ)
	var id: String = e.get("id", "")
	if id == "":
		return
	var target = null
	if e.target == "enemy":
		target = target_enemy()
		if target == null:
			player._say("NO TARGET", "red")
			return
	player.motion.cast(id,ChipDB.COLORS[e.color],true)
	player.sfx.cast(id)
	Run.augments_used += 1
	charges[EQ] -= 1
	if Run.chip_set(20,2):
		for j in filled(): _reduce(j,1.)
	if cd_left[EQ] <= 0.0:
		cd_left[EQ] = length(EQ)
	var p = player
	var col: Color = ChipDB.COLORS[e.color]
	var damage := damage_for(id)
	if Run.equipment_level >= 3:
		match e.color:
			"orange": p.dash_charges = mini(p.max_dash_charges(), p.dash_charges + 1)
			"purple":
				for i in filled():
					_reduce(i, 4.0)
			"blue": p.add_overshield(25.0, 8.0)
			"green": p.heal(15.0)
			"pink": p.exposure = maxf(0.0, p.exposure - 35.0)
	match id:
		# ---- red
		"sentry_turret":
			var s = load("res://scripts/effects/sentry_turret.gd").new()
			s.damage = damage
			s.life = 15.0 * dur()
			_world().add_child(s)
			s.global_position = p.global_position + _aim_dir() * 40.0
		"seeker_drone":
			var orb = load("res://scripts/effects/homing_orb.gd").new()
			orb.target = target
			orb.damage = damage
			orb.bounces = 0
			orb.explode_radius = 150.0 * area_mult()
			orb.speed = 650.0
			orb.velocity = Vector2(0, -400)
			_world().add_child(orb)
			orb.global_position = p.global_position - Vector2(0, 150.0 + p.height)
		"rail_cannon":
			p.terrain_attack()
			var rc = load("res://scripts/effects/rail_cannon.gd").new()
			rc.damage = damage
			rc.aim = _aim_dir()
			_world().add_child(rc)
			rc.global_position = p.global_position + _aim_dir() * 50.0
		# ---- orange
		"thruster_pack":
			p.start_thrust(5.0 * dur())
		"extraction_beacon":
			_beacon = _zone("beacon", p.global_position, 60.0, 15.0, col)
			p._say("BEACON SET - PRESS Q TO RETURN", "orange")
		"kinetic_launchpad":
			_zone("launchpad", p.global_position + _aim_dir() * 70.0, 60.0, 15.0, col)
		# ---- purple
		"interference_drone":
			var dr = load("res://scripts/effects/follow_drone.gd").new()
			dr.kind = "interference"
			dr.life = 15.0 * dur()
			dr.color = col
			_world().add_child(dr)
		"stasis_projector":
			_throw(id, mouse_floor(), col, func(at: Vector2):
				_zone("stasis", at, 220.0, 8.0, col))
		"signal_scrambler":
			_zone("scrambler", p.global_position, 400.0, 10.0, col)
		# ---- blue
		"magnetic_barrier":
			var b = load("res://scripts/effects/barrier_device.gd").new()
			b.kind = "magnetic"
			b.facing = _aim_dir()
			b.life = 8.0 * dur()
			b.length = 230.0 * area_mult()
			b.position = p.global_position + _aim_dir() * 95.0
			_world().add_child(b)
		"guardian_drone":
			var gd = load("res://scripts/effects/follow_drone.gd").new()
			gd.kind = "guardian"
			gd.life = 12.0 * dur()
			gd.color = col
			_world().add_child(gd)
		"interceptor_array":
			_zone("interceptor", p.global_position, 350.0, 12.0, col)
		# ---- green
		"medical_station":
			_zone("medical", p.global_position, 160.0, 15.0, col)
		"nanite_canister":
			_throw(id, mouse_floor(), col, func(at: Vector2):
				var f := DamageField.new()
				f.radius = 200.0 * area_mult()
				f.dps = damage
				f.duration = 8.0 * dur()
				f.color = col
				f.info = {"player": true, "kind": "nanite"}
				_world().add_child(f)
				f.global_position = at)
			p.add_hot(25.0, 8.0)
		"life_support":
			p.life_support_time = 10.0 * dur()
			p._say("LIFE SUPPORT ARMED", "green")
		# ---- pink
		"portable_emitter":
			var pl = load("res://scripts/effects/portable_light.gd").new()
			pl.life = 12.0 * dur()
			pl.radius = 160.0 * area_mult()
			_world().add_child(pl)
			pl.global_position = p.global_position + _aim_dir() * 60.0
			var wheel = load("res://scripts/effects/colour_wheel.gd").new()
			wheel.light = pl
			wheel.seconds = pl.life
			_world().add_child(wheel)
		"spectrum_drone":
			var sd = load("res://scripts/effects/portable_light.gd").new()
			sd.life = 15.0 * dur()
			sd.radius = 130.0 * area_mult()
			sd.follow = p
			sd.cycle = true
			_world().add_child(sd)
			sd.global_position = p.global_position
		"lumen_transmitter":
			for l in get_tree().get_nodes_in_group("light_fixture"):
				if l.has_method("set_friendly") and l.global_position.distance_to(p.global_position) < 900.0 * area_mult():
					l.set_friendly(10.0 * dur())
			Explosion.blast(_world(), p.global_position, 300.0, 0.0, col, {})
			p._say("LUMEN TRANSMITTER", "pink")
			CastFX.play(_world(), id, p.global_position, 900.0 * area_mult(), PINK, 1.25)
	if id in StatusFX.TIMERS:
		StatusFX.attach(p, id)


func clear_beacon() -> void:
	if is_instance_valid(_beacon):
		_beacon.queue_free()
		cd_left[EQ] = length(EQ)
	_beacon = null


## Extraction Beacon: back to the beacon (then its cooldown starts).
func _beacon_return() -> void:
	if hacked_time > 0:
		return
	player.sfx.cast("recall")
	CastFX.play(_world(), "exit", player.global_position)
	CastFX.play(_world(), "recall", _beacon.global_position - Vector2.DOWN * _beacon.mount_height)
	var p = player
	Explosion.blast(_world(), p.global_position, 70.0, 0.0, Color(1.0, 0.6, 0.2), {})
	if p.global_position.distance_to(_beacon.global_position)>32.: p.flow.finish("Recall")
	p.global_position = _beacon.global_position
	p.reset_physics_interpolation()
	p.velocity = Vector2.ZERO
	p.on_piece = _beacon.surface if is_instance_valid(_beacon.surface) else null
	p._update_height()
	p.invulnerable = maxf(p.invulnerable, 0.3)
	Explosion.blast(_world(), p.global_position, 70.0, 0.0, Color(1.0, 0.6, 0.2), {})
	var cam := p.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	clear_beacon()
