extends RefCounted
## Every microchip in the game. A chest offers 3 of these; you keep the one you pick for the
## rest of the run.
##
## Each chip: id, colour, name, what it says on the card, and "mods" - numbers it adds to the
## player's stats (see Run.stat()). Chips with a special effect (not just a number) are checked
## by id in the code that does it, e.g. Run.has("vampire") in the player script.
##
## Stat names used in mods (all add up; 0.10 = +10%):
##   dmg fire_rate spread reload mag crit crit_dmg recoil          (guns)
##   move dash_dist dash_cd dash_charges dash_iframe climb          (movement)
##   ability_cd equip_cd ability_dmg ability_area ability_dur ability_range
##   max_shield shield_regen dmg_taken armor proj_taken expl_taken hazard_taken bleed_taken poison_taken
##   light_res res_red res_orange res_purple res_blue res_green res_pink exposure_gain light_debuff_time
##   max_health heal drop buff_time

const COLORS := {
	"pink": Color(1.0, 0.3, 0.75), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.15),
	"purple": Color(0.75, 0.4, 1.0), "blue": Color(0.3, 0.7, 1.0), "green": Color(0.35, 1.0, 0.4),
	"corrupted": Color(1.0, 0.15, 0.25),
}
const GROUP_NAMES := {
	"pink": "LIGHT & NEURAL", "red": "WEAPONS & OFFENSE", "orange": "MOVEMENT & AGILITY",
	"purple": "ABILITIES & COOLDOWNS", "blue": "SHIELDS & DEFENSE", "green": "HEALTH & RECOVERY",
	"corrupted": "CORRUPTED",
}

const CHIPS := [
	# ---------------------------------------------------------------- pink: light & neural
	{"id": "lightborn", "color": "pink", "name": "LIGHTBORN", "desc": "Increases overall light resistance by 10%.", "mods": {"light_res": 0.10}},
	{"id": "saturation_dampener", "color": "pink", "name": "SATURATION DAMPENER", "desc": "Reduces light exposure gain by 15%.", "mods": {"exposure_gain": -0.15}},
	{"id": "photophobic", "color": "pink", "name": "PHOTOPHOBIC", "desc": "Negative light effects expire 20% faster.", "mods": {"light_debuff_time": -0.20}},
	{"id": "red_filter", "color": "pink", "name": "RED FILTER", "desc": "Increases resistance to red light effects.", "mods": {"res_red": 0.35}},
	{"id": "orange_filter", "color": "pink", "name": "ORANGE FILTER", "desc": "Increases resistance to orange light effects.", "mods": {"res_orange": 0.35}},
	{"id": "purple_filter", "color": "pink", "name": "PURPLE FILTER", "desc": "Increases resistance to purple light effects.", "mods": {"res_purple": 0.35}},
	{"id": "blue_filter", "color": "pink", "name": "BLUE FILTER", "desc": "Increases resistance to blue light effects.", "mods": {"res_blue": 0.35}},
	{"id": "green_filter", "color": "pink", "name": "GREEN FILTER", "desc": "Increases resistance to green light effects.", "mods": {"res_green": 0.35}},
	{"id": "pink_filter", "color": "pink", "name": "PINK FILTER", "desc": "Increases resistance to pink light effects.", "mods": {"res_pink": 0.35}},
	{"id": "blackout", "color": "pink", "name": "BLACKOUT", "desc": "Destroying a light emitter disables nearby emitters briefly.", "mods": {}},
	{"id": "photosynthesis", "color": "pink", "name": "PHOTOSYNTHESIS", "desc": "Slowly regenerate health while exposed to light.", "mods": {}},
	{"id": "refraction", "color": "pink", "name": "REFRACTION", "desc": "Light exposure grants temporary damage resistance.", "mods": {}},
	{"id": "photonic_charge", "color": "pink", "name": "PHOTONIC CHARGE", "desc": "Light exposure accelerates ability cooldowns.", "mods": {}},
	{"id": "spectrum_leech", "color": "pink", "name": "SPECTRUM LEECH", "desc": "Destroying emitters grants temporary shields.", "mods": {}},
	{"id": "darkwalker", "color": "pink", "name": "DARKWALKER", "desc": "Increases damage while outside illuminated areas.", "mods": {}},
	{"id": "nightcrawler", "color": "pink", "name": "NIGHTCRAWLER", "desc": "Increases movement speed while in darkness.", "mods": {}},
	{"id": "colorblind", "color": "pink", "name": "COLORBLIND", "desc": "Chance to ignore negative light effects entirely.", "mods": {}},
	{"id": "inversion", "color": "pink", "name": "INVERSION", "desc": "Converts a portion of harmful light into beneficial effects.", "mods": {}},
	{"id": "prism", "color": "pink", "name": "PRISM", "desc": "Increases damage against illuminated enemies.", "mods": {}},
	{"id": "sovereign", "color": "pink", "name": "SOVEREIGN", "desc": "Allows you to temporarily change a nearby light emitter's color. (T)", "mods": {}},
	# ---------------------------------------------------------------- red: weapons & offense
	{"id": "marksman", "color": "red", "name": "MARKSMAN", "desc": "Reduces bullet spread by 15%.", "mods": {"spread": -0.15}},
	{"id": "trigger_finger", "color": "red", "name": "TRIGGER FINGER", "desc": "Increases fire rate by 10%.", "mods": {"fire_rate": 0.10}},
	{"id": "gunsmith", "color": "red", "name": "GUNSMITH", "desc": "Increases weapon damage by 10%.", "mods": {"dmg": 0.10}},
	{"id": "quickloader", "color": "red", "name": "QUICKLOADER", "desc": "Increases reload speed by 15%.", "mods": {"reload": 0.15}},
	{"id": "extended_magazine", "color": "red", "name": "EXTENDED MAGAZINE", "desc": "Increases magazine capacity by 20%.", "mods": {"mag": 0.20}},
	{"id": "deadeye", "color": "red", "name": "DEADEYE", "desc": "Increases critical hit chance by 5%.", "mods": {"crit": 0.05}},
	{"id": "executioner", "color": "red", "name": "EXECUTIONER", "desc": "Deals 25% more damage to enemies below 20% health.", "mods": {}},
	{"id": "hollow_point", "color": "red", "name": "HOLLOW POINT", "desc": "Increases critical hit damage by 25%.", "mods": {"crit_dmg": 0.25}},
	{"id": "penetrator", "color": "red", "name": "PENETRATOR", "desc": "Bullets penetrate one additional enemy.", "mods": {}},
	{"id": "ricochet", "color": "red", "name": "RICOCHET", "desc": "15% chance for bullets to ricochet to another enemy.", "mods": {}},
	{"id": "longshot", "color": "red", "name": "LONGSHOT", "desc": "Deals increased damage to distant enemies.", "mods": {}},
	{"id": "point_blank", "color": "red", "name": "POINT BLANK", "desc": "Deals 20% more damage to nearby enemies.", "mods": {}},
	{"id": "suppression", "color": "red", "name": "SUPPRESSION", "desc": "Repeated hits gradually slow enemies.", "mods": {}},
	{"id": "first_impression", "color": "red", "name": "FIRST IMPRESSION", "desc": "First shot in a magazine deals 50% additional damage.", "mods": {}},
	{"id": "last_word", "color": "red", "name": "LAST WORD", "desc": "Final bullet in a magazine deals double damage.", "mods": {}},
	{"id": "recoil_dampener", "color": "red", "name": "RECOIL DAMPENER", "desc": "Reduces weapon recoil by 20%.", "mods": {"recoil": -0.20}},
	{"id": "double_tap", "color": "red", "name": "DOUBLE TAP", "desc": "5% chance to fire an additional projectile.", "mods": {}},
	{"id": "shatterpoint", "color": "red", "name": "SHATTERPOINT", "desc": "Deals 25% more damage to enemy shields and armor.", "mods": {}},
	{"id": "momentum", "color": "red", "name": "MOMENTUM", "desc": "Each elimination increases weapon damage temporarily.", "mods": {}},
	{"id": "chain_reaction", "color": "red", "name": "CHAIN REACTION", "desc": "Eliminated enemies have a chance to explode, damaging nearby enemies.", "mods": {}},
	# ---------------------------------------------------------------- orange: movement & agility
	{"id": "dash", "color": "orange", "name": "DASH", "desc": "Increases dash distance by 20%.", "mods": {"dash_dist": 0.20}},
	{"id": "runner", "color": "orange", "name": "RUNNER", "desc": "Increases movement speed by 10%.", "mods": {"move": 0.10}},
	{"id": "slipstream", "color": "orange", "name": "SLIPSTREAM", "desc": "Reduces dash cooldown by 15%.", "mods": {"dash_cd": -0.15}},
	{"id": "double_step", "color": "orange", "name": "DOUBLE STEP", "desc": "Grants one additional dash charge.", "mods": {"dash_charges": 1}},
	{"id": "ghost_step", "color": "orange", "name": "GHOST STEP", "desc": "Allows you to dash through enemies.", "mods": {}},
	{"id": "evasive", "color": "orange", "name": "EVASIVE", "desc": "Extends invulnerability during a dash.", "mods": {"dash_iframe": 0.15}},
	{"id": "parkour", "color": "orange", "name": "PARKOUR", "desc": "Increases vaulting and climbing speed by 30%.", "mods": {"climb": 0.30}},
	{"id": "momentum_drive", "color": "orange", "name": "MOMENTUM DRIVE", "desc": "Movement speed increases while continuously moving.", "mods": {}},
	{"id": "adrenaline", "color": "orange", "name": "ADRENALINE", "desc": "Increases movement speed when health is below 30%.", "mods": {}},
	{"id": "pursuit", "color": "orange", "name": "PURSUIT", "desc": "Move faster toward wounded enemies.", "mods": {}},
	{"id": "retreat", "color": "orange", "name": "RETREAT", "desc": "Move faster when retreating from nearby enemies.", "mods": {}},
	{"id": "strafe", "color": "orange", "name": "STRAFE", "desc": "Reduces the movement penalty while firing.", "mods": {}},
	{"id": "combat_roll", "color": "orange", "name": "COMBAT ROLL", "desc": "Automatically reloads a portion of your magazine when dashing.", "mods": {}},
	{"id": "afterimage", "color": "orange", "name": "AFTERIMAGE", "desc": "Leaves a temporary decoy behind after dashing.", "mods": {}},
	{"id": "impact_dash", "color": "orange", "name": "IMPACT DASH", "desc": "Dashing through enemies damages them.", "mods": {}},
	{"id": "shockwave", "color": "orange", "name": "SHOCKWAVE", "desc": "Landing after a vault or drop staggers nearby enemies.", "mods": {}},
	{"id": "featherweight", "color": "orange", "name": "FEATHERWEIGHT", "desc": "Reduces the movement penalty from heavy weapons.", "mods": {}},
	{"id": "surefooted", "color": "orange", "name": "SUREFOOTED", "desc": "Reduces the strength of enemy slowing effects.", "mods": {}},
	{"id": "kinetic_recovery", "color": "orange", "name": "KINETIC RECOVERY", "desc": "Eliminations have a chance to restore a dash charge.", "mods": {}},
	{"id": "phantom", "color": "orange", "name": "PHANTOM", "desc": "Briefly become invisible to enemies after a dash.", "mods": {}},
	# ---------------------------------------------------------------- purple: abilities & cooldowns
	{"id": "overclock", "color": "purple", "name": "OVERCLOCK", "desc": "Reduces combat ability cooldowns by 10%.", "mods": {"ability_cd": -0.10}},
	{"id": "amplifier", "color": "purple", "name": "AMPLIFIER", "desc": "Increases ability damage by 15%.", "mods": {"ability_dmg": 0.15}},
	{"id": "expansion", "color": "purple", "name": "EXPANSION", "desc": "Increases ability area of effect by 15%.", "mods": {"ability_area": 0.15}},
	{"id": "persistence", "color": "purple", "name": "PERSISTENCE", "desc": "Increases ability duration by 20%.", "mods": {"ability_dur": 0.20}},
	{"id": "extension", "color": "purple", "name": "EXTENSION", "desc": "Increases ability range by 20%.", "mods": {"ability_range": 0.20}},
	{"id": "reboot", "color": "purple", "name": "REBOOT", "desc": "Eliminations reduce active cooldowns by 0.5s.", "mods": {}},
	{"id": "echo", "color": "purple", "name": "ECHO", "desc": "Abilities have a 5% chance to activate twice.", "mods": {}},
	{"id": "synchronizer", "color": "purple", "name": "SYNCHRONIZER", "desc": "Activating an ability reduces other ability cooldowns.", "mods": {}},
	{"id": "capacitor", "color": "purple", "name": "CAPACITOR", "desc": "Grants an additional charge to one selected ability.", "mods": {}},
	{"id": "hot_start", "color": "purple", "name": "HOT START", "desc": "All abilities begin each round fully charged.", "mods": {}},
	{"id": "desperation", "color": "purple", "name": "DESPERATION", "desc": "Cooldowns recover faster below 25% health.", "mods": {}},
	{"id": "technician", "color": "purple", "name": "TECHNICIAN", "desc": "Reduces equipment ability cooldown by 15%.", "mods": {"equip_cd": -0.15}},
	{"id": "feedback_loop", "color": "purple", "name": "FEEDBACK LOOP", "desc": "Critical hits accelerate ability cooldown recovery.", "mods": {}},
	{"id": "overcharge", "color": "purple", "name": "OVERCHARGE", "desc": "Abilities deal additional damage at full health.", "mods": {}},
	{"id": "disruptor", "color": "purple", "name": "DISRUPTOR", "desc": "Ability hits weaken enemy defenses temporarily.", "mods": {}},
	{"id": "catalyst", "color": "purple", "name": "CATALYST", "desc": "Enemies eliminated by abilities explode with energy.", "mods": {}},
	{"id": "temporal_shift", "color": "purple", "name": "TEMPORAL SHIFT", "desc": "Ability cooldowns recover faster while standing still.", "mods": {}},
	{"id": "residual_energy", "color": "purple", "name": "RESIDUAL ENERGY", "desc": "Abilities leave behind a temporary damaging field.", "mods": {}},
	{"id": "reversal", "color": "purple", "name": "REVERSAL", "desc": "Taking damage has a chance to reset an ability cooldown.", "mods": {}},
	{"id": "neural_fusion", "color": "purple", "name": "NEURAL FUSION", "desc": "Using all four combat abilities in a short period restores one.", "mods": {}},
	# ---------------------------------------------------------------- blue: shields & defense
	{"id": "barrier", "color": "blue", "name": "BARRIER", "desc": "Increases maximum shield capacity by 20%.", "mods": {"max_shield": 0.20}},
	{"id": "recharge", "color": "blue", "name": "RECHARGE", "desc": "Increases shield regeneration speed by 15%.", "mods": {"shield_regen": 0.15}},
	{"id": "insulator", "color": "blue", "name": "INSULATOR", "desc": "Reduces incoming damage by 5%.", "mods": {"dmg_taken": -0.05}},
	{"id": "plating", "color": "blue", "name": "PLATING", "desc": "Increases physical armor.", "mods": {"armor": 15}},
	{"id": "ballistic_mesh", "color": "blue", "name": "BALLISTIC MESH", "desc": "Reduces damage from enemy projectiles by 10%.", "mods": {"proj_taken": -0.10}},
	{"id": "blast_guard", "color": "blue", "name": "BLAST GUARD", "desc": "Reduces explosive damage by 20%.", "mods": {"expl_taken": -0.20}},
	{"id": "deflector", "color": "blue", "name": "DEFLECTOR", "desc": "Small chance to deflect incoming projectiles.", "mods": {}},
	{"id": "reactive_armor", "color": "blue", "name": "REACTIVE ARMOR", "desc": "Gain temporary damage resistance after being hit.", "mods": {}},
	{"id": "second_skin", "color": "blue", "name": "SECOND SKIN", "desc": "Gain a temporary shield when health falls below 30%.", "mods": {}},
	{"id": "kinetic_shield", "color": "blue", "name": "KINETIC SHIELD", "desc": "Generate shield energy while moving.", "mods": {}},
	{"id": "static_shield", "color": "blue", "name": "STATIC SHIELD", "desc": "Generate shield energy while standing still.", "mods": {}},
	{"id": "retaliation", "color": "blue", "name": "RETALIATION", "desc": "Return a portion of received damage to attackers.", "mods": {}},
	{"id": "shield_burst", "color": "blue", "name": "SHIELD BURST", "desc": "When the shield breaks, release a damaging shockwave.", "mods": {}},
	{"id": "emergency_protocol", "color": "blue", "name": "EMERGENCY PROTOCOL", "desc": "Negates the first incoming hit of each round.", "mods": {}},
	{"id": "fortification", "color": "blue", "name": "FORTIFICATION", "desc": "Gain additional armor while crouching.", "mods": {}},
	{"id": "juggernaut", "color": "blue", "name": "JUGGERNAUT", "desc": "Reduces staggering and knockback.", "mods": {}},
	{"id": "absorption", "color": "blue", "name": "ABSORPTION", "desc": "Absorbed projectile damage restores ability cooldowns.", "mods": {}},
	{"id": "guardian", "color": "blue", "name": "GUARDIAN", "desc": "Elite enemy eliminations fully restore shields.", "mods": {}},
	{"id": "last_stand", "color": "blue", "name": "LAST STAND", "desc": "Become briefly invulnerable when receiving fatal damage.", "mods": {}},
	{"id": "hardlight", "color": "blue", "name": "HARDLIGHT", "desc": "Excess shield capacity temporarily converts to armor.", "mods": {}},
	# ---------------------------------------------------------------- green: health & recovery
	{"id": "vitality", "color": "green", "name": "VITALITY", "desc": "Increases maximum health by 10%.", "mods": {"max_health": 0.10}},
	{"id": "regenerator", "color": "green", "name": "REGENERATOR", "desc": "Slowly regenerate health over time.", "mods": {}},
	{"id": "medic", "color": "green", "name": "MEDIC", "desc": "Health packs restore 20% more health.", "mods": {"heal": 0.20}},
	{"id": "scavenger", "color": "green", "name": "SCAVENGER", "desc": "Enemies have an increased chance to drop health packs.", "mods": {"drop": 0.15}},
	{"id": "vampire", "color": "green", "name": "VAMPIRE", "desc": "Eliminations restore a small amount of health.", "mods": {}},
	{"id": "lifeline", "color": "green", "name": "LIFELINE", "desc": "Health regeneration increases below 25% health.", "mods": {}},
	{"id": "resuscitation", "color": "green", "name": "RESUSCITATION", "desc": "Revives you once per run with 25% health.", "mods": {}},
	{"id": "coagulation", "color": "green", "name": "COAGULATION", "desc": "Reduces bleeding damage and duration.", "mods": {"bleed_taken": -0.5}},
	{"id": "detox", "color": "green", "name": "DETOX", "desc": "Reduces poison damage and duration.", "mods": {"poison_taken": -0.5}},
	{"id": "metabolism", "color": "green", "name": "METABOLISM", "desc": "Increases the duration of temporary pickup buffs.", "mods": {"buff_time": 0.30}},
	{"id": "recovery", "color": "green", "name": "RECOVERY", "desc": "Restores 5% maximum health at the end of each round.", "mods": {}},
	{"id": "endurance", "color": "green", "name": "ENDURANCE", "desc": "Reduces damage from environmental hazards.", "mods": {"hazard_taken": -0.35}},
	{"id": "reclamation", "color": "green", "name": "RECLAMATION", "desc": "Recover a portion of recently lost health by damaging enemies.", "mods": {}},
	{"id": "transfusion", "color": "green", "name": "TRANSFUSION", "desc": "Critical hits have a chance to restore health.", "mods": {}},
	{"id": "harvest", "color": "green", "name": "HARVEST", "desc": "Elite enemy eliminations permanently increase max health.", "mods": {}},
	{"id": "preservation", "color": "green", "name": "PRESERVATION", "desc": "Excess healing converts into temporary additional health.", "mods": {}},
	{"id": "triage", "color": "green", "name": "TRIAGE", "desc": "Health packs are more effective when health is low.", "mods": {}},
	{"id": "parasite", "color": "green", "name": "PARASITE", "desc": "Damage dealt to marked enemies restores health.", "mods": {}},
	{"id": "adaptation", "color": "green", "name": "ADAPTATION", "desc": "Repeated exposure to a damage type grants resistance.", "mods": {}},
	{"id": "pacemaker", "color": "green", "name": "PACEMAKER", "desc": "After avoiding damage for several seconds, regenerate rapidly.", "mods": {}},
	# ---------------------------------------------------------------- corrupted: high risk / high reward
	{"id": "glass_cannon", "color": "corrupted", "name": "GLASS CANNON", "desc": "+50% weapon damage", "bad": "-30% maximum health", "mods": {"dmg": 0.50, "max_health": -0.30}},
	{"id": "berserker", "color": "corrupted", "name": "BERSERKER", "desc": "+40% fire rate", "bad": "+30% bullet spread", "mods": {"fire_rate": 0.40, "spread": 0.30}},
	{"id": "heavy_metal", "color": "corrupted", "name": "HEAVY METAL", "desc": "+60% shield capacity", "bad": "-15% movement speed", "mods": {"max_shield": 0.60, "move": -0.15}},
	{"id": "accelerant", "color": "corrupted", "name": "ACCELERANT", "desc": "+35% movement speed", "bad": "-20% weapon damage", "mods": {"move": 0.35, "dmg": -0.20}},
	{"id": "tunnel_vision", "color": "corrupted", "name": "TUNNEL VISION", "desc": "+40% critical damage", "bad": "-25% ability range", "mods": {"crit_dmg": 0.40, "ability_range": -0.25}},
	{"id": "neural_burn", "color": "corrupted", "name": "NEURAL BURN", "desc": "-40% ability cooldowns", "bad": "Abilities consume health", "mods": {"ability_cd": -0.40}},
	{"id": "blood_money", "color": "corrupted", "name": "BLOOD MONEY", "desc": "Eliminations restore health", "bad": "Health packs become ineffective", "mods": {}},
	{"id": "immovable", "color": "corrupted", "name": "IMMOVABLE", "desc": "+50% damage resistance while stationary", "bad": "-20% dash distance", "mods": {"dash_dist": -0.20}},
	{"id": "oversaturation", "color": "corrupted", "name": "OVERSATURATION", "desc": "+40% damage while illuminated", "bad": "Increased light susceptibility", "mods": {"light_res": -0.40}},
	{"id": "black_market", "color": "corrupted", "name": "BLACK MARKET", "desc": "Additional microchip choice after every round", "bad": "Enemies are stronger", "mods": {}},
	{"id": "empty_chamber", "color": "corrupted", "name": "EMPTY CHAMBER", "desc": "+75% final bullet damage", "bad": "-40% magazine capacity", "mods": {"mag": -0.40}},
	{"id": "unstable_core", "color": "corrupted", "name": "UNSTABLE CORE", "desc": "Abilities activate twice", "bad": "Cooldowns are 60% longer", "mods": {"ability_cd": 0.60}},
	{"id": "borrowed_time", "color": "corrupted", "name": "BORROWED TIME", "desc": "Survive otherwise fatal damage", "bad": "Permanently lose max health", "mods": {}},
	{"id": "addiction", "color": "corrupted", "name": "ADDICTION", "desc": "Temporary buffs last twice as long", "bad": "Debuff when buffs expire", "mods": {"buff_time": 1.0}},
	{"id": "system_failure", "color": "corrupted", "name": "SYSTEM FAILURE", "desc": "+25% to all offensive statistics", "bad": "Shields are disabled", "mods": {"dmg": 0.25, "fire_rate": 0.25, "crit": 0.05, "crit_dmg": 0.25, "ability_dmg": 0.25}},
]


static func get_chip(id: String) -> Dictionary:
	for c in CHIPS:
		if c.id == id:
			return c
	return {}
