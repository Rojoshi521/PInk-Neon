extends RefCounted
## Only the offer's anchor rolls. Cell geometry, district recipes and the main
## run RNG are unchanged. Store the result on the same card used for placement.
const TIERS := ["Unusual","Rare","Epic","Legendary","Anomaly"]
const POOLS := [
	["flood","abandoned","frozen","burning"],
	["infested","charged","quarantine","blackout"],
	["gravity","military","gold","glitch"],
	["time","moon","spectral"],["zero"]]
const DATA := {
	"flood":["Flooded","2edbff","Conductive pools and drifting wreckage","+15% electrical damage",["water","water","shock","water"],["pipe","pipe"]],
	"abandoned":["Abandoned","b7a0de","Dark shops, breakable crates and an ambush","Three caches of 10–20 Scrap",[],["crate","crate","crate"]],
	"frozen":["Frozen","94faff","Slick ice and frozen machinery","+15% dash distance",["ice","ice","ice","ice"],["freezer","freezer"]],
	"burning":["Burning","ff6738","Gas vents erupt beside hot metal and fuel","+20% fire and explosion damage",["oil","heat","oil","oil"],["fuel","vent","fuel"]],
	"infested":["Infested","b7fc52","Shoot nests to stop hatchlings and release slime","Heal 2% of max HP after every round",["slime","slime"],["nest","nest"]],
	"charged":["Overcharged","ffdf45","Fast lights, live plates and unstable transformers","+10% augment recharge speed",["shock","water","shock","heat"],["coil","coil"]],
	"quarantine":["Quarantined","dbf342","Gas leaks and hazmat patrols. Use the wash station.","Poison immunity",["slime","water"],["wash","gas","gas"]],
	"blackout":["Blackout","ae85ff","Shoot generators to restore light to each sector","+20% crit chance outside light",[],["generator","generator"]],
	"gravity":["Gravity Distortion","df76ff","Reversing gravity, floating debris and bent shots","+75% Scrap pull radius and +10% projectile speed",["flux","flux"],["magnet","magnet"]],
	"military":["Militarized","ff5566","Shoot turrets or stand beside one to hack it","10% damage reduction",[],["turret","turret"]],
	"gold":["Gold Rush","ffd25d","Loot ATMs and shoot the fleeing courier","Double enemy Scrap drops in this cell",[],["atm","chest","courier"]],
	"glitch":["Glitched","fb5ecc","Shifting surfaces, scrambled lights and enemy copies","Choose one of three rare or better chips",["glass","flux","ice"],["pixel","pixel"]],
	"time":["Time Fractured","c3bcff","Moving time pockets slow enemy fire","Enemy projectiles travel 10% slower",[],["clock","clock"]],
	"moon":["Blood Moon","ff4269","Faster enemies leave healing pools on death","2% lifesteal",[],["moon"]],
	"spectral":["Spectral District","72ffcc","Phasing enemies and ghost lights on broken lamps","8% chance to dodge incoming hits",[],["ghost","ghost"]],
	"zero":["Zero Point","ff409a","A guardian emerges from an unstable singularity","Legendary chip and 75 Scrap",["gravity","oil","shock","water"],["core"]]
}
# Each recipe is symmetric and independent of ordinary adjacency bonuses.
const LINKS := {
	"thunder":["Thunder Basin","flood","charged","Lightning travels between the two blocks","54dcff"],
	"thermal":["Thermal Collapse","frozen","burning","Steam clouds create temporary cover","ffd09c"],
	"ground":["Ground Zero","infested","quarantine","Mutants drop extra Scrap and healing","bbff61"],
	"ghost":["Ghost Town","blackout","spectral","Spectral allies strike nearby enemies","8affdc"],
	"fort":["Fort Knox","gold","military","Shoot the armored treasury to unlock its reserve","ffcf52"],
	"breach":["Reality Breach","glitch","time","Periodically repeats your attacks","dd9fff"],
	"horizon":["Event Horizon","gravity","zero","Kills leave short-lived singularities","fc77ef"],
	"crimson":["Crimson Hive","moon","infested","Destroyed nests release healing orbs","ff657d"]
}
const REPEAT := ["abandoned","gold","glitch","zero"]
const DIRS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]


static func chance(wave: int) -> int:
	if wave<=5: return 0
	if wave<=10: return 5
	if wave<=20: return 8
	if wave<=30: return 12
	if wave<=40: return 15
	return 20


static func tier(roll: int) -> int:
	for i in 5:
		if roll<[45,75,92,99,100][i]: return i
	return 4


static func grade(id: String) -> String:
	for i in POOLS.size():
		if id in POOLS[i]: return TIERS[i]
	return ""


static func tint(id: String) -> Color:
	return Color(DATA[id][1])


static func link(a: String,b: String) -> String:
	if not a or not b: return ""
	for key in LINKS:
		var row: Array = LINKS[key]
		if (row[1]==a and row[2]==b) or (row[2]==a and row[1]==b): return key
	return ""


static func resolve(grid: Dictionary,card: Dictionary):
	var links := {}
	for dir in DIRS:
		var other: Vector2i = card.site+dir
		var key := link(card.mutation,grid.get(other,{}).get("mutation",""))
		if key and card.has("cells") and grid[other].has("cells") and not preload("res://scripts/map/map_layout.gd").joined(card,grid[other],dir): continue
		if key: links[other] = key
	card.mutation_links = links


static func deal(grid: Dictionary,sites: Dictionary,wave: int,seed_value: int,earned: Dictionary):
	if chance(wave)==0: return
	var rng := RandomNumberGenerator.new()
	for at in sites:
		var card: Dictionary = sites[at][0]
		if card.get("kind")=="Sanctuary": continue
		# Authored rooms bypass the procedural surface and prop planner.
		if card.has("cells") and preload("res://scripts/map/cell_db.gd").get_cell(card.cells[0].id).get("handmade",false): continue
		rng.seed = hash([seed_value,wave,at,card.seed,"mutations"])
		if rng.randi_range(0,99)>=chance(wave): continue
		var pool: Array = POOLS[tier(rng.randi_range(0,99))]
		# Within the rolled tier, favor opportunities touching existing mutations.
		var partners := []
		for candidate in pool:
			for dir in DIRS:
				if link(candidate,grid.get(at+dir,{}).get("mutation","")):
					partners.append(candidate)
					break
		if partners: pool = partners
		card.mutation = pool[rng.randi()%pool.size()]
		card.mutation_reward = reward(card.mutation,earned)
		resolve(grid,card)


static func reward(id: String,earned: Dictionary) -> String:
	if id in earned and id not in REPEAT: return "Already earned  •  +20 Scrap instead"
	return DATA[id][3]


## Plan only in free corner tiles. No new collision shapes or navigation cuts.
static func plan(piece: Dictionary,free: Dictionary,stamps: Array,lift: float,origin: Vector2i):
	var id: String = piece.get("mutation","")
	if not id: return
	var available := free.keys()
	var center := origin+Vector2i(3,3)
	available.sort_custom(func(a,b): return a.distance_squared_to(center)<b.distance_squared_to(center))
	var previous := {}
	for kind in DATA[id][4]:
		if available.is_empty(): break
		var key: Vector2i = available[0]
		if previous:
			for dir in DIRS:
				if available.has(previous.key+dir):
					key = previous.key+dir
					break
		available.erase(key)
		free.erase(key)
		var tile := preload("res://scripts/map/terrain_tile.gd").create(key,kind,lift)
		tile.mutation = id
		stamps.append(tile)
		previous = tile
	# A room with very little free space can share a harmless visual footprint.
	var candidates := available.duplicate()
	for t in stamps:
		var local: Vector2i = t.key-origin
		if t.kind not in ["vent","rail","hole","garden","clinic"] and not candidates.has(t.key) and local.clamp(Vector2i.ZERO,Vector2i(6,6))==local:
			candidates.append(t.key)
	piece.mutation_props = []
	var props: Array = DATA[id][5].duplicate()
	if "fort" in piece.get("mutation_links",{}).values(): props.push_front("vault")
	for kind in props:
		if not candidates: break
		var key: Vector2i = candidates.pop_front()
		free.erase(key)
		piece.mutation_props.append([kind,key])
		candidates.sort_custom(func(a,b): return a.distance_squared_to(key)>b.distance_squared_to(key))
