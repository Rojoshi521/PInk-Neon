extends RefCounted
## Equipment: one gadget per run, picked on the second page of the loadout screen, used with 1.
## What each one does is in scripts/player_abilities.gd (_activate_equipment).
## The Technician chip shortens equipment cooldowns.
## target = "enemy" needs an enemy under the mouse (nothing there = not used up).

const EQUIPMENT := [
	# ---------------------------------------------------------------- red: offensive technology
	{"id": "sentry_turret", "color": "red", "name": "SENTRY TURRET", "cd": 35.0, "target": "",
		"desc": "Deploy a turret that shoots nearby enemies for 15 seconds."},
	{"id": "seeker_drone", "color": "red", "name": "SEEKER DRONE", "cd": 25.0, "target": "enemy",
		"desc": "A small drone chases the enemy under the mouse and blows up when it reaches it."},
	{"id": "cluster_grenade", "color": "red", "name": "CLUSTER GRENADE", "cd": 20.0, "target": "",
		"desc": "Throw a grenade at the mouse that splits into six smaller charges."},
	{"id": "rail_cannon", "color": "red", "name": "RAIL CANNON", "cd": 40.0, "target": "",
		"desc": "Deploy a cannon that charges up and fires piercing energy beams (3 shots)."},
	{"id": "proximity_mine", "color": "red", "name": "PROXIMITY MINE", "cd": 15.0, "target": "",
		"desc": "Drop a hidden mine that blows up when an enemy comes near. Up to 3 at once."},
	# ---------------------------------------------------------------- orange: traversal
	{"id": "grappling_launcher", "color": "orange", "name": "GRAPPLING LAUNCHER", "cd": 12.0, "target": "",
		"desc": "Fire a cable at the mouse and pull yourself there fast, even up onto stairs and landings."},
	{"id": "thruster_pack", "color": "orange", "name": "THRUSTER PACK", "cd": 25.0, "target": "",
		"desc": "Thrusters for 5 seconds: move faster and fly over low walls and barriers."},
	{"id": "extraction_beacon", "color": "orange", "name": "EXTRACTION BEACON", "cd": 30.0, "target": "",
		"desc": "Drop a beacon. Press again within 15 seconds to teleport back to it."},
	{"id": "kinetic_launchpad", "color": "orange", "name": "KINETIC LAUNCHPAD", "cd": 20.0, "target": "",
		"desc": "Deploy a pad. Step on it to be launched toward the mouse, even up onto higher ground."},
	{"id": "tether_mine", "color": "orange", "name": "TETHER MINE", "cd": 18.0, "target": "",
		"desc": "A device that anchors nearby enemies in place for 6 seconds."},
	# ---------------------------------------------------------------- purple: electronic warfare
	{"id": "emp_grenade", "color": "purple", "name": "EMP GRENADE", "cd": 25.0, "target": "",
		"desc": "An electromagnetic pulse at the mouse: enemies are stunned, lose shields and light buffs for 5 seconds."},
	{"id": "overclock_station", "color": "purple", "name": "OVERCLOCK STATION", "cd": 40.0, "target": "",
		"desc": "A device that doubles augment cooldown recovery while you stand near it (12 seconds)."},
	{"id": "interference_drone", "color": "purple", "name": "INTERFERENCE DRONE", "cd": 30.0, "target": "",
		"desc": "A drone follows you for 15 seconds, interrupting nearby enemies' special attacks."},
	{"id": "stasis_projector", "color": "purple", "name": "STASIS PROJECTOR", "cd": 30.0, "target": "",
		"desc": "A field at the mouse that slows enemies and their bullets to a crawl for 8 seconds."},
	{"id": "signal_scrambler", "color": "purple", "name": "SIGNAL SCRAMBLER", "cd": 25.0, "target": "",
		"desc": "A transmitter (10 seconds): enemies near it shoot wildly and stop calling each other over."},
	# ---------------------------------------------------------------- blue: protective technology
	{"id": "portable_barricade", "color": "blue", "name": "PORTABLE BARRICADE", "cd": 20.0, "target": "",
		"desc": "Deploy a solid barrier in front of you that blocks enemy gunfire (12 seconds)."},
	{"id": "guardian_drone", "color": "blue", "name": "GUARDIAN DRONE", "cd": 35.0, "target": "",
		"desc": "A drone follows you for 12 seconds and shoots down bullets coming at you."},
	{"id": "shield_generator", "color": "blue", "name": "SHIELD GENERATOR", "cd": 35.0, "target": "",
		"desc": "A generator that keeps refilling your shield while you're near it (10 seconds)."},
	{"id": "interceptor_array", "color": "blue", "name": "INTERCEPTOR ARRAY", "cd": 30.0, "target": "",
		"desc": "A device that destroys enemy bullets and grenades flying near it (12 seconds)."},
	{"id": "magnetic_barrier", "color": "blue", "name": "MAGNETIC BARRIER", "cd": 25.0, "target": "",
		"desc": "An energy wall in front of you: enemy bullets bounce back, enemies can't walk through (8 seconds)."},
	# ---------------------------------------------------------------- green: medical technology
	{"id": "medical_station", "color": "green", "name": "MEDICAL STATION", "cd": 40.0, "target": "",
		"desc": "A device that heals you while you stay near it (15 seconds)."},
	{"id": "auto_injector", "color": "green", "name": "AUTO-INJECTOR", "cd": 35.0, "target": "",
		"desc": "Heal 20% max health now. Cures and blocks bleeding and poison for 8 seconds."},
	{"id": "nanite_canister", "color": "green", "name": "NANITE CANISTER", "cd": 25.0, "target": "",
		"desc": "A nanite cloud at the mouse hurts enemies in it, while slowly healing you."},
	{"id": "harvest_drone", "color": "green", "name": "HARVEST DRONE", "cd": 30.0, "target": "",
		"desc": "A drone for 15 seconds: brings you nearby health packs, and kills nearby heal you."},
	{"id": "life_support", "color": "green", "name": "LIFE SUPPORT MODULE", "cd": 60.0, "target": "",
		"desc": "For 10 seconds, a killing blow is stopped once and you get 15% health back."},
	# ---------------------------------------------------------------- pink: spectral technology
	{"id": "portable_emitter", "color": "pink", "name": "PORTABLE EMITTER", "cd": 25.0, "target": "",
		"desc": "Deploy a light of the colour you choose. Its light only helps you (12 seconds)."},
	{"id": "null_lamp", "color": "pink", "name": "NULL LAMP", "cd": 30.0, "target": "",
		"desc": "A device that blacks out all coloured light around it (12 seconds)."},
	{"id": "prism_grenade", "color": "pink", "name": "PRISM GRENADE", "cd": 20.0, "target": "",
		"desc": "Throw a grenade that opens six coloured light fields: each hurts enemies differently, and helps you."},
	{"id": "spectrum_drone", "color": "pink", "name": "SPECTRUM DRONE", "cd": 35.0, "target": "",
		"desc": "A floating light follows you for 15 seconds, cycling through all six colours' good effects."},
	{"id": "lumen_transmitter", "color": "pink", "name": "LUMEN TRANSMITTER", "cd": 45.0, "target": "",
		"desc": "Hijack every light near you: for 10 seconds they help you instead of the enemy."},
]


static func get_eq(id: String) -> Dictionary:
	for e in EQUIPMENT:
		if e.id == id:
			return e
	return {}
