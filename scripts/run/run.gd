extends Node
## The current run (autoload "Run"): which round you're on and which microchips you've picked.
## Dying ends the run: everything here is cleared and you start again at round 1.
##
## Other scripts ask it things like:
##   Run.has("vampire")        - do you have that chip?
##   Run.mult("dmg")           - 1 + all the chips' "dmg" bonuses (1.1 with Gunsmith)
##   Run.add("dash_charges")   - just the bonuses added up (1 with Double Step)

const ChipDB = preload("res://scripts/run/chip_db.gd")
const Synergies = preload("res://scripts/run/synergies.gd")
const Difficulty = preload("res://scripts/run/difficulty.gd")

signal chips_changed
signal character_changed

# Keep the last choice highlighted on retry. A new run still opens the picker.
const CHARACTERS := {
	"protagonist": {"name": "Gunslinger", "accent": Color("#ff4994"),
		"weapons": ["pistol", "rifle"],
		"passives": ["quickdraw", "encore", "hot_swap"],
		"cone": Color(1.0, 0.35, 0.75),
		"frames": "res://art/protagonist/neon/player_frames.res"},
	"photographer": {"name": "Snapshot", "accent": Color("#ffb634"),
		"weapons": ["rifle"],
		"passives": ["freeze_frame", "perfect_focus", "double_exposure"],
		"cone": Color("#ffb634"),
		"frames": "res://art/photographer/neon/player_frames.res"},
	"volt": {"name": "Ronin", "accent": Color("#bcf33d"),
		"weapons": ["rifle"],
		"passives": ["perfect_step", "lone_wolf", "shadow_walker"],
		"cone": Color("#66ff80"),
		"frames": "res://art/volt/neon/player_frames.res"},
}

# Chips follow the order shown on the roster. Each can be taken independently.
const PASSIVE_CHIPS := ["passive_1", "passive_2", "passive_3"]
# Base value, upgraded value and the card text that displays both.
const PASSIVE_UPGRADES := {
	"quickdraw": [20, 30, "Gain +%s%% → +%s%% damage for 2s after switching weapons."],
	"encore": [25, 40, "Kills refill %s%% → %s%% of your stowed magazine."],
	"hot_swap": [35, 50, "Hit a foe with both weapons within 3s. Blast damage rises from %s to %s."],
	"freeze_frame": [3, 2, "Hold %s → %s foes in your cone for 0.5s to freeze them."],
	"perfect_focus": [5, 10, "Gain +%s%% → +%s%% crit chance per second in focus. Max 25%%."],
	"double_exposure": [50, 75, "Every fifth weapon hit echoes for %s%% → %s%% damage."],
	"perfect_step": [40, 60, "Dash through a projectile to send a slash for %s → %s damage."],
	"lone_wolf": [25, 40, "Deal +%s%% → +%s%% damage with exactly one foe nearby."],
	"shadow_walker": [1.5, 2.5, "Turn invisible for %ss → %ss when you leave colored light."],
}

var character := "protagonist":
	set(id):
		if id != character and CHARACTERS.has(id):
			character = id
			character_changed.emit()

var round_num := 1
var chips: Array[String] = []
var _mods := {}              # stat -> total from all chips
var _tiers := {}             # colour -> synergy tier (0-4)
var _chip_set := {}          # id -> true, for fast has()
var _counts := {}            # colour -> how many chips of it

# things that last the whole run
var harvest_health := 0.0          # max health gained from Harvest
var capacitor_slot := -1           # which ability Capacitor gave an extra charge (0-3)
var kills := 0
var scrap := 20
var equipment_level := 1
var upgraded_augments := {}
var dashes := 0

# Neural Augments: the 4 abilities picked on the loadout screen (Q F C V). The last loadout is
# kept between runs so it's already selected next time.
var augments: Array = ["spectral_pulse", "blink", "hardlight_dome", "rupture"]
var equipment := "sentry_turret"  # the one piece of equipment (key 1)
var loadout_done := false          # picked for this run yet?
var enemy_time := 1.0              # Time Fracture: enemies (and their shots) move at this speed


func new_run() -> void:
	round_num = 1
	loadout_done = false
	enemy_time = 1.0
	chips.clear()
	harvest_health = 0.0
	capacitor_slot = -1
	kills = 0
	scrap = 20
	equipment_level = 1
	upgraded_augments.clear()
	dashes = 0
	_rebuild()


func has(id: String) -> bool:
	return _chip_set.has(id)


func passive_value(id: String) -> float:
	var slot: int = CHARACTERS[character].passives.find(id)
	var upgraded := slot >= 0 and has(PASSIVE_CHIPS[slot])
	return PASSIVE_UPGRADES[id][1 if upgraded else 0]


func chip_details(id: String) -> Dictionary:
	var data := ChipDB.get_chip(id)
	if id == "black_market" and has("high_roller"):
		data = data.duplicate()
		data.desc = "Adds one chip to the High Roller draw pool each round."
		return data
	var slot := PASSIVE_CHIPS.find(id)
	if slot < 0:
		return data
	var passive: String = CHARACTERS[character].passives[slot]
	var upgrade: Array = PASSIVE_UPGRADES[passive]
	data = data.duplicate()
	data.passive_slot = slot + 1
	data.name = passive.replace("_", " ").to_upper() + "+"
	data.desc = upgrade[2] % [upgrade[0], upgrade[1]]
	return data


func add_chip(id: String) -> void:
	add_chips([id])


## Install a pair together so stat changes and synergies resolve only once.
func add_chips(ids: Array) -> void:
	var before := chips.size()
	for id in ids:
		if not chips.has(id) and not ChipDB.get_chip(id).is_empty():
			chips.append(id)
	if chips.size() != before:
		_rebuild()


func augment_limit() -> int:
	return 3 if has("power_trip") else 4


func active_augments() -> Array:
	return augments.slice(0, augment_limit())


## Recalculate stats and color bonuses once for the whole transaction.
func exchange_chips(give: Array, receive := "") -> void:
	if receive != "" and ChipDB.get_chip(receive).is_empty():
		return
	for id in give:
		chips.erase(id)
		if id == "capacitor":
			capacitor_slot = -1
	if receive != "":
		if receive == "capacitor":
			capacitor_slot = 0
		chips.append(receive)
	_rebuild()


func add(stat: String) -> float:
	return _mods.get(stat, 0.0)


## 1 + the chips' bonuses for that stat (never below 0.05).
func mult(stat: String) -> float:
	return maxf(0.05, 1.0 + _mods.get(stat, 0.0))


func _rebuild() -> void:
	_mods.clear()
	_chip_set.clear()
	_counts.clear()
	for id in chips:
		_chip_set[id] = true
		var col: String = ChipDB.get_chip(id).get("color", "")
		_counts[col] = _counts.get(col, 0) + 1
	for id in chips:
		var c := ChipDB.get_chip(id)
		for k in c.get("mods", {}):
			_mods[k] = _mods.get(k, 0.0) + float(c.mods[k])
	# colour synergies (3 / 6 / 9 / 12 chips of one colour)
	_tiers.clear()
	for col in Synergies.SYNERGIES:
		var t := _count_tier(col)
		_tiers[col] = t
		for lvl in t:
			var m: Dictionary = Synergies.SYNERGIES[col].mods[lvl]
			for k in m:
				_mods[k] = _mods.get(k, 0.0) + float(m[k])
	chips_changed.emit()


## How many chips of this colour you have.
func count(color: String) -> int:
	return _counts.get(color, 0)


## Synergy tier for a colour: 0 = none, 1 = Minor (3 chips), 2 = Advanced (6), 3 = Major (9), 4 = Ascension (12).
func tier(color: String) -> int:
	return _tiers.get(color, 0)


func _count_tier(color: String) -> int:
	var n := count(color)
	var t := 0
	for need in Synergies.TIERS:
		if n >= need:
			t += 1
	return t


## Has this colour reached at least this tier? (1 = Minor ... 4 = Ascension)
func syn(color: String, level: int) -> bool:
	return tier(color) >= level


## How much tougher enemies are this round (health and damage multipliers).
func enemy_health_mult() -> float:
	return Difficulty.health_mult(round_num, has("black_market"))


func enemy_damage_mult() -> float:
	return Difficulty.damage_mult(round_num, has("black_market"))


func wave_roster() -> Array:
	var wave := Difficulty.roster(round_num)
	if has("wanted"):
		# Reserve a spawn for the extra elite even on crowded maps.
		wave.push_front(Difficulty.ENDLESS_ELITES.pick_random())
	return wave


## High Roller draws two distinct rewards from the usual round chest.
## Extra choice bonuses expand that pool. Shops still use roll_chips directly.
func chest_offers(bonus := 0) -> Array:
	var offer := roll_chips((4 if has("black_market") else 3) + bonus)
	if has("high_roller"):
		offer.shuffle()
		return offer.slice(0, 2)
	return offer


## Picks the chips a chest offers: `count` different ones you don't have yet. Each card has a
## small chance to be a corrupted chip.
func roll_chips(count: int) -> Array:
	var normal := []
	var corrupted := []
	for c in ChipDB.CHIPS:
		if chips.has(c.id):
			continue
		if c.color == "corrupted":
			corrupted.append(c.id)
		else:
			normal.append(c.id)
	normal.shuffle()
	corrupted.shuffle()
	var picked := []
	for i in count:
		if not corrupted.is_empty() and (randf() < 0.12 or normal.is_empty()):
			picked.append(corrupted.pop_back())
		elif not normal.is_empty():
			# don't offer two of the same colour if we can help it
			var idx := 0
			for j in normal.size():
				var col: String = ChipDB.get_chip(normal[j]).color
				var clash := false
				for p in picked:
					if ChipDB.get_chip(p).color == col:
						clash = true
				if not clash:
					idx = j
					break
			picked.append(normal[idx])
			normal.remove_at(idx)
	return picked
