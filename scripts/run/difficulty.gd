extends RefCounted
## Rounds set the roster. Elapsed combat time scales enemy health and damage.
## Used by both the Alley (round_director.gd) and cell-built maps (cell_director.gd), so tuning
## here changes the whole game. tests/sim/ plays many runs with a bot to check the balance.

const FINAL_ROUND := 50
const BOSS_ROUNDS := [10,20,30,40,FINAL_ROUND]
const BOSS_POOL := ["rampage","pinch","sold_out","rummage","prism","madame_static","crescendo","rgb01","toxolotl"]


# Draw without replacement on a separate stream. Choices, optional encounters
# and the order in which the city is built cannot reroll a later boss.
static func boss_schedule(map_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed ^ 0xB055
	var pool := BOSS_POOL.duplicate()
	var schedule := {}
	for wave in BOSS_ROUNDS:
		schedule[wave] = pool.pop_at(rng.randi_range(0,pool.size()-1))
	return schedule


static func has_chip_chest(wave: int) -> bool:
	return wave>0 and wave<FINAL_ROUND and wave%2==0


const HEALTH_PER_MINUTE := .035
const DAMAGE_PER_MINUTE := .02
## Black Market chip: enemies are this much tougher.
const BLACK_MARKET_HEALTH := 1.2
const BLACK_MARKET_DAMAGE := 1.15

## Fixed rosters for the first rounds; after that: more each round, elites more often.
const ROSTERS := [
	["h1", "ferret", "rat"],
	["toad", "brute", "cat", "ruffian"],
	["celebrity", "shinobi", "hacker", "wretch", "pigeon"],
	["techie", "billionaire", "gearhead", "surge", "moth", "overseer"],
	["mercenary", "crab", "hermit", "contractor", "overseer", "addict"],
]
const ENDLESS_POOL := ["h1", "h2", "h2", "h3", "h4", "h4", "hacker", "techie", "mercenary", "celebrity", "billionaire", "hermit", "ruffian", "shinobi", "gearhead", "contractor", "surge", "brute", "wretch", "rat", "ferret", "cat", "pigeon", "toad", "crab", "moth"]
const ENDLESS_ELITES := ["overseer", "addict", "mirror", "lamplighter", "chemist", "rusher", "blind_seer", "clipper", "inventor"]
const ENDLESS_BASE := 5           ## henchmen in the first round past the fixed rosters
const ENDLESS_ELITE_EVERY := 3


static func roster(round_num: int) -> Array:
	if round_num >= 1 and round_num <= ROSTERS.size():
		return ROSTERS[round_num - 1].duplicate()
	var extra := round_num - ROSTERS.size()
	var list := []
	# Reserve spaced-out spawn positions for elites before placing the crowd.
	for i in 2 + extra / ENDLESS_ELITE_EVERY:
		list.append(ENDLESS_ELITES.pick_random())
	for i in ENDLESS_BASE + extra / 2:
		list.append(ENDLESS_POOL.pick_random())
	return list


static func health_mult(seconds: float, black_market: bool) -> float:
	return (1.0 + HEALTH_PER_MINUTE * seconds / 60.0) * (BLACK_MARKET_HEALTH if black_market else 1.0)


static func damage_mult(seconds: float, black_market: bool) -> float:
	return (1.0 + DAMAGE_PER_MINUTE * seconds / 60.0) * (BLACK_MARKET_DAMAGE if black_market else 1.0)
