extends RefCounted
## Locations are independent of the block's structural theme and exit geometry.
## Resolve the whole footprint against a read-only copy of the occupied grid.
const Layout = preload("res://scripts/map/map_layout.gd")
const Expansion = preload("res://scripts/map/city_expansion.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const COMMERCIAL := ["Arcade","Casino","Nightclub","Market"]
const PAIRS := {
	"jackpot":["Arcade","Casino","25% chance of +25 Scrap per city chest"],
	"power":["Power plant","Street","Two powered streetlights"],
	"clinic":["Hospital","Residential","Healing station • 25% HP per round"],
	"cable":["Rooftop","Rooftop","Direct rooftop zip line"],
	"metro":["Subway","Subway","Fast travel • both stations discovered"],
	"salvage":["Factory","Warehouse","+3 Scrap per enemy drop"],
	"pink":["Nightclub","Arcade","Two extra pink lights"],
	"garden":["Park","Water","Regenerative garden • 5% HP/s"],
	"shops":["Commercial","Commercial","Shopping district • chips and fence"],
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
	"Rooftop","Subway","Factory","Warehouse","Nightclub","Park","Water","Market"]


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
				var pool := LOCATIONS.duplicate()
				var cell := Builder.CellDB.get_cell(part.cells[0].id)
				if cell.get("handmade",false):
					part.location = "Custom"
					part.rarity = "Common"
					continue
				if part.base_level == 0 and (cell.has("base_level") or Builder.levels(part)=="0000"):
					pool.erase("Rooftop")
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


static func resolve(existing: Dictionary, card: Dictionary, active: Dictionary):
	var grid := existing.duplicate()
	var parts := Expansion.blocks(card)
	for part in parts:
		grid[part.site] = part
		part.perks = {}
	card.unlocks = []
	card.potential = []
	for part in parts:
		var offers := partners(part.location)
		var neighbors := adjacent(grid,part.site)
		for other in neighbors:
			var name: String = grid[other].get("location","")
			if name in offers:
				var key: String = offers[name]
				if key in ["jackpot","salvage"] and active.has(key):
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
