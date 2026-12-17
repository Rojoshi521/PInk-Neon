extends RefCounted
## Microchip definitions and the scaling used for both gameplay and card text.
##
## Each chip: id, colour, name, what it says on the card, and "mods" - numbers it adds to the
## player's stats. Special effects use Run.power(id), e.g. Run.power("vampire").
##
## Stat names used in mods (all add up; 0.10 = +10%):
##   dmg fire_rate spread reload mag crit crit_dmg                 (guns)
##   move dash_dist dash_cd dash_charges                           (movement)
##   ability_cd equip_cd ability_dmg ability_area ability_dur ability_range
##   max_shield shield_regen dmg_taken armor proj_taken expl_taken
##   light_res exposure_gain light_debuff_time
##   max_health heal_recv buff_time

const COLORS := {
	"pink": Color(1.0, 0.3, 0.75), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.15),
	"purple": Color(0.75, 0.4, 1.0), "blue": Color(0.3, 0.7, 1.0), "green": Color(0.35, 1.0, 0.4),
	"corrupted": Color.BLACK,
}
const GROUP_NAMES := {
	"pink": "LIGHT & NEURAL", "red": "WEAPONS & OFFENSE", "orange": "MOVEMENT & AGILITY",
	"purple": "ABILITIES & COOLDOWNS", "blue": "SHIELDS & DEFENSE", "green": "HEALTH & RECOVERY",
	"corrupted": "CORRUPTED",
}

# Black shells need contrasting lettering on the dark train displays.
static func ink(hue: String) -> Color:
	return Color("cbd1da") if hue == "corrupted" else COLORS[hue]


# {n} displays the total at the chosen copy count. Special effects use the
# first copy's value plus a step per extra copy (defaults to the same value).
const DEFINITIONS := [
	# ---------------------------------------------------------------- pink: light & neural
	{"id": "lightborn", "color": "pink", "name": "LIGHTBORN", "desc": "Increases overall light resistance by {n}%.", "mods": {"light_res": 0.10}},
	{"id": "saturation_dampener", "color": "pink", "name": "SATURATION DAMPENER", "desc": "Reduces light exposure gain by {n}%.", "mods": {"exposure_gain": -0.15}},
	{"id": "blackout", "color": "pink", "name": "BLACKOUT", "desc": "Destroying a light disables nearby emitters for {n}s.", "value": 8, "mods": {}},
	{"id": "photosynthesis", "color": "pink", "name": "PHOTOSYNTHESIS", "desc": "Regenerate {n} HP per second in light.", "value": 3, "mods": {}},
	{"id": "photonic_charge", "color": "pink", "name": "PHOTONIC CHARGE", "desc": "Light exposure speeds up cooldown recovery by up to {n}%.", "value": 0.6, "mods": {}},
	{"id": "darkwalker", "color": "pink", "name": "DARKWALKER", "desc": "Deal {n}% more damage outside illuminated areas.", "value": 0.15, "mods": {}},
	{"id": "nightcrawler", "color": "pink", "name": "NIGHTCRAWLER", "desc": "Move {n}% faster while in darkness.", "value": 0.12, "mods": {}},
	{"id": "passive_1", "color": "pink", "name": "PASSIVE 1+", "desc": "Upgrades your character's first passive.", "mods": {}},
	{"id": "passive_2", "color": "pink", "name": "PASSIVE 2+", "desc": "Upgrades your character's second passive.", "mods": {}},
	{"id": "passive_3", "color": "pink", "name": "PASSIVE 3+", "desc": "Upgrades your character's third passive.", "mods": {}},
	# ---------------------------------------------------------------- red: weapons & offense
	{"id": "marksman", "color": "red", "name": "MARKSMAN", "desc": "Reduces bullet spread by {n}%.", "mods": {"spread": -0.15}},
	{"id": "trigger_finger", "color": "red", "name": "TRIGGER FINGER", "desc": "Increases fire rate by {n}%.", "mods": {"fire_rate": 0.10}},
	{"id": "gunsmith", "color": "red", "name": "GUNSMITH", "desc": "Increases weapon damage by {n}%.", "mods": {"dmg": 0.10}},
	{"id": "quickloader", "color": "red", "name": "QUICKLOADER", "desc": "Increases reload speed by {n}%.", "mods": {"reload": 0.15}},
	{"id": "extended_magazine", "color": "red", "name": "EXTENDED MAGAZINE", "desc": "Increases magazine capacity by {n}%.", "mods": {"mag": 0.20}},
	{"id": "ricochet", "color": "red", "name": "RICOCHET", "desc": "{n}% chance for bullets to ricochet to another enemy.", "value": 0.15, "mods": {}},
	{"id": "first_impression", "color": "red", "name": "FIRST IMPRESSION", "desc": "The first shot in a magazine deals {n}% extra damage.", "value": 0.5, "mods": {}},
	{"id": "double_tap", "color": "red", "name": "DOUBLE TAP", "desc": "{n}% chance to fire one additional projectile.", "value": 0.05, "mods": {}},
	{"id": "momentum", "color": "red", "name": "MOMENTUM", "desc": "Each kill adds {n}% weapon damage for 6s. Up to 5 kills.", "value": 0.06, "mods": {}},
	{"id": "chain_reaction", "color": "red", "name": "CHAIN REACTION", "desc": "Kills have a 25% chance to explode for {n} damage.", "value": 35, "mods": {}},
	# ---------------------------------------------------------------- orange: movement & agility
	{"id": "dash", "color": "orange", "name": "DASH", "desc": "Increases dash distance by {n}%.", "mods": {"dash_dist": 0.20}},
	{"id": "runner", "color": "orange", "name": "RUNNER", "desc": "Increases movement speed by {n}%.", "mods": {"move": 0.10}},
	{"id": "slipstream", "color": "orange", "name": "SLIPSTREAM", "desc": "Reduces dash cooldown by {n}%.", "mods": {"dash_cd": -0.15}},
	{"id": "double_step", "color": "orange", "name": "DOUBLE STEP", "desc": "Increases dash capacity by {n}.", "mods": {"dash_charges": 1}},
	{"id": "momentum_drive", "color": "orange", "name": "MOMENTUM DRIVE", "desc": "Keep moving for 5s to gain up to {n}% movement speed.", "value": 0.2, "mods": {}},
	{"id": "retreat", "color": "orange", "name": "RETREAT", "desc": "Move {n}% faster when retreating from nearby enemies.", "value": 0.15, "mods": {}},
	{"id": "strafe", "color": "orange", "name": "STRAFE", "desc": "Firing slows you by {n}%. Aiming slows you by {aim}%.", "value": 0.05, "step": -0.0125, "mods": {}},
	{"id": "combat_roll", "color": "orange", "name": "COMBAT ROLL", "desc": "Dashing reloads {n}% of your magazine.", "value": 0.3, "step": 0.15, "mods": {}},
	{"id": "impact_dash", "color": "orange", "name": "IMPACT DASH", "desc": "Deal {n} base damage to enemies you dash through.", "value": 25, "mods": {}},
	{"id": "kinetic_recovery", "color": "orange", "name": "KINETIC RECOVERY", "desc": "{n}% chance to restore one dash charge per kill.", "value": 0.35, "mods": {}},
	# ---------------------------------------------------------------- purple: abilities & cooldowns
	{"id": "overclock", "color": "purple", "name": "OVERCLOCK", "desc": "Reduces combat ability cooldowns by {n}%.", "mods": {"ability_cd": -0.10}},
	{"id": "amplifier", "color": "purple", "name": "AMPLIFIER", "desc": "Increases ability damage by {n}%.", "mods": {"ability_dmg": 0.15}},
	{"id": "expansion", "color": "purple", "name": "EXPANSION", "desc": "Increases ability area of effect by {n}%.", "mods": {"ability_area": 0.15}},
	{"id": "persistence", "color": "purple", "name": "PERSISTENCE", "desc": "Increases ability duration by {n}%.", "mods": {"ability_dur": 0.20}},
	{"id": "extension", "color": "purple", "name": "EXTENSION", "desc": "Increases ability range by {n}%.", "mods": {"ability_range": 0.20}},
	{"id": "capacitor", "color": "purple", "name": "CAPACITOR", "desc": "Grants an additional charge to one selected ability.", "mods": {}},
	{"id": "technician", "color": "purple", "name": "TECHNICIAN", "desc": "Reduces equipment ability cooldown by {n}%.", "mods": {"equip_cd": -0.15}},
	{"id": "feedback_loop", "color": "purple", "name": "FEEDBACK LOOP", "desc": "Critical hits reduce cooldowns by {n}s.", "value": 0.2, "mods": {}},
	{"id": "temporal_shift", "color": "purple", "name": "TEMPORAL SHIFT", "desc": "Cooldowns recover {n}% faster while standing still.", "value": 0.4, "mods": {}},
	{"id": "neural_fusion", "color": "purple", "name": "NEURAL FUSION", "desc": "Use all equipped augments (at least 2) within {n}s to restore a random charge.", "value": 8, "step": 2, "mods": {}},
	# ---------------------------------------------------------------- blue: shields & defense
	{"id": "barrier", "color": "blue", "name": "BARRIER", "desc": "Increases maximum shield capacity by {n}%.", "mods": {"max_shield": 0.20}},
	{"id": "recharge", "color": "blue", "name": "RECHARGE", "desc": "Increases shield regeneration speed by {n}%.", "mods": {"shield_regen": 0.15}},
	{"id": "second_skin", "color": "blue", "name": "SECOND SKIN", "desc": "Once per round, falling below 30% HP grants {n} shield for 8s.", "value": 40, "mods": {}},
	{"id": "static_shield", "color": "blue", "name": "STATIC SHIELD", "desc": "Restore {n} shield per second while standing still.", "value": 8, "mods": {}},
	{"id": "jumpstart", "color": "blue", "name": "JUMPSTART", "desc": "Shield recharge starts {n}s sooner.", "value": 1, "step": 0.5, "mods": {}},
	{"id": "cold_storage", "color": "blue", "name": "COLD STORAGE", "desc": "Stay at full shield for 5s to bank up to {n} extra shield.", "value": 15, "mods": {}},
	{"id": "exit_plan", "color": "blue", "name": "EXIT PLAN", "desc": "A shield break refunds one dash charge. {n}s cooldown.", "value": 8, "step": -1, "mods": {}},
	{"id": "full_circuit", "color": "blue", "name": "FULL CIRCUIT", "desc": "A full shield refill clears enemy projectiles within {n} units. 8s cooldown.", "value": 260, "step": 65, "mods": {}},
	{"id": "afterglow", "color": "blue", "name": "AFTERGLOW", "desc": "Leaving light grants {n} extra shield for 5s. 8s cooldown.", "value": 15, "mods": {}},
	{"id": "circuit_breaker", "color": "blue", "name": "CIRCUIT BREAKER", "desc": "Block excess damage on shield break. Rearm at {n}% shield.", "value": 1, "step": -0.1, "mods": {}},
	# ---------------------------------------------------------------- green: health & recovery
	{"id": "vitality", "color": "green", "name": "VITALITY", "desc": "Increases maximum health by {n}%.", "mods": {"max_health": 0.10}},
	{"id": "regenerator", "color": "green", "name": "REGENERATOR", "desc": "Regenerate {n} HP per second.", "value": 1.5, "mods": {}},
	{"id": "vampire", "color": "green", "name": "VAMPIRE", "desc": "Heal {n} HP per kill.", "value": 8, "mods": {}},
	{"id": "metabolism", "color": "green", "name": "METABOLISM", "desc": "Temporary pickup buffs last {n}% longer.", "mods": {"buff_time": 0.30}},
	{"id": "transfusion", "color": "green", "name": "TRANSFUSION", "desc": "Critical hits have a 25% chance to restore {n} HP.", "value": 4, "mods": {}},
	{"id": "harvest", "color": "green", "name": "HARVEST", "desc": "Each elite kill adds {n} max HP for this run, up to +{cap} HP.", "value": 10, "mods": {}},
	{"id": "parasite", "color": "green", "name": "PARASITE", "desc": "Heal for {n}% of damage dealt to marked enemies.", "value": 0.08, "mods": {}},
	{"id": "pacemaker", "color": "green", "name": "PACEMAKER", "desc": "After 6s without taking damage, regenerate {n} HP per second.", "value": 8, "mods": {}},
	{"id": "symbiosis", "color": "green", "name": "SYMBIOSIS", "desc": "Heal {n} HP per 10 shield points restored.", "value": 2, "mods": {}},
	{"id": "stem_cells", "color": "green", "name": "STEM CELLS", "desc": "Using an augment heals {n}% of max HP. 5s cooldown.", "value": 0.03, "mods": {}},
	# ---------------------------------------------------------------- corrupted: high risk / high reward
	{"id": "glass_cannon", "color": "corrupted", "name": "GLASS CANNON", "desc": "+50% weapon damage", "bad": "-30% maximum health", "mods": {"dmg": 0.50, "max_health": -0.30}},
	{"id": "berserker", "color": "corrupted", "name": "BERSERKER", "desc": "+40% fire rate", "bad": "+30% bullet spread", "mods": {"fire_rate": 0.40, "spread": 0.30}},
	{"id": "heavy_metal", "color": "corrupted", "name": "HEAVY METAL", "desc": "+60% shield capacity", "bad": "-15% movement speed", "mods": {"max_shield": 0.60, "move": -0.15}},
	{"id": "black_market", "color": "corrupted", "name": "BLACK MARKET", "desc": "Additional microchip choice in each round chest", "bad": "Enemies are stronger", "mods": {}},
	{"id": "addiction", "color": "corrupted", "name": "ADDICTION", "desc": "Temporary buffs last twice as long", "bad": "Debuff when buffs expire", "mods": {"buff_time": 1.0}},
	{"id": "system_failure", "color": "corrupted", "name": "SYSTEM FAILURE", "desc": "+25% to all offensive statistics", "bad": "Shields are disabled", "mods": {"dmg": 0.25, "fire_rate": 0.25, "crit": 0.05, "crit_dmg": 0.25, "ability_dmg": 0.25}},
	{"id": "high_roller", "color": "corrupted", "name": "HIGH ROLLER", "desc": "Get two chips per round chest.", "bad": "Both are chosen at random.", "mods": {}},
	{"id": "power_trip", "color": "corrupted", "name": "POWER TRIP", "desc": "Equipment recharges 75% faster.", "bad": "The fourth augment slot is disabled.", "mods": {}},
	{"id": "black_heart", "color": "corrupted", "name": "BLACK HEART", "desc": "+75% maximum health.", "bad": "All healing is 50% less effective.", "mods": {"max_health": 0.75}},
	{"id": "wanted", "color": "corrupted", "name": "WANTED", "desc": "Elites drop 15 extra Scrap each.", "bad": "One extra elite joins each wave.", "mods": {}},
]


static var _by_id := {}
static var CHIPS := _build_catalog()


static func _build_catalog() -> Array:
	var rows := []
	for definition in DEFINITIONS:
		var chip: Dictionary = definition.duplicate()
		chip.template = chip.desc
		chip.desc = description(chip, 1)
		_by_id[chip.id] = chip
		rows.append(chip)
	return rows


static func get_chip(id: String) -> Dictionary:
	return _by_id.get(id, {})


static func power(chip: Dictionary, n: int) -> float:
	if n <= 0:
		return 0.0
	if chip.id == "kinetic_recovery":
		# Independent chances, at most one dash refund per elimination.
		return 1.0 - pow(1.0 - chip.value, n)
	return chip.value + (n - 1) * chip.get("step", chip.value)


static func harvest_cap(n: int) -> int:
	return 100 + 20 * (n - 1) if n > 0 else 0


static func description(chip: Dictionary, n: int) -> String:
	var template: String = chip.template
	if chip.id == "harvest":
		template = template.replace("{cap}", str(harvest_cap(n)))
	if not "{n}" in template:
		return chip.desc
	var value: float
	if chip.has("value"):
		value = power(chip, n)
	else:
		value = absf(chip.mods.values()[0]) * n
	if "{n}%" in template:
		value *= 100.0
	if chip.id == "strafe":
		if is_zero_approx(value):
			return "Aim and fire without slowing down."
		template = template.replace("{aim}", String.num(3.0 * value, 2).trim_suffix(".0"))
	return template.replace("{n}", String.num(value, 2).trim_suffix(".0"))
