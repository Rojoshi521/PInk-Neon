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
const ENEMY_SCENES := {
	"h1": "res://scenes/characters/guard_h1.tscn",
	"h2": "res://scenes/characters/guard_h2.tscn",
	"h3": "res://scenes/characters/guard_h3.tscn",
	"hacker": "res://scenes/characters/hacker.tscn",
	"techie": "res://scenes/characters/techie.tscn",
	"mercenary": "res://scenes/characters/mercenary.tscn",
	"celebrity": "res://scenes/characters/celebrity.tscn",
	"billionaire": "res://scenes/characters/billionaire.tscn",
	"hermit": "res://scenes/characters/hermit.tscn",
	"ruffian": "res://scenes/characters/ruffian.tscn",
	"shinobi": "res://scenes/characters/shinobi.tscn",
	"gearhead": "res://scenes/characters/gearhead.tscn",
	"contractor": "res://scenes/characters/contractor.tscn",
	"surge": "res://scenes/characters/surge.tscn",
	"brute": "res://scenes/characters/brute.tscn",
	"wretch": "res://scenes/characters/wretch.tscn",
	"rat": "res://scenes/characters/rat.tscn",
	"ferret": "res://scenes/characters/ferret.tscn",
	"cat": "res://scenes/characters/cat.tscn",
	"pigeon": "res://scenes/characters/pigeon.tscn",
	"toad": "res://scenes/characters/toad.tscn",
	"crab": "res://scenes/characters/crab.tscn",
	"moth": "res://scenes/characters/moth.tscn",
	"h4": "res://scenes/characters/guard_h4.tscn",
	"addict": "res://scenes/characters/light_addict.tscn",
	"overseer": "res://scenes/characters/overseer.tscn",
	"mirror": "res://scenes/characters/mirror.tscn",
	"lamplighter": "res://scenes/characters/lamplighter.tscn",
	"chemist": "res://scenes/characters/chemist.tscn",
	"rusher": "res://scenes/characters/rusher.tscn",
	"blind_seer": "res://scenes/characters/blind_seer.tscn",
	"clipper": "res://scenes/characters/clipper.tscn",
	"inventor": "res://scenes/characters/inventor.tscn",
	"bouncer": "res://scenes/characters/bouncer.tscn",
	"courier": "res://scenes/characters/courier.tscn",
	"graffiti_artist": "res://scenes/characters/graffiti_artist.tscn",
	"paramedic": "res://scenes/characters/paramedic.tscn",
	"gambler": "res://scenes/characters/gambler.tscn",
	"butcher": "res://scenes/characters/butcher.tscn",
	"skater": "res://scenes/characters/skater.tscn",
	"welder": "res://scenes/characters/welder.tscn",
	"magician": "res://scenes/characters/magician.tscn",
	"armadillo": "res://scenes/characters/armadillo.tscn",
	"jellyfish": "res://scenes/characters/jellyfish.tscn",
	"chameleon": "res://scenes/characters/chameleon.tscn",
	"spider": "res://scenes/characters/spider.tscn",
	"porcupine": "res://scenes/characters/porcupine.tscn",
	"anglerfish": "res://scenes/characters/anglerfish.tscn",
	"kangaroo": "res://scenes/characters/kangaroo.tscn",
	"conductor": "res://scenes/characters/conductor.tscn",
	"tax_collector": "res://scenes/characters/tax_collector.tscn",
	"undertaker": "res://scenes/characters/undertaker.tscn",
	"locksmith": "res://scenes/characters/locksmith.tscn",
	"traffic_controller": "res://scenes/characters/traffic_controller.tscn",
	"marionettist": "res://scenes/characters/marionettist.tscn",
}

const ENDLESS_POOL := ["h1", "h2", "h2", "h3", "h4", "h4", "hacker", "techie", "mercenary", "celebrity", "billionaire", "hermit", "ruffian", "shinobi", "gearhead", "contractor", "surge", "brute", "wretch", "rat", "ferret", "cat", "pigeon", "toad", "crab", "moth",
	"bouncer", "courier", "graffiti_artist", "paramedic", "gambler", "butcher", "skater", "welder", "magician", "armadillo", "jellyfish", "chameleon", "spider", "porcupine", "anglerfish", "kangaroo"]
const ENDLESS_ELITES := ["overseer", "addict", "mirror", "lamplighter", "chemist", "rusher", "blind_seer", "clipper", "inventor",
	"conductor", "tax_collector", "undertaker", "locksmith", "traffic_controller", "marionettist"]
## Debuts replace existing slots. Keep the original wave sizes and elite counts.
const DEBUT := {
	"bouncer": 6,
	"armadillo": 6,
	"courier": 7,
	"spider": 7,
	"graffiti_artist": 8,
	"jellyfish": 8,
	"gambler": 9,
	"conductor": 9,
	"paramedic": 11,
	"porcupine": 11,
	"butcher": 12,
	"tax_collector": 12,
	"chameleon": 13,
	"skater": 14,
	"kangaroo": 15,
	"locksmith": 15,
	"welder": 16,
	"anglerfish": 17,
	"traffic_controller": 18,
	"magician": 19,
	"undertaker": 22,
	"marionettist": 25,
}
const ENDLESS_BASE := 5           ## henchmen in the first round past the fixed rosters
const ENDLESS_ELITE_EVERY := 3


static func elite_pool(wave: int) -> Array:
	return ENDLESS_ELITES.filter(func(id): return DEBUT.get(id, 1) <= wave)


static func _fill(list: Array, pool: Array, count: int, wave: int) -> void:
	var choices := pool.filter(func(id): return DEBUT.get(id, 1) <= wave)
	for id in pool:
		if DEBUT.get(id) == wave:
			list.append(id)
			choices.erase(id)
			count -= 1
	for i in count:
		var id: String = choices.pick_random()
		list.append(id)
		# Never stack healers, summoners or multiple copies of the same new elite.
		if id in DEBUT:
			choices.erase(id)


static func roster(round_num: int) -> Array:
	if round_num >= 1 and round_num <= ROSTERS.size():
		return ROSTERS[round_num - 1].duplicate()
	var extra := round_num - ROSTERS.size()
	var list := []
	# Reserve spaced-out spawn positions for elites before placing the crowd.
	_fill(list, ENDLESS_ELITES, 2 + extra / ENDLESS_ELITE_EVERY, round_num)
	_fill(list, ENDLESS_POOL, ENDLESS_BASE + extra / 2, round_num)
	return list


static func health_mult(seconds: float, black_market: bool) -> float:
	return (1.0 + HEALTH_PER_MINUTE * seconds / 60.0) * (BLACK_MARKET_HEALTH if black_market else 1.0)


static func damage_mult(seconds: float, black_market: bool) -> float:
	return (1.0 + DAMAGE_PER_MINUTE * seconds / 60.0) * (BLACK_MARKET_DAMAGE if black_market else 1.0)
