extends RefCounted
## Colour synergies: match the colours of chips, active augments and equipment to unlock bonuses.
##   3 points = Minor, 6 = Advanced, 9 = Major, 12 = Ascension (each tier keeps the ones before).
## Corrupted chips don't count toward any colour.
##
## The plain number bonuses are in "mods" (added to Run.stat like chip mods). The special effects
## are checked in the code with Run.syn("red", 2) (= red Advanced or better), mostly in player.gd,
## player_abilities.gd and npc_wander.gd.
## Press H to review live totals and bonuses in the paused guide.

const TIERS := [3, 6, 9, 12]
const TIER_NAMES := ["MINOR", "ADVANCED", "MAJOR", "ASCENSION"]

const SYNERGIES := {
	"pink": {
		"title": "PINK SPECTRUM", "sub": "Light & Neural Manipulation",
		"tiers": ["Spectral Tolerance", "Photonic Absorption", "Spectral Inversion", "THE SOVEREIGN"],
		"text": ["+15% resistance to all light effects, negative light effects expire 10% faster",
			"Standing in coloured light also gives you that colour's good effect",
			"Harmful light 50% weaker; kills in the light leave a healing light field; good light effects linger",
			"Standing in light charges Spectrum Overdrive (G): 8s immune to bad light, all 6 good effects, lights turn friendly, hits release light pulses"],
		"mods": [{"light_res": 0.15, "light_debuff_time": -0.10}, {}, {}, {}],
	},
	"red": {
		"title": "RED SPECTRUM", "sub": "Weapons & Offense",
		"tiers": ["Ballistic Calibration", "Blood Rush", "Ballistic Cascade", "THE ONSLAUGHT"],
		"text": ["+10% weapon damage, -10% bullet spread",
			"Kills give +5% fire rate for 5s (stacks 5 times)",
			"Critical hits fire an extra bullet at a nearby enemy; every 10th crit explodes",
			"Weapon hits build Onslaught; at 30: 6s of unlimited ammo, +50% fire rate, +25% damage, piercing bullets"],
		"mods": [{"dmg": 0.10, "spread": -0.10}, {}, {}, {}],
	},
	"orange": {
		"title": "ORANGE SPECTRUM", "sub": "Movement & Agility",
		"tiers": ["Kinetic Calibration", "Momentum Engine", "Kinetic Discharge", "THE PHANTOM"],
		"text": ["+10% movement speed, +15% dash distance",
			"Keep moving to build up to +25% movement speed",
			"Dashes leave a damaging trail and stagger enemies you cross; dash kills give a dash back",
			"Moving charges Phantom Mode; your next dash starts 8s of instant dashes, dashing through enemies, armed afterimages, +30% speed"],
		"mods": [{"move": 0.10, "dash_dist": 0.15}, {}, {}, {}],
	},
	"purple": {
		"title": "PURPLE SPECTRUM", "sub": "Abilities & Cooldowns",
		"tiers": ["Accelerated Processing", "Neural Synchronization", "Recursive Processing", "THE OVERCLOCKED"],
		"text": ["-10% ability cooldowns, +10% ability damage",
			"Using an ability cuts the other three cooldowns by 1.5s; ability kills cut them 1s more",
			"Every 4th ability use repeats itself at 60% strength",
			"Using all 4 abilities charges Neural Overdrive (G): 8s of reset cooldowns, 3x faster recharge, +30% damage, +25% area, every ability echoes"],
		"mods": [{"ability_cd": -0.10, "ability_dmg": 0.10}, {}, {}, {}],
	},
	"blue": {
		"title": "BLUE SPECTRUM", "sub": "Shields & Defense",
		"tiers": ["Reinforced Architecture", "Reactive Defense", "Energy Redistribution", "THE JUGGERNAUT"],
		"text": ["+20% maximum shield, -5% incoming damage",
			"Each hit you take gives 3% damage resistance for 5s (stacks 10 times)",
			"Damage your shield absorbs charges a shockwave that scales with your max shield",
			"Absorbing enough damage starts 8s of Aegis Mode: full shield, double max shield, 50% reflect, no knockback, absorbed damage boosts your gun"],
		"mods": [{"max_shield": 0.20, "dmg_taken": -0.05}, {}, {}, {}],
	},
	"green": {
		"title": "GREEN SPECTRUM", "sub": "Health & Recovery",
		"tiers": ["Cellular Reinforcement", "Accelerated Regeneration", "Biological Overflow", "THE IMMORTAL"],
		"text": ["+15% maximum health, +15% healing received",
			"Kills restore 1% max health; health regeneration doubles below 30% health",
			"Excess healing becomes bonus health (up to 50% of max), which boosts weapon damage up to 25%",
			"Healing fills a reserve; dropping below 25% health with it full starts 8s of Rebirth: +40% health, fast regeneration, lifesteal, can't die"],
		"mods": [{"max_health": 0.15, "heal_recv": 0.15}, {}, {}, {}],
	},
}
