extends RefCounted
## Pick one of the rider's three gadgets at the start of a run. Use it with Q.
## What each one does is in scripts/player_abilities.gd (use_equipment).
## The Technician chip shortens equipment cooldowns.
## target = "enemy" needs an enemy under the mouse (nothing there = not used up).

# The array order is also the card order on the loadout screen.
const STARTERS := {
	"protagonist": ["sentry_turret", "magnetic_barrier", "lumen_transmitter"],
	"photographer": ["rail_cannon", "stasis_projector", "medical_station"],
	"volt": ["extraction_beacon", "portable_emitter", "signal_scrambler"],
	"swarm": ["seeker_drone", "guardian_drone", "interference_drone"],
	"hotwire": ["thruster_pack", "nanite_canister", "life_support"],
	"highscore": ["kinetic_launchpad", "interceptor_array", "spectrum_drone"],
}

const EQUIPMENT := [
	# ---------------------------------------------------------------- red: offensive technology
	{"id": "sentry_turret", "color": "red", "name": "SENTRY TURRET", "cd": 35.0, "target": "",
		"desc": "Deploy a turret that shoots nearby enemies for 15 seconds."},
	{"id": "seeker_drone", "color": "red", "name": "SEEKER DRONE", "cd": 25.0, "target": "enemy",
		"desc": "A small drone chases the enemy under the mouse and blows up when it reaches it."},
	{"id": "rail_cannon", "color": "red", "name": "RAIL CANNON", "cd": 40.0, "target": "",
		"desc": "Deploy a cannon that charges up and fires piercing energy beams (3 shots)."},
	# ---------------------------------------------------------------- orange: traversal
	{"id": "thruster_pack", "color": "orange", "name": "THRUSTER PACK", "cd": 22.0, "target": "",
		"desc": "Thrusters for 5 seconds: move 50% faster and fly over low walls and barriers."},
	{"id": "extraction_beacon", "color": "orange", "name": "EXTRACTION BEACON", "cd": 30.0, "target": "",
		"desc": "Drop a beacon. Press again within 15 seconds to teleport back to it."},
	{"id": "kinetic_launchpad", "color": "orange", "name": "KINETIC LAUNCHPAD", "cd": 20.0, "target": "",
		"desc": "Deploy a pad. Step on it to be launched toward the mouse, even up onto higher ground."},
	# ---------------------------------------------------------------- purple: electronic warfare
	{"id": "interference_drone", "color": "purple", "name": "INTERFERENCE DRONE", "cd": 30.0, "target": "",
		"desc": "A drone follows you for 15 seconds, interrupting nearby enemies' special attacks."},
	{"id": "stasis_projector", "color": "purple", "name": "STASIS PROJECTOR", "cd": 30.0, "target": "",
		"desc": "A field at the mouse that slows enemies and their bullets to a crawl for 8 seconds."},
	{"id": "signal_scrambler", "color": "purple", "name": "SIGNAL SCRAMBLER", "cd": 25.0, "target": "",
		"desc": "A transmitter (10 seconds): enemies near it shoot wildly and stop calling each other over."},
	# ---------------------------------------------------------------- blue: protective technology
	{"id": "guardian_drone", "color": "blue", "name": "GUARDIAN DRONE", "cd": 35.0, "target": "",
		"desc": "A drone follows you for 12 seconds and shoots down bullets coming at you."},
	{"id": "interceptor_array", "color": "blue", "name": "INTERCEPTOR ARRAY", "cd": 30.0, "target": "",
		"desc": "A device that destroys enemy bullets and grenades flying near it (12 seconds)."},
	{"id": "magnetic_barrier", "color": "blue", "name": "MAGNETIC BARRIER", "cd": 25.0, "target": "",
		"desc": "An energy wall in front of you: enemy bullets bounce back, enemies can't walk through (8 seconds)."},
	# ---------------------------------------------------------------- green: medical technology
	{"id": "medical_station", "color": "green", "name": "MEDICAL STATION", "cd": 40.0, "target": "",
		"desc": "A device that heals you while you stay near it (15 seconds)."},
	{"id": "nanite_canister", "color": "green", "name": "NANITE CANISTER", "cd": 25.0, "target": "",
		"desc": "A nanite cloud at the mouse hurts enemies in it, while slowly healing you."},
	{"id": "life_support", "color": "green", "name": "LIFE SUPPORT MODULE", "cd": 60.0, "target": "",
		"desc": "For 10 seconds, a killing blow is stopped once and you get 15% health back."},
	# ---------------------------------------------------------------- pink: spectral technology
	{"id": "portable_emitter", "color": "pink", "name": "PORTABLE EMITTER", "cd": 25.0, "target": "",
		"desc": "Deploy a light of the colour you choose. Its light only helps you (12 seconds)."},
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
