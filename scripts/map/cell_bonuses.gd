extends RefCounted
## Locations are independent of the block's structural theme and exit geometry.
## Resolve the whole footprint against a read-only copy of the occupied grid.
const Layout = preload("res://scripts/map/map_layout.gd")
const Expansion = preload("res://scripts/map/city_expansion.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const COMMERCIAL := ["Arcade","Casino","Nightclub","Market"]
const PAIRS := {
	"solvent":["Chemical Refinery","Water","Fast dash recharge + light resistance • 16s"],
	"distill":["Chemical Refinery","Fuel Depot","Rapid fire + speed • 16s"],
	"coolant":["Cryogenic Storage","Chemical Refinery","Fast dash recharge + rapid fire • 16s"],
	"permafrost":["Cryogenic Storage","Cold Storage","Light resistance + speed • 16s"],
	"voltage":["Power Substation","Power plant","Rapid fire + light resistance • 16s"],
	"switchyard":["Power Substation","Reactor District","Rapid fire + fast dash recharge • 16s"],
	"recycler":["Waste Processing Plant","Scrapyard","Speed + fast dash recharge • 16s"],
	"compost":["Waste Processing Plant","Hydroponics Laboratory","Speed + light resistance • 16s"],
	"irrigation":["Hydroponics Laboratory","Water","Light resistance + fast dash recharge • 16s"],
	"pipeline":["Fuel Depot","Refinery","Speed + rapid fire • 16s"],
	"magnet":["Magnetic Foundry","Factory","Rapid fire + light resistance • 16s"],
	"fusion":["Magnetic Foundry","Reactor District","Speed + fast dash recharge • 16s"],
	"jackpot":["Arcade","Casino","25% chance of +25 Scrap per city chest"],
	"power":["Power plant","Street","Two powered streetlights"],
	"clinic":["Hospital","Residential","Healing station • 25% HP per round"],
	"cable":["Rooftop","Rooftop","Direct rooftop zip line"],
	"metro":["Subway","Subway","Fast travel • both stations discovered"],
	"salvage":["Factory","Warehouse","+3 Scrap per enemy drop"],
	"pink":["Nightclub","Arcade","Two extra pink lights"],
	"garden":["Park","Water","Regenerative garden • 5% HP/s"],
	"express":["Street","Subway","Speed + fast dash recharge • 18s"],
	"fair":["Street","Market","+15 Scrap on placement"],
	"watch":["Residential","Street","+50 overshield • 20s"],
	"overdrive":["Power plant","Factory","Rapid fire • 18s"],
	"wellness":["Hospital","Park","+12 max HP for the run"],
	"hydro":["Water","Power plant","Light resistance + fast dash recharge • 18s"],
	"wholesale":["Warehouse","Market","Clear in 20s for +30 Scrap"],
	"skybar":["Nightclub","Rooftop","Speed + light resistance • 18s"],
	"stakes":["Nightclub","Casino","Clear without a hit for +40 Scrap"],
	"greenway":["Park","Residential","Two extra green lights"],
	"relief":["Hospital","Warehouse","Rare chip • once per run"],
	"prototype":["Factory","Arcade","+1 equipment level or a rare chip at L3 • once"],
	"retool":["Scrapyard","Factory","+1 equipment level or a rare chip at L3 • once"],
	"reclaim":["Scrapyard","Refinery","+22 Scrap on placement"],
	"ignition":["Refinery","Power plant","Speed + rapid fire • 16s"],
	"reserve":["Refinery","Warehouse","+60 overshield • 20s"],
	"stockpile":["Cold Storage","Warehouse","Rare chip • once per run"],
	"coldfront":["Cold Storage","Water","Rapid fire + light resistance • 16s"],
	"hotfix":["Data Center","Arcade","Rapid fire + fast dash recharge • 16s"],
	"uplink":["Data Center","Observatory","+25 Scrap on placement"],
	"antidote":["Botanical Lab","Hospital","Heal 30% HP at wave start"],
	"nursery":["Botanical Lab","Park","+15 max HP for the run"],
	"orbit":["Observatory","Rooftop","Rare chip • once per run"],
	"guidance":["Observatory","Street","Speed + fast dash recharge • 20s"],
	"shops":["Commercial","Commercial","Shopping district • chips and fence"],
}
# Name, three distinct connected locations, reward, shared rim colour.
const TRIOS := {
	"lightspeed":["Fast Breeder",["Power Substation","Reactor District","Magnetic Foundry"],"Rapid fire + fast dash recharge • first 8s of each city wave","ff7853"],
	"biofilter":["Closed Loop",["Waste Processing Plant","Hydroponics Laboratory","Water"],"Light resistance + speed • first 8s of each city wave","77ffc2"],
	"coldfusion":["Deep Freeze",["Cryogenic Storage","Chemical Refinery","Water"],"Fast dash recharge + light resistance • first 8s of each city wave","75dcff"],
	"octane":["High Octane",["Fuel Depot","Chemical Refinery","Refinery"],"Rapid fire + speed • first 8s of each city wave","ff9948"],
	"vegas":["Neon Vegas",["Arcade","Casino","Nightclub"],"Guaranteed legendary in the next city chest","ff58b5"],
	"greenbelt":["Green Belt",["Park","Residential","Hospital"],"Heal 15% HP at every city wave start","60feba"],
	"skyline":["Skyline Express",["Street","Subway","Rooftop"],"Fast dash recharge • first 8s of each city wave","65cfff"],
	"foundry":["Neon Foundry",["Factory","Warehouse","Power plant"],"Rapid fire • first 8s of each city wave","ff864f"],
	"stormgrid":["Storm Grid",["Water","Power plant","Street"],"Light resistance • first 10s of each city wave","bb91ff"],
	"nightmarket":["Night Market",["Market","Warehouse","Subway"],"Rare chip + 30 Scrap on placement","ffd04f"],
	"circuit":["Salvage Circuit",["Scrapyard","Factory","Refinery"],"+8 Scrap at every city wave start","ffae5c"],
	"afterburn":["Afterburn",["Refinery","Power plant","Warehouse"],"Speed boost • first 10s of each city wave","ff6040"],
	"coldchain":["Cold Chain",["Cold Storage","Water","Warehouse"],"+35 overshield • first 12s of each city wave","99edff"],
	"ghostnet":["Ghost Network",["Data Center","Arcade","Observatory"],"Restore 30 shield at every city wave start","a38aff"],
	"lifesupport":["Life Support",["Botanical Lab","Hospital","Park"],"+30 max HP for the run","9cff82"],
	"orbital":["Orbital Relay",["Observatory","Rooftop","Street"],"Rare chip + 40 Scrap on placement","779bff"],
}
const ONCE := ["jackpot","salvage","wellness","relief","prototype","retool","stockpile","nursery","orbit"]
const OPENERS := {
	"solvent":{"cooldown":16.,"light":16.},
	"distill":{"gun":16.,"speed":16.},
	"coolant":{"cooldown":16.,"gun":16.},
	"permafrost":{"light":16.,"speed":16.},
	"voltage":{"gun":16.,"light":16.},
	"switchyard":{"gun":16.,"cooldown":16.},
	"recycler":{"speed":16.,"cooldown":16.},
	"compost":{"speed":16.,"light":16.},
	"irrigation":{"light":16.,"cooldown":16.},
	"pipeline":{"speed":16.,"gun":16.},
	"magnet":{"gun":16.,"light":16.},
	"fusion":{"speed":16.,"cooldown":16.},
	"lightspeed":{"gun":8.,"cooldown":8.},
	"biofilter":{"light":8.,"speed":8.},
	"coldfusion":{"cooldown":8.,"light":8.},
	"octane":{"gun":8.,"speed":8.},
	"express":{"speed":18.,"cooldown":18.}, "overdrive":{"gun":18.},
	"hydro":{"light":18.,"cooldown":18.}, "skybar":{"speed":18.,"light":18.},
	"skyline":{"cooldown":8.}, "foundry":{"gun":8.}, "stormgrid":{"light":10.},
	"ignition":{"speed":16.,"gun":16.}, "coldfront":{"gun":16.,"light":16.},
	"hotfix":{"gun":16.,"cooldown":16.}, "afterburn":{"speed":10.},
	"guidance":{"speed":20.,"cooldown":20.},
}
const TIERS := {
	"Common":["bdc7e0","Standard combat"],
	"Uncommon":["65f7bd","Extra grind rail or underground access"],
	"Rare":["72dcff","Flux field • gravity reverses every 2s"],
	"Epic":["d09aff","Supply drop • Choose one of three packages"],
	"Legendary":["ffd470","Star Arcade • +30 max HP for this run"],
	"Corrupted":["ff685f","Two extra elites • +80 Scrap on clear"],
}
const LOCATIONS := ["Arcade","Casino","Power plant","Street","Hospital","Residential",
	"Rooftop","Subway","Factory","Warehouse","Nightclub","Park","Water","Market",
	"Scrapyard","Refinery","Cold Storage","Data Center","Botanical Lab","Observatory",
	"Chemical Refinery","Fuel Depot","Cryogenic Storage","Power Substation","Reactor District","Waste Processing Plant","Hydroponics Laboratory","Magnetic Foundry"]


static func adjacent(grid: Dictionary, at: Vector2i) -> Array:
	var result := []
	for join in Layout.JOINS:
		var other: Vector2i = at + join[0]
		if grid.has(other) and Layout.joined(grid[at],grid[other],join[0]):
			result.append(other)
	return result


static func partners(location: String) -> Dictionary:
	var out := {}
	for key in PAIRS:
		var pair: Array = PAIRS[key]
		if location == pair[0]:
			out[pair[1]] = key
		elif location == pair[1]:
			out[pair[0]] = key
	return out


static func title(key: String) -> String:
	if TRIOS.has(key):
		return TRIOS[key][0]
	return "Commercial chain" if key=="shops" else PAIRS[key][0]+" + "+PAIRS[key][1]


static func reward(key: String) -> String:
	return TRIOS[key][2] if TRIOS.has(key) else PAIRS[key][2]


static func pool_for(part: Dictionary) -> Array:
	var pool := LOCATIONS.duplicate()
	var cell := Builder.CellDB.get_cell(part.cells[0].id)
	if part.base_level==0 and (cell.has("base_level") or Builder.levels(part)=="0000"):
		pool.erase("Rooftop")
	return pool


static func roll(grid: Dictionary, card: Dictionary, favor_match: bool):
	var rng := RandomNumberGenerator.new()
	rng.seed = card.seed ^ 0x4ce11
	var score := rng.randi_range(0,99)
	var rarity := "Common" if score<50 else ("Uncommon" if score<76 else ("Rare" if score<93 else "Epic"))
	match card.kind:
		"Landmark": rarity = "Legendary"
		"Risk and reward": rarity = "Corrupted"
		"Sanctuary": rarity = "Rare"
	for part in Expansion.blocks(card):
		part.rarity = rarity
		match part.kind:
			"Landmark": part.location = "Arcade"
			"Risk and reward": part.location = "Warehouse"
			"Sanctuary": part.location = "Hospital"
			"Mega": part.location = ["Factory","Market","Nightclub","Residential"][part.sector]
			"Corridor","Intersection": part.location = "Street"
			_:
				var pool := pool_for(part)
				var cell := Builder.CellDB.get_cell(part.cells[0].id)
				if cell.get("handmade",false):
					part.location = "Custom"
					part.rarity = "Common"
					continue
				var matches := []
				if favor_match:
					for join in Layout.JOINS:
						var near: Dictionary = grid.get(part.site+join[0],{})
						for name in partners(near.get("location","")):
							if name in pool:
								matches.append(name)
				if matches:
					pool = matches
				part.location = pool[rng.randi() % pool.size()]


static func _duplicate_offer(card: Dictionary, shown: Dictionary) -> bool:
	if card.chains.keys().any(func(key): return shown.has(key)):
		return true
	return not card.unlocks.is_empty() and card.unlocks.all(func(key): return shown.has(key))


# Preserve the rolled geometry, rarity and machines. Improve up to two
# nearby sites, scoring the actual connected footprint rather than a type
# alone. The stable tie break never advances terrain, event or combat RNG.
static func deal(grid: Dictionary, sites: Dictionary, active: Dictionary, counts: Dictionary):
	var shown := {}
	var quota := 1 if sites.size()<5 else 2
	for cards in sites.values():
		var card: Dictionary = cards[0]
		roll(grid,card,false)
		resolve(grid,card,active)
		if card.kind=="Standard" and card.location!="Custom" and (quota>0 or _duplicate_offer(card,shown)):
			var best := -1 if _duplicate_offer(card,shown) else 0
			var best_name: String = card.location
			var pool := pool_for(card)
			for i in pool.size():
				var location: String = pool[(card.seed+i)%pool.size()]
				card.location = location
				resolve(grid,card,active)
				if _duplicate_offer(card,shown):
					continue
				if quota<=0:
					best_name = location
					break
				var score := 0
				for key in card.unlocks:
					if shown.has(key):
						continue
					var uses: int = counts.get(key,0)
					score += 3000 if TRIOS.has(key) else (1000 if uses==0 else 200/(uses+1))
				if score>0:
					score += posmod(hash([card.seed,location]),37)
				if score>best:
					best = score
					best_name = location
			card.location = best_name
			resolve(grid,card,active)
		if card.unlocks.any(func(key): return not shown.has(key)):
			quota -= 1
		for key in card.unlocks:
			shown[key] = true


# A connected three-cell set is a path. The new block can be the middle
# or either end. All links must be actual open, height-compatible exits.
static func _trios(grid: Dictionary, part: Dictionary, neighbors: Array, card: Dictionary, active: Dictionary):
	for key in TRIOS:
		var recipe: Array = TRIOS[key][1]
		if active.has(key) or card.chains.has(key) or part.location not in recipe:
			continue
		var linked := false
		for at in neighbors:
			var second: String = grid[at].get("location","")
			if second==part.location or second not in recipe:
				continue
			linked = true
			var missing := recipe.duplicate()
			missing.erase(part.location)
			missing.erase(second)
			var hint := "%s   2/3   •   Add %s" % [title(key),missing[0]]
			for end in neighbors+adjacent(grid,at):
				if grid[end].get("location","")==missing[0]:
					card.chains[key] = [part.site,at,end]
					part.perks[key] = true
					card.potential.erase(hint)
					break
			if card.chains.has(key):
				break
			if hint not in card.potential:
				card.potential.push_front(hint)
		if not linked:
			var rest := recipe.duplicate()
			rest.erase(part.location)
			card.potential.append("%s   1/3   •   %s" % [title(key)," + ".join(rest)])


static func resolve(existing: Dictionary, card: Dictionary, active: Dictionary):
	var grid := existing.duplicate()
	var parts := Expansion.blocks(card)
	for part in parts:
		grid[part.site] = part
		part.perks = {}
	card.unlocks = []
	card.chains = {}
	card.potential = []
	for part in parts:
		var offers := partners(part.location)
		var neighbors := adjacent(grid,part.site)
		_trios(grid,part,neighbors,card,active)
		for other in neighbors:
			var name: String = grid[other].get("location","")
			if name in offers:
				var key: String = offers[name]
				if key in ONCE and active.has(key):
					continue
				part.perks[key] = true
		for name in offers:
			var key: String = offers[name]
			if not part.perks.has(key) and not active.has(key):
				var hint := "%s + %s   /   %s" % [part.location,name,PAIRS[key][2]]
				if not card.potential.has(hint):
					card.potential.append(hint)
		if part.location in COMMERCIAL:
			var chain := [part.site]
			var has_shops := false
			var i := 0
			while i < chain.size():
				var at: Vector2i = chain[i]
				i += 1
				if grid[at].get("perks",{}).has("shops"):
					has_shops = true
					break
				for other in adjacent(grid,at):
					if other not in chain and grid[other].get("location") in COMMERCIAL:
						chain.append(other)
			if not has_shops and chain.size()>=3:
				part.perks.shops = true
			elif not has_shops:
				var hint := "Commercial chain   %d / 3   •   Link Arcade, Casino, Nightclub or Market" % chain.size()
				if not card.potential.has(hint):
					card.potential.append(hint)
		for key in part.perks:
			if key not in card.unlocks:
				card.unlocks.append(key)


static func tier_text(card: Dictionary) -> String:
	if card.rarity=="Common" and card.kind!="Standard":
		return card.layout
	if card.rarity=="Uncommon" and card.has("traversal_bonus"):
		return card.traversal_bonus
	if card.kind=="Sanctuary":
		return "Peaceful stop • heal 50% and shop"
	return TIERS[card.rarity][1]
