extends RefCounted
## How hard a run is: who turns up each round, and how much tougher enemies get as rounds go on.
## Used by both the Alley (round_director.gd) and cell-built maps (cell_director.gd), so tuning
## here changes the whole game. tests/sim/ plays many runs with a bot to check the balance.

## Extra enemy health per round after the first (0.10 = +10% a round).
const HEALTH_PER_ROUND := 0.10
## Extra enemy damage per round after the first.
const DAMAGE_PER_ROUND := 0.05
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
const ENDLESS_ELITES := ["overseer", "addict"]
const ENDLESS_BASE := 5           ## henchmen in the first round past the fixed rosters
const ENDLESS_EXTRA_PER_ROUND := 1
const ENDLESS_ELITE_EVERY := 2    ## one more elite every this many rounds past the fixed rosters


static func roster(round_num: int) -> Array:
	if round_num >= 1 and round_num <= ROSTERS.size():
		return ROSTERS[round_num - 1].duplicate()
	var extra := round_num - ROSTERS.size()
	var list := []
	for i in ENDLESS_BASE + extra * ENDLESS_EXTRA_PER_ROUND:
		list.append(ENDLESS_POOL.pick_random())
	for i in 1 + extra / ENDLESS_ELITE_EVERY:
		list.append(ENDLESS_ELITES.pick_random())
	return list


static func health_mult(round_num: int, black_market: bool) -> float:
	return (1.0 + HEALTH_PER_ROUND * (round_num - 1)) * (BLACK_MARKET_HEALTH if black_market else 1.0)


static func damage_mult(round_num: int, black_market: bool) -> float:
	return (1.0 + DAMAGE_PER_ROUND * (round_num - 1)) * (BLACK_MARKET_DAMAGE if black_market else 1.0)
