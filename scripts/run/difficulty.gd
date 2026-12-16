extends RefCounted
## Rounds set the roster. Elapsed combat time scales enemy health and damage.
## Used by both the Alley (round_director.gd) and cell-built maps (cell_director.gd), so tuning
## here changes the whole game. tests/sim/ plays many runs with a bot to check the balance.

const BOSSES := {10:"rampage",20:"prism",30:"rgb01"}
const ALTERNATES := {10:"pinch",20:"madame_static"}
const ENCORE := {"sold_out":10,"rummage":10,"crescendo":20,"toxolotl":30}

# Independent bits keep seeded encounters reproducible without consuming map RNG.
static func boss_for(round_no: int, map_seed: int) -> String:
	if round_no==10 and map_seed & 512:
		return "sold_out" if map_seed & 1024 else "rummage"
	if round_no==20 and (map_seed>>13)%3==1: return "crescendo"
	if round_no==30 and map_seed & 2048: return "toxolotl"
	if round_no in ALTERNATES and (map_seed & (1 << (round_no / 10))) != 0:
		return ALTERNATES[round_no]
	return BOSSES[round_no]

const FINAL_ROUND := 30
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
