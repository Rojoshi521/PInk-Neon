extends RefCounted
## The map the player builds during a run: pieces (piece_builder.gd) on a grid. Grid spot
## (x, y) covers tiles a square of PieceBuilder.SIZE tiles on each axis.
##
## Every touching edge must agree on height. Flat edges need a shared ground opening.

const CellDB = preload("res://scripts/map/cell_db.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")

## Neighbour offsets and which sides meet: [offset, my side, their side].
const JOINS := [
	[Vector2i(1, 0), "se", "nw"],
	[Vector2i(-1, 0), "nw", "se"],
	[Vector2i(0, 1), "sw", "ne"],
	[Vector2i(0, -1), "ne", "sw"],
]

var pieces := {}     # Vector2i -> piece dictionary


func place(piece: Dictionary, at: Vector2i) -> void:
	pieces[at] = piece


func has_piece(at: Vector2i) -> bool:
	return pieces.has(at)


## Do two pieces side by side (b at a + offset) join through an open segment?
static func joined(a: Dictionary, b: Dictionary, offset: Vector2i) -> bool:
	for j in JOINS:
		if j[0] == offset:
			var sides := CellDB.Network.SIDES
			var level := PieceBuilder.levels(a)[sides.find(j[1])]
			if level != PieceBuilder.levels(b)[sides.find(j[2])]:
				return false
			if level != "0":
				return true
			for k in 2:
				if PieceBuilder.overlap(PieceBuilder.segment_runs(a, j[1], k), PieceBuilder.segment_runs(b, j[2], k)):
					return true
	return false


## Where a piece could go: empty spots next to the map that it joins through an open side.
func spots_for(piece: Dictionary) -> Array:
	var out := []
	var seen := {}
	for at in pieces:
		for j in JOINS:
			var spot: Vector2i = at + j[0]
			if pieces.has(spot) or seen.has(spot):
				continue
			seen[spot] = true
			if can_attach(piece, spot):
				out.append(spot)
	return out


func can_attach(piece: Dictionary, spot: Vector2i) -> bool:
	# Keep expanded streets clear of the boss arena to the north.
	if spot.x + spot.y < -27 or pieces.has(spot):
		return false
	if pieces.is_empty():
		return true
	var touches := false
	for j in JOINS:
		var n: Vector2i = spot + j[0]
		if pieces.has(n):
			if not joined(piece, pieces[n], j[0]):
				return false
			touches = true
	return touches


## Open segments on the map's outer edge (not joined to a neighbour): [[spot, side, index]].
## The run puts a barrier across these until something is attached there.
func frontier(at: Vector2i) -> Array:
	var out := []
	var piece: Dictionary = pieces[at]
	for j in JOINS:
		if pieces.has(at + j[0]):
			continue
		for k in 2:
			if PieceBuilder.segment_open(piece, j[1], k):
				out.append([at, j[1], k])
	return out


## Every piece can be reached from the first one through joined sides.
func all_connected() -> bool:
	if pieces.is_empty():
		return true
	var start: Vector2i = pieces.keys()[0]
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var a: Vector2i = queue.pop_front()
		for j in JOINS:
			var b: Vector2i = a + j[0]
			if pieces.has(b) and not seen.has(b) and joined(pieces[a], pieces[b], j[0]):
				seen[b] = true
				queue.append(b)
	return seen.size() == pieces.size()


## Tile (i, j) of a grid spot's top corner.
static func tile_origin(at: Vector2i) -> Vector2i:
	return at * PieceBuilder.SIZE


## Roll once per available site so changing selection never rerolls a card.
func site_offers(rng: RandomNumberGenerator, near: Vector2i, station := "") -> Dictionary:
	var sites := {}
	var boundary := {}
	for at in pieces:
		for j in JOINS:
			var spot: Vector2i = at + j[0]
			if not pieces.has(spot):
				boundary[spot] = true
	var ordered := boundary.keys()
	ordered.sort_custom(func(a,b): return a.distance_squared_to(near) < b.distance_squared_to(near))
	for spot in ordered:
		# Favor a continuous street at ground level and level avenues on
		# raised districts. Matching the actual neighboring ports still wins.
		var roll := rng.randi_range(0,9)
		var style := 3 if roll < 6 else (1 if roll < 9 else 0)
		var cards := offer(rng, 1, near, spot, style)
		if cards.is_empty():
			continue
		for card in cards:
			card.seed = rng.randi()
			if station != "" and CellDB.get_cell(card.cells[0].id).has("station_slot"):
				card.station = station
		sites[spot] = cards
	return sites


func offer(rng: RandomNumberGenerator, count := 3, near := Vector2i.ZERO, only = null, first_style := 0) -> Array:
	var raised := []
	var street := []
	var seen := {}
	for at in pieces:
		for j in JOINS:
			var spot: Vector2i = at + j[0]
			if only != null and spot != only:
				continue
			if pieces.has(spot) or seen.has(spot):
				continue
			seen[spot] = true
			var high := false
			for side in JOINS:
				var neighbor: Vector2i = spot + side[0]
				if pieces.has(neighbor):
					var code := PieceBuilder.levels(pieces[neighbor])
					if code[CellDB.Network.SIDES.find(side[2])] != "0":
						high = true
			if high:
				raised.append(spot)
			else:
				street.append(spot)
	if pieces.is_empty():
		street.append(Vector2i.ZERO)
	for group in [raised, street]:
		PieceBuilder._shuffle(group, rng)
		group.sort_custom(func(a,b): return a.distance_squared_to(near) < b.distance_squared_to(near))
	var spots := raised + street
	var out := []
	if spots.is_empty():
		return out
	var used := {}
	var pool := CellDB.all_cells().duplicate()
	PieceBuilder._shuffle(pool, rng)
	for index in count:
		var k := (index+first_style)%3
		var chosen := {}
		var best := INF
		# Save dense junctions for sites that actually need multiple links.
		var target: int = [2, 1, 0][k]
		if first_style == 3:
			target = 0
		for offset in spots.size():
			var first := k if k != 2 or street.is_empty() else raised.size()
			var spot: Vector2i = spots[(first + offset) % spots.size()]
			var neighbors := []
			if only != null:
				for j in JOINS:
					if pieces.has(spot+j[0]):
						neighbors.append(pieces[spot+j[0]].get("base_level",0))
			for cell in pool:
				if used.has(cell.theme) or cell.size != CellDB.BIG:
					continue
				var score := absi(cell.get("signature","0000").count("1") - target) + offset * 2
				if cell.has("base_level"):
					var base: int = cell.base_level
					var flat: bool = cell.levels == str(base).repeat(4)
					# At a raised exit offer a level district and an uphill
					# route before another bridge. Streets get a direct ascent.
					if base > 0:
						# Continue a level avenue when possible. Only the junction
						# roll can start a new upper district off a single curb.
						score = offset*2 + (-3 if (k == 0 and flat) or (k == 1 and not flat) else 1)
						if first_style == 0 and flat and neighbors.size()==1:
							score -= 3
						if k == 1 and base == 4 and "6" in cell.levels:
							score -= 1
						if k == 1 and not flat:
							for j in JOINS:
								if pieces.has(spot-j[0]) and int(cell.levels[CellDB.Network.SIDES.find(j[1])]) > base:
									score -= 2
					elif base == 0 and k == 1 and cell.get("access_rise",0)<=2:
						score = offset*2 - 1
				# Matching the bridge height alone can still leave a wall at
				# street level. Prefer neighbors sharing the lower crossing too.
				for base in neighbors:
					if base != cell.get("base_level",0): score += 5
				if score >= best:
					continue
				var candidate := PieceBuilder.from_cell(cell)
				if can_attach(candidate, spot):
					chosen = candidate
					chosen["site"] = spot
					best = score
			if best <= (offset + 1) * 2:
				break
		if not chosen.is_empty():
			out.append(chosen)
			used[chosen.theme] = true
	return out
