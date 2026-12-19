extends Node
## The current run (autoload "Run"): which round you're on and which microchips you've picked.
## Death resets the run. The skill profile belongs to the rider across runs.
##
## Other scripts ask it things like:
##   Run.has("vampire")        - do you have that chip?
##   Run.copies("vampire")     - how many copies are installed?
##   Run.mult("dmg")           - 1 + all the chips' "dmg" bonuses (1.1 with Gunsmith)
##   Run.add("dash_charges")   - just the bonuses added up (1 with Double Step)

const Pace = preload("res://scripts/pace.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const PrestigeDB = preload("res://scripts/run/prestige_db.gd")
var prestige := ""
var transcendent := false

const Synergies = preload("res://scripts/run/synergies.gd")
const Difficulty = preload("res://scripts/run/difficulty.gd")
const Gold = preload("res://scripts/run/gold_db.gd")
var gold: Array = []
var gold_unlocked := false
var discovered_rooms := []
var discovered_districts := []
var ghost_riders := []
var grid_bonus := 0
var sky_bonus := false
var ghost_off := []
var growth_bonus := false
var augments_used := 0
var hits_taken := 0
var light_buffs := 0

func roll_gold(n: int, hue := "") -> Array:
	return Gold.draw(n,gold,gold_unlocked,hue)


func install_gold(id: String, trade: Array = []) -> bool:
	if not Gold.ITEMS.has(id) or id in gold or (id == Gold.UNLOCK and not gold_unlocked):
		return false
	if trade.size() > 2 or gold.size()-trade.size() >= Gold.CAP:
		return false
	for old in trade:
		if not old in gold or trade.count(old) != 1:
			return false
	for old in trade:
		gold.erase(old)
	gold.append(id)
	_rebuild()
	return true


func discover_room(id: String):
	if id in discovered_rooms:
		return
	discovered_rooms.append(id)
	_save_journal()

func discover_district(id: String):
	if id not in discovered_districts:
		discovered_districts.append(id)
		_save_journal()

func unlock_ghost():
	if character not in ghost_riders:
		ghost_riders.append(character)
		_save_journal()

func _save_journal():
	if not skills.path.is_empty():
		var cfg := ConfigFile.new()
		cfg.set_value("journal","rooms",discovered_rooms)
		cfg.set_value("journal","districts",discovered_districts)
		cfg.set_value("journal","ghost",ghost_riders)
		cfg.set_value("journal","ghost_off",ghost_off)
		if cfg.save("user://rooms.cfg")!=OK:
			push_warning("Could not save room journal")


func unlock_gold() -> void:
	gold_unlocked = true
	if not skills.path.is_empty():
		var cfg := ConfigFile.new()
		cfg.set_value("legendary","king",true)
		if cfg.save("user://gold.cfg") != OK:
			push_warning("Cannot save legendary unlock")


func drawback(id: String) -> bool:
	return has(id) and Gold.UNLOCK not in gold


const STACK_LIMIT := 5
const SLOT_KEYS := ["1", "2", "3", "4", "Q"]

signal chips_changed
signal skills_changed(refunded: bool)
signal character_changed

var roster_confirmed := false
const HIVE_SIZE := 6
const CLAMP_ARC := 80

# Weapon keys are shared animation and ammo slots. Profiles set base damage,
# shots per second and range in world pixels for each character.
const CHARACTERS := {
	"protagonist": {"name": "Gunslinger", "accent": Color("#ff4994"),
		"weapons": {
			"pistol": {"label": "PISTOL", "damage": 30.0, "shots_per_second": 5.0, "range": 1080.0},
			"rifle": {"label": "RIFLE", "damage": 15.0, "shots_per_second": 10.0, "range": 1800.0},
		},
		"passives": ["quickdraw", "encore", "hot_swap"],
		"cone": Color(1.0, 0.35, 0.75),
		"frames": "res://art/protagonist/neon/player_frames.res"},
	"photographer": {"name": "Snapshot", "accent": Color("#ffb634"),
		"weapons": {
			"rifle": {"label": "MARKSMAN RIFLE", "damage": 50.0, "shots_per_second": 2.5, "range": 2400.0},
		},
		"passives": ["freeze_frame", "perfect_focus", "double_exposure"],
		"cone": Color("#ffb634"),
		"frames": "res://art/photographer/neon/player_frames.res"},
	"volt": {"name": "Ronin", "accent": Color("#bcf33d"),
		"shield_bonus": 25.0,
		"weapons": {
			"rifle": {"label": "SMG", "damage": 11.0, "shots_per_second": 15.0, "range": 900.0},
		},
		"passives": ["perfect_step", "lone_wolf", "shadow_walker"],
		"cone": Color("#66ff80"),
		"frames": "res://art/volt/neon/player_frames.res"},
	"swarm": {"name": "Swarm", "accent": Color("#339aff"),
		"weapons": {
			"rifle": {"label": "STINGERS", "damage": 11.0, "shots_per_second": 8.0, "range": 1500.0},
		},
		"passives": ["hive_mind", "honeycomb", "pollination"],
		"cone": Color("#339aff"),
		"attack": "%d homing bees. Each returns after 1.6s or within 0.5s of hitting an enemy." % HIVE_SIZE,
		"frames": "res://art/trio/swarm.res"},
	"hotwire": {"name": "Hotwire", "accent": Color("#ff353f"),
		"shield_bonus": 50.0,
		"weapons": {
			"rifle": {"label": "POWER CLAMPS", "damage": 36.0, "shots_per_second": 3.0, "range": 450.0},
		},
		"passives": ["overclock", "scrap_metal", "short_circuit"],
		"cone": Color("#ff353f"),
		"attack": "Sweep an %d° arc. Hold fire for continuous swings. Overclock shortens recovery." % CLAMP_ARC,
		"frames": "res://art/trio/hotwire.res"},
	"highscore": {"name": "Highscore", "accent": Color("#b659ff"),
		"weapons": {
			"rifle": {"label": "PIXEL BLASTER", "damage": 22.0, "shots_per_second": 6.0, "range": 1200.0},
		},
		"passives": ["combo_counter", "power_up", "extra_life"],
		"cone": Color("#b659ff"),
		"attack": "Pixels bounce for half damage. Spend 5 energy, earn 10 per kill. Pause to recharge. At zero, recover to 25 to restart.",
		"frames": "res://art/trio/highscore.res"},
}

# Chips follow the order shown on the roster. Each can be taken independently.
const PASSIVE_CHIPS := ["passive_1", "passive_2", "passive_3"]
# Base value, upgraded value and the card text that displays both.
const PASSIVE_UPGRADES := {
	"hive_mind": [3, 4, "Raise the companion limit from %s to %s."],
	"honeycomb": [10, 9, "Charge a one-hit barrier in %s → %s seconds."],
	"pollination": [15, 20, "Bonus damage to marked foes rises from %s%% to %s%%."],
	"overclock": [5, 6, "Each swing grants %s%% → %s%% attack speed."],
	"scrap_metal": [10, 15, "Restore %s → %s shield every 5 kills."],
	"short_circuit": [26, 36, "Pulse damage increases from %s to %s."],
	"combo_counter": [2, 3, "Gain %s%% → %s%% damage per kill, capped at 50%%."],
	"power_up": [6, 8, "Arcade boosts last %s → %s seconds."],
	"extra_life": [25, 35, "Revive with %s%% → %s%% health."],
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

var training = preload("res://scripts/practice/facility.gd").new()
var archives = preload("res://scripts/archives/library.gd").new()
var mastery := preload("res://scripts/run/mastery_profile.gd").new()
var skills := preload("res://scripts/run/skill_profile.gd").new()
var _skill_mods := {}


func _ready() -> void:
	# Simulations and test scripts must never grant points to a real profile.
	if DisplayServer.get_name() != "headless" and not "--script" in OS.get_cmdline_args():
		skills.restore("user://rider_skills.cfg",CHARACTERS)
		training.restore("user://proving_grounds.cfg")
		archives.restore("user://neon_archives")
		var cfg := ConfigFile.new()
		if cfg.load("user://rooms.cfg") == OK:
			discovered_rooms = cfg.get_value("journal","rooms",[])
			discovered_districts = cfg.get_value("journal","districts",[])
			ghost_riders = cfg.get_value("journal","ghost",[])
			ghost_off = cfg.get_value("journal","ghost_off",[])
		mastery.restore("user://rider_mastery.cfg",ghost_riders)
		if cfg.load("user://gold.cfg") == OK:
			gold_unlocked = cfg.get_value("legendary","king",false)
	_skill_mods = skills.modifiers(character,CHARACTERS[character].passives)


func learn(hero: String, branch: String, index: int) -> bool:
	if not CHARACTERS.has(hero) or branch not in CHARACTERS[hero].passives:
		return false
	if not skills.unlock(hero,branch,index):
		return false
	if hero == character:
		_skill_mods = skills.modifiers(hero,CHARACTERS[hero].passives)
		skills_changed.emit(false)
	return true


func reset_skills(hero: String) -> int:
	if not CHARACTERS.has(hero):
		return 0
	var points := skills.refund(hero)
	if points > 0 and hero == character:
		_skill_mods.clear()
		skills_changed.emit(true)
	return points


var character := "protagonist":
	set(id):
		if id != character and CHARACTERS.has(id):
			character = id
			_skill_mods = skills.modifiers(id,CHARACTERS[id].passives)
			character_changed.emit()

const FOCUS_WEIGHT := 3
var chip_focus := ""
var round_num := 1
var combat_seconds := 0.0
var chips: Array[String] = []
var _mods := {}              # stat -> total from all chips
var _augment_points := {}
var _gear_color := ""
var _tiers := {}             # colour -> synergy tier (0-4)
var _copies := {}            # one entry per ID, in pickup order
var _powers := {}            # current magnitude of each special effect
var _taken_corrupted := {}   # selling or fusing one doesn't put it back into the run
var _counts := {}            # colour -> how many chips of it

# things that last the whole run
var extra_life_used := false
var trio_kills := 0
var clinic_health := 0.
var harvest_health := 0.0          # max health gained from Harvest
var capacitor_slots: Array[int] = []  # one target per copy, newest removed first
var kills := 0
# Split by kind and the id captured at launch. The final hit only counts
# remaining HP, after absorption, armor, crits and vulnerability.
var damage_rows := {}
var damage_total := 0.
var environment_damage := 0.
var environment_kills := 0
var mutation_perks := {}
const Sets = preload("res://scripts/run/chip_sets.gd")
var set_counts := {}
var set_missing := {}
var death_wish_used := false
var hunt_due := 0
var hunter_wins := 0
var set_run := 0
signal set_completed(number: int)
var damage_closed := false
const EQUIPMENT_DAMAGE := {"rail":"rail_cannon","turret":"sentry_turret","nanite":"nanite_canister","explosive":"seeker_drone"}
const DAMAGE_LABELS := {"echo":"Double Exposure","flash":"Flash Point","melee":"Impact Dash",
	"flow_slash":"Overdrive slash","flow_wave":"Overdrive shockwave",
	"companion":"Hive Mind","drop":"Landing impact","light":"Light burst","cascade":"Critical cascade",
	"revive":"Game Over","gold_afterimage":"Afterimage (gold)"}



signal scrap_collected(amount: int)
var scrap := 20:
	set(value):
		if value>scrap and archives.live:
			archives.live.values.scrap += value-scrap
			archives.live.notice("scrap",archives.live.values.scrap)
		scrap = value
var equipment_level := 1
var upgraded_augments := {}
var dashes := 0
var enemy_time := 1.0

# Neural Augments: the 4 abilities on 1–4. The last loadout is
# kept between runs so it's already selected next time.
var augments: Array = ["spectral_pulse", "blink", "hardlight_dome", "rupture"]:
	set(value):
		augments = value
		if loadout_done:
			_rebuild()
var equipment := "sentry_turret":
	set(value):
		equipment = value
		if loadout_done:
			_rebuild()
var loadout_done := false:
	set(value):
		if loadout_done != value:
			loadout_done = value
			_rebuild()


func record_damage(amount: float, info: Dictionary) -> void:
	if damage_closed or amount <= 0.: return
	if not info.get("player",false) and not info.has("controlled_by"): return
	mastery.session.dealt(amount,info)
	var kind: String = info.get("kind","other")
	var id: String = info.get("effect",info.get("controlled_by",info.get("source",kind)))
	var category := "EFFECT"
	if info.get("environment",false) or kind=="barrel":
		category = "TERRAIN"
		id = info.get("source_name","Barrel" if kind=="barrel" else "Terrain")
		environment_damage += amount
	elif info.has("weapon"):
		category = "WEAPON"
		id = info.weapon
	elif info.has("effect") or id in ["satellite","overkill","gold_chain","mirror_universe"]:
		category = "CHIP"
	elif EQUIPMENT_DAMAGE.has(kind) or info.has("equipment"):
		category = "EQUIPMENT"
		id = info.get("equipment",EQUIPMENT_DAMAGE.get(kind,kind))
	elif info.get("ability",false) or info.has("controlled_by") or id=="mirror_field":
		category = "ABILITY"
	var key := category+"/"+id
	var row = damage_rows.get(key)
	if row==null:
		# Formatting and database lookups happen once per source per run.
		var label: String = DAMAGE_LABELS.get(id,id.capitalize())
		match category:
			"TERRAIN": label = id
			"WEAPON": label = CHARACTERS[character].weapons.get(id,{}).get("label",id.capitalize())
			"CHIP": label = Gold.ITEMS[id][0] if Gold.ITEMS.has(id) else label
			"EQUIPMENT": label = EqDB.get_eq(id).get("name",id.capitalize())
			"ABILITY": label = AugDB.get_aug(id).get("name",id.capitalize())
		row = {"category":category,"label":label,"damage":0.}
		damage_rows[key] = row
	row.damage += amount
	damage_total += amount
	if archives.live: archives.live.dealt(amount,info)


func equip_augment(slot: int, id: String) -> void:
	if slot == augments.size():
		augments.append(id)
	else:
		augments[slot] = id
	_rebuild()



func new_run(hero := "", focus := "") -> void:
	mastery.session.active = false
	set_run += 1
	death_wish_used = false
	hunt_due = 0
	hunter_wins = 0
	set_counts.clear()
	set_missing.clear()
	mutation_perks.clear()
	mastery.save()
	prestige = ""
	transcendent = false
	chip_focus = focus if focus in Synergies.SYNERGIES else ""
	roster_confirmed = CHARACTERS.has(hero)
	if roster_confirmed:
		character = hero
	round_num = 1
	combat_seconds = 0.0
	damage_rows.clear()
	damage_total = 0.
	environment_damage = 0.
	environment_kills = 0
	damage_closed = false
	enemy_time = 1.0
	gold.clear()
	augments_used = 0
	hits_taken = 0
	light_buffs = 0
	chips.clear()
	_taken_corrupted.clear()
	extra_life_used = false
	trio_kills = 0
	harvest_health = 0.0
	clinic_health = 0.
	grid_bonus = 0
	sky_bonus = false
	growth_bonus = false
	capacitor_slots.clear()
	kills = 0
	scrap = 20
	equipment_level = 1
	upgraded_augments.clear()
	dashes = 0
	if loadout_done:
		loadout_done = false
	else:
		_rebuild()


func has(id: String) -> bool:
	return _copies.has(id)


func copies(id: String) -> int:
	return _copies.get(id, 0)


func power(id: String) -> float:
	return _powers.get(id, 0.0)


func chip_ids() -> Array:
	return _copies.keys()


func can_take(id: String) -> bool:
	var data := ChipDB.get_chip(id)
	if data.is_empty():
		return false
	if data.color == "corrupted":
		return not _taken_corrupted.has(id)
	return chips.count(id) < STACK_LIMIT


func _install(id: String, target: int) -> void:
	if not can_take(id):
		return
	if ChipDB.get_chip(id).color == "corrupted":
		_taken_corrupted[id] = true
	if id == "capacitor":
		capacitor_slots.append(target if target >= 0 and target < active_augments().size() else 0)
	chips.append(id)


func trigger_interval(id: String) -> int:
	match id:
		"double_exposure": return 4 if skill("contact_sheet") else 5
		"scrap_metal": return 4 if skill("scrapper") else 5
		"short_circuit": return 3 if skill("triple_beat") else 4
		"power_up": return 7 if skill("prize_drop") else 10
	return 1


func passive_value(id: String) -> float:
	var slot: int = CHARACTERS[character].passives.find(id)
	return _passive_at(id, copies(PASSIVE_CHIPS[slot]) if slot >= 0 else 0)


func _passive_at(id: String, n: int) -> float:
	var values: Array = PASSIVE_UPGRADES[id]
	var amount: float = values[0] + (n+grid_bonus) * (values[1] - values[0])
	return maxf(1.0, amount) if id == "freeze_frame" else amount + skills.bonus(character,id)


func flash_cooldown(n: int) -> float:
	# Once Freeze Frame can trigger on one enemy, copies shorten its cooldown.
	return 8.0 - maxi(0, n + grid_bonus - 2) + skills.bonus(character,"freeze_frame")


const KIT_CHIPS := {
	"hotwire": {
		"quickloader": "Half the reload speed bonus applies to swing speed (+{n}% reload).",
		"extended_magazine": "Overclock lasts {n}% longer between swings.",
		"combat_roll": "Dashing cuts the current swing recovery by {n}%.",
		"first_impression": "The first swing with no Overclock stacks deals {n}% extra damage.",
	},
	"swarm": {
		"quickloader": "Stingers return {n}% faster.",
		"extended_magazine": "Increases hive capacity by {n}%.",
		"combat_roll": "Dashing recalls {n}% of your hive immediately.",
		"first_impression": "Launch from a full hive for {n}% extra damage.",
	},
	"highscore": {
		"quickloader": "Arcade energy recharges {n}% faster.",
		"extended_magazine": "Increases arcade energy capacity by {n}%.",
		"combat_roll": "Dashing restores {n}% of maximum energy.",
		"first_impression": "Fire at full energy for {n}% extra damage.",
	},
}


## Offers preview the next copy. Installed chips show their current combined effect.
func chip_details(id: String, offer := false) -> Dictionary:
	var data := ChipDB.get_chip(id)
	if Gold.UNLOCK in gold and data.get("color") == "corrupted":
		data = data.duplicate()
		data.bad = "Penalty removed by Corruption King."
		if id == "high_roller":
			data.desc = "Choose two rewards per round chest."
	if id == "black_market" and has("high_roller"):
		data = data.duplicate()
		data.desc = "Adds one chip to the High Roller draw pool each round."
		return data
	if data.is_empty() or data.color == "corrupted":
		return data
	var n := maxi(copies(id) + int(offer), 1)
	data = data.duplicate()
	data.stack = n
	if character in KIT_CHIPS and id in KIT_CHIPS[character]:
		data.template = KIT_CHIPS[character][id]
	data.desc = ChipDB.description(data, n)
	if id == "capacitor" and offer:
		data.desc = "Give a chosen augment one more charge. You can pick the same slot again."
	if id == "capacitor" and not offer and not capacitor_slots.is_empty():
		var assigned := PackedStringArray()
		for i in 4:
			var count_here := capacitor_slots.count(i)
			if count_here > 0:
				assigned.append("%s +%d" % [SLOT_KEYS[i], count_here])
		data.desc = "Extra charges   /   " + "   ".join(assigned)
	var slot := PASSIVE_CHIPS.find(id)
	if slot < 0:
		return data
	var passive: String = CHARACTERS[character].passives[slot]
	var upgrade: Array = PASSIVE_UPGRADES[passive]
	data.passive_slot = slot + 1
	data.name = passive.replace("_", " ").to_upper() + "+"
	var before := n - 1 if offer else 0
	var extra := 0.
	if passive == "double_exposure" and skill("burn_in"):
		extra = 25.
	if passive == "perfect_step" and skill("sharpen"):
		extra = 20.
	data.desc = upgrade[2] % [String.num(_passive_at(passive, before)+extra, 1).trim_suffix(".0"),
			String.num(_passive_at(passive, n)+extra, 1).trim_suffix(".0")]
	if passive == "freeze_frame" and n >= 2:
		data.desc = "Hold one foe in your cone for 0.5s to freeze. %ds cooldown." % flash_cooldown(n)
	if passive == "freeze_frame" and skill("fast_shutter"):
		data.desc = data.desc.replace("0.5s","0.25s")
	if passive == "double_exposure" and skill("contact_sheet"):
		data.desc = data.desc.replace("fifth","fourth")
	if passive == "perfect_focus" and skill("sharp_eye"):
		data.desc = data.desc.replace("Max 25%","Max 40%")
	if passive == "combo_counter" and skill("high_roller"):
		data.desc = data.desc.replace("at 50%","at 75%")
	if passive == "quickdraw" and skill("flash_draw"):
		data.desc = data.desc.replace("for 2s","for 3s")
	if passive == "hot_swap" and skill("long_fuse"):
		data.desc = data.desc.replace("within 3s","within 6s")
	if passive == "scrap_metal" and skill("scrapper"):
		data.desc = data.desc.replace("5 kills","4 kills")
	if passive == "lone_wolf" and skill("twin_hunt"):
		data.desc = data.desc.replace("exactly one foe","one or two foes")
	return data


func add_chip(id: String, target := 0) -> void:
	add_chips([id], target)


## Install a pair together so stat changes and synergies resolve only once.
func add_chips(ids: Array, target := 0) -> void:
	var before := chips.size()
	if "power_trip" in ids and target == 3 and can_take("power_trip"):
		target = 0
	for id in ids:
		_install(id, target)
	if chips.size() != before:
		_rebuild()


# Deep Net bypasses ordinary acquisition limits once per run.
func deep_copy(id: String, target: int):
	if not has(id) or id not in chips:
		return
	for i in 3:
		chips.append(id)
		if id=="capacitor": capacitor_slots.append(target)
	_rebuild()


func augment_limit() -> int:
	return 3 if drawback("power_trip") else 4


func active_augments() -> Array:
	return augments.slice(0, augment_limit())


## Recalculate stats and color bonuses once for the whole transaction.
func exchange_chips(give: Array, receive := "", target := 0) -> bool:
	if receive != "" and not can_take(receive):
		return false
	# Validate both inputs before consuming either, including two of one ID.
	for id in give:
		if copies(id) < give.count(id):
			return false
	for id in give:
		chips.erase(id)
		if id == "capacitor":
			capacitor_slots.pop_back()
	if receive != "":
		_install(receive, target)
	_rebuild()
	return true


func choose_prestige(id: String, practice := false) -> bool:
	if (prestige != "" and not practice) or id not in PrestigeDB.PATHS[character]:
		return false
	prestige = id
	_rebuild()
	return true


func skill(id: String) -> bool:
	return _skill_mods.has("skill_"+id)


func add(stat: String) -> float:
	return _mods.get(stat, 0.0) + _skill_mods.get(stat,0.)


## 1 + the chips' bonuses for that stat (never below 0.05).
func mult(stat: String) -> float:
	return maxf(0.05, 1.0 + add(stat))


func chip_set(n: int, needed := 3) -> bool:
	return set_counts.get(n,0)>=needed


func _rebuild() -> void:
	_mods.clear()
	_copies.clear()
	_powers.clear()
	_counts.clear()
	for id in chips:
		_copies[id] = copies(id) + 1
	for id in _copies:
		var c := ChipDB.get_chip(id)
		var col: String = c.color
		_counts[col] = _counts.get(col, 0) + copies(id)
		if c.has("value"):
			_powers[id] = ChipDB.power(c, copies(id))
		for k in c.get("mods", {}):
			if col == "corrupted" and Gold.UNLOCK in gold and k in ["spread","move","max_health"] and id != "black_heart":
				continue
			_mods[k] = _mods.get(k, 0.0) + float(c.mods[k]) * copies(id)
	# Saved selections only contribute once the current loadout is confirmed.
	var old_sets := set_counts
	set_counts = Sets.progress(_copies)
	set_missing = {}
	for n in set_counts:
		if set_counts[n]==2:
			for id in Sets.ALL[n][1]:
				if not has(id): set_missing[id] = true
	if not chip_set(36): hunt_due = 0
	elif hunt_due==0: hunt_due = round_num+5
	_gear_color = ""
	_augment_points.clear()
	if loadout_done:
		_gear_color = EqDB.get_eq(equipment).get("color", "")
		for id in active_augments():
			var hue: String = AugDB.get_aug(id).get("color", "")
			if hue != "":
				_augment_points[hue] = _augment_points.get(hue, 0) + 1
	_tiers.clear()
	for col in Synergies.SYNERGIES:
		var t := _count_tier(col)
		_tiers[col] = t
		for lvl in t:
			var m: Dictionary = Synergies.SYNERGIES[col].mods[lvl]
			for k in m:
				_mods[k] = _mods.get(k, 0.0) + float(m[k])
	transcendent = prestige != "" and PrestigeDB.attuned(prestige,self)
	if training.active and prestige!="" and training.kit.transcend: transcendent = true
	if prestige != "":
		var bonuses: Dictionary = PrestigeDB.FORMS[prestige][5]
		for stat in bonuses:
			_mods[stat] = _mods.get(stat,0.) + PrestigeDB.bonus(prestige,stat,transcendent)
	chips_changed.emit()
	for n in set_counts:
		if chip_set(n) and old_sets.get(n,0)<3: set_completed.emit(n)


## How many chips of this colour you have.
func count(color: String) -> int:
	return _counts.get(color, 0)


func augment_points(color: String) -> int:
	return _augment_points.get(color, 0)


func equipment_points(color: String) -> int:
	return int(color == _gear_color and color != "")


func synergy_points(color: String) -> int:
	if color not in Synergies.SYNERGIES:
		return 0
	return count(color) + augment_points(color) + equipment_points(color)


## Synergy tier for a colour: 0 = none, 1 = Minor (3 points), 2 = Advanced (6), 3 = Major (9), 4 = Ascension (12).
func tier(color: String) -> int:
	return _tiers.get(color, 0)


func _count_tier(color: String) -> int:
	if training.active and training.kit.tiers.has(color): return training.kit.tiers[color]
	var n := synergy_points(color)
	var t := 0
	for need in Synergies.TIERS:
		if n >= need:
			t += 1
	return t


## Has this colour reached at least this tier? (1 = Minor ... 4 = Ascension)
func syn(color: String, level: int) -> bool:
	return tier(color) >= level


## Count playable combat only. Pickers pause the tree, and a selection
## that suspends only the player's movement processing also stops the clock.
func advance_combat_clock(delta: float, player: Node) -> void:
	if get_tree().paused or not is_instance_valid(player) or player.dead:
		return
	if player.can_process() and player.is_physics_processing():
		combat_seconds += delta


## Health is sampled at spawn and damage at attack time.
func enemy_health_mult() -> float:
	return Difficulty.health_mult(combat_seconds, drawback("black_market"))


func enemy_damage_mult() -> float:
	return Difficulty.damage_mult(combat_seconds, drawback("black_market"))


func wave_roster() -> Array:
	var wave := Difficulty.roster(round_num)
	if drawback("wanted"):
		# Reserve a spawn for the extra elite even on crowded maps.
		wave.push_front(Difficulty.elite_pool(round_num).pick_random())
	return wave


## High Roller draws two distinct rewards from the usual round chest.
## Extra choice bonuses expand that pool. Shops still use roll_chips directly.
func chest_offers(bonus := 0) -> Array:
	var offer := roll_chips((4 if has("black_market") else 3) + bonus)
	if drawback("high_roller"):
		offer.shuffle()
		return offer.slice(0, 2)
	return offer


## Distinct IDs within a draw. Earlier pickups can reappear until their limit.
func roll_chips(count: int) -> Array:
	var normal := []
	var corrupted := []
	for c in ChipDB.CHIPS:
		if not can_take(c.id):
			continue
		if c.color == "corrupted":
			corrupted.append(c.id)
		else:
			var tickets := FOCUS_WEIGHT if c.color==chip_focus else 1
			for ticket in tickets:
				normal.append(c.id)
	normal.shuffle()
	if chip_focus!="":
		# First ticket wins the ID's place in the draw. Collapse duplicates
		# before applying the usual preference for different colors.
		var order := {}
		for id in normal:
			order[id] = true
		normal = order.keys()
	corrupted.shuffle()
	# One extra chance per missing final piece, independent of color focus.
	# Move the winner forward within its pool without changing corruption odds.
	for pool in [normal,corrupted]:
		if not pool or not set_missing: continue
		var eligible: Array = pool.filter(func(id):return id in set_missing)
		if eligible and randf()<float(eligible.size())/(pool.size()+eligible.size()):
			var id: String = eligible.pick_random()
			pool.erase(id)
			if is_same(pool,corrupted): pool.push_back(id)
			else: pool.push_front(id)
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
