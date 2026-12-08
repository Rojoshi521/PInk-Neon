extends RefCounted
## The map the player builds during a run: pieces (piece_builder.gd) on a grid. Grid spot
## (x, y) covers tiles x*6 .. x*6+5 along i and y*6 .. y*6+5 along j.
##
## A new piece attaches only next to the map, and only where it touches an open side: at least
## one 3-tile segment open on both sides of the join. No rotation - pieces face the way they
## were drawn.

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
	if pieces.has(spot):
		return false
	if pieces.is_empty():
		return true
	for j in JOINS:
		var n: Vector2i = spot + j[0]
		if pieces.has(n) and joined(piece, pieces[n], j[0]):
			return true
	return false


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


## Pieces offered after a round: 'count' pieces from different themes, each one that can
## attach somewhere on the map. Landmarks count as a theme of their own.
func offer(rng: RandomNumberGenerator, count := 3) -> Array:
	var themes := CellDB.themes()
	var order := themes.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var out := []
	for theme in order:
		if out.size() >= count:
			break
		for attempt in 6:
			var p := PieceBuilder.generate(theme, rng)
			if not p.is_empty() and (pieces.is_empty() or not spots_for(p).is_empty()):
				out.append(p)
				break
	return out
