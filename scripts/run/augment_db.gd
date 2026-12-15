extends RefCounted
## Each rider has five exclusive augments. A run starts with one and
## normally fills up to four slots, in acquisition order on keys 1–4.
## What each one does is in scripts/player_abilities.gd (look for its id).
##
## (The Technician chip shortens equipment cooldowns.)
## target = needs an enemy (or light) under the mouse; nothing there = not used up.

const BY_RIDER := {
	"protagonist": ["bullet_storm", "adrenal_surge", "mirror_field", "repulsion", "cellular_repair"],
	"photographer": ["time_fracture", "deathmark", "rupture", "hardlight_dome", "neural_echo"],
	"volt": ["phase_dash", "blink", "afterimage_aug", "execution", "blackout"],
	"swarm": ["contagion", "neural_hijack", "false_reality", "life_drain", "chromatic_override"],
	"hotwire": ["kinetic_slam", "singularity", "spectral_pulse", "mutation", "shield_surge"],
	"highscore": ["velocity", "ricochet_array", "refraction", "deja_vu", "reboot_aug"],
}
const NEEDS_ANOTHER := ["neural_echo", "reboot_aug"]

const AUGMENTS := [
	# ---------------------------------------------------------------- pink: light manipulation
	{"id": "blackout", "color": "pink", "name": "BLACKOUT", "cd": 20.0, "equip": false, "target": "",
		"desc": "Disable all light emitters in a large radius for 8 seconds. Enemies lose their light buffs."},
	{"id": "refraction", "color": "pink", "name": "REFRACTION", "cd": 18.0, "equip": false, "target": "",
		"desc": "A spectral distortion field for 6 seconds: harmful light gives you its good effect instead."},
	{"id": "spectral_pulse", "color": "pink", "name": "SPECTRAL PULSE", "cd": 12.0, "equip": false, "target": "",
		"desc": "A burst of light that damages nearby enemies. Extra effect from the last light colour you stood in."},
	{"id": "chromatic_override", "color": "pink", "name": "CHROMATIC OVERRIDE", "cd": 16.0, "equip": false, "target": "light",
		"desc": "Take over the light under the mouse: pick its colour for 10 seconds. It helps you, not them."},
	{"id": "false_reality", "color": "pink", "name": "FALSE REALITY", "cd": 28.0, "equip": false, "target": "",
		"desc": "A field of corrupted light for 6 seconds: enemies in it lose track of you, chase illusions and shoot each other."},
	# ---------------------------------------------------------------- green: recovery and sustain
	{"id": "cellular_repair", "color": "green", "name": "CELLULAR REPAIR", "cd": 25.0, "equip": false, "target": "",
		"desc": "Regenerate 30% max health over 6 seconds. Removes bleeding and poison."},
	{"id": "life_drain", "color": "green", "name": "LIFE DRAIN", "cd": 15.0, "equip": false, "target": "enemy",
		"desc": "Tether the enemy under the mouse for 5 seconds, draining its health into yours."},
	{"id": "adrenal_surge", "color": "green", "name": "ADRENAL SURGE", "cd": 20.0, "equip": false, "target": "",
		"desc": "+20% weapon damage, movement and reload speed for 6 seconds. Doubled below 30% health."},
	{"id": "contagion", "color": "green", "name": "CONTAGION", "cd": 18.0, "equip": false, "target": "enemy",
		"desc": "Infect the enemy under the mouse with a parasite. When it dies it spreads and releases healing energy."},
	{"id": "mutation", "color": "green", "name": "MUTATION", "cd": 30.0, "equip": false, "target": "",
		"desc": "Bonus health equal to 40% of your max for 8 seconds. Damage you deal tops it up."},
	# ---------------------------------------------------------------- blue: shields and mitigation
	{"id": "hardlight_dome", "color": "blue", "name": "HARDLIGHT DOME", "cd": 20.0, "equip": false, "target": "",
		"desc": "A dome for 6 seconds that stops enemy shots coming in. You can still shoot out."},
	{"id": "repulsion", "color": "blue", "name": "REPULSION", "cd": 10.0, "equip": false, "target": "",
		"desc": "A pulse that shoves enemies away, destroys incoming bullets and interrupts attacks."},
	{"id": "mirror_field", "color": "blue", "name": "MIRROR FIELD", "cd": 18.0, "equip": false, "target": "",
		"desc": "For 3 seconds every shot that hits you is sent back at whoever fired it."},
	{"id": "shield_surge", "color": "blue", "name": "SHIELD SURGE", "cd": 22.0, "equip": false, "target": "",
		"desc": "Restore 50% of your shield. For 5 seconds it keeps refilling even while you're hit."},
	{"id": "singularity", "color": "blue", "name": "SINGULARITY", "cd": 24.0, "equip": false, "target": "",
		"desc": "A gravity well at the mouse pulls in enemies and their bullets, then implodes."},
	# ---------------------------------------------------------------- purple: neurological manipulation
	{"id": "time_fracture", "color": "purple", "name": "TIME FRACTURE", "cd": 24.0, "equip": false, "target": "",
		"desc": "Enemies and their bullets slow down by 70% for 5 seconds. You don't."},
	{"id": "neural_echo", "color": "purple", "name": "NEURAL ECHO", "cd": 18.0, "equip": false, "target": "",
		"desc": "Repeat your last augment at 75% strength without using its cooldown."},
	{"id": "reboot_aug", "color": "purple", "name": "REBOOT", "cd": 35.0, "equip": false, "target": "",
		"desc": "Instantly reset the cooldowns of your other three augments."},
	{"id": "neural_hijack", "color": "purple", "name": "NEURAL HIJACK", "cd": 25.0, "equip": false, "target": "enemy",
		"desc": "The enemy under the mouse fights for you for 8 seconds. Elites are stunned instead."},
	{"id": "deja_vu", "color": "purple", "name": "DEJA VU", "cd": 30.0, "equip": false, "target": "",
		"desc": "Go back to where you were 3 seconds ago, with that health, shield and ammo."},
	# ---------------------------------------------------------------- orange: movement and kinetic combat
	{"id": "phase_dash", "color": "orange", "name": "PHASE DASH", "cd": 6.0, "equip": false, "target": "",
		"desc": "A long dash through enemies and bullets, damaging everyone you cross. Invulnerable while dashing."},
	{"id": "blink", "color": "orange", "name": "BLINK", "cd": 12.0, "equip": false, "target": "",
		"desc": "Teleport to the mouse (within range), past enemies, gaps and low walls."},
	{"id": "kinetic_slam", "color": "orange", "name": "KINETIC SLAM", "cd": 14.0, "equip": false, "target": "",
		"desc": "Leap onto ground or stairs, damaging and knocking back nearby enemies. Gain 0.35s of invulnerability on landing."},
	{"id": "afterimage_aug", "color": "orange", "name": "AFTERIMAGE", "cd": 16.0, "equip": false, "target": "",
		"desc": "Dart away, leaving a hologram that draws enemy fire and explodes after 4 seconds."},
	{"id": "velocity", "color": "orange", "name": "VELOCITY", "cd": 22.0, "equip": false, "target": "",
		"desc": "+60% movement speed for 6 seconds, no slowdown while firing, and a damaging trail behind you."},
	# ---------------------------------------------------------------- red: offense and weapons
	{"id": "rupture", "color": "red", "name": "RUPTURE", "cd": 10.0, "equip": false, "target": "",
		"desc": "A heavy energy shot that goes through enemies for 250% weapon damage and breaks their armor."},
	{"id": "bullet_storm", "color": "red", "name": "BULLET STORM", "cd": 20.0, "equip": false, "target": "",
		"desc": "For 5 seconds: +75% fire rate and no ammo used."},
	{"id": "deathmark", "color": "red", "name": "DEATHMARK", "cd": 15.0, "equip": false, "target": "enemy",
		"desc": "Mark the enemy under the mouse for 8 seconds: +35% damage taken, and it explodes if it dies marked."},
	{"id": "ricochet_array", "color": "red", "name": "RICOCHET ARRAY", "cd": 12.0, "equip": false, "target": "",
		"desc": "Six homing bolts that bounce between nearby enemies, weaker with each bounce."},
	{"id": "execution", "color": "red", "name": "EXECUTION", "cd": 18.0, "equip": false, "target": "",
		"desc": "A close-range strike. Kills ordinary enemies below 20% health outright; extra damage to wounded elites."},
]



static func get_aug(id: String) -> Dictionary:
	for a in AUGMENTS:
		if a.id == id:
			return a
	return {}
