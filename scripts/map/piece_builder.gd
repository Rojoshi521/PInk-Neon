extends RefCounted
## Map pieces: 6 x 6 tiles, filled with cells from one theme (docs/map_cells.md):
## 4 squares, or 1 long + 2 squares, or 2 longs, or 1 landmark.
##
## A piece is only offered if it works: every cell can be reached from every other through open
## sides, it has at least one light and some cover, and it has an open outer side to attach by.
##
##   var piece := PieceBuilder.generate("alley", rng)    # {theme, layout, cells: [{id, at}]}
##   var node := PieceBuilder.build(piece, seed)          # put it in the map's World node
##
## Piece sides are cut into 3-tile segments like cell sides: "nw0", "nw1", "ne0", ... (index 0
## at the top corner of that side).

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const Rim = preload("res://scripts/map/city_rim.gd")

const SIZE := 6
const LAYOUTS := [
	{"name": "4 squares", "slots": [["square", Vector2i(0, 0)], ["square", Vector2i(3, 0)], ["square", Vector2i(0, 3)], ["square", Vector2i(3, 3)]]},
	{"name": "long + 2 squares (long at the back)", "slots": [["long_i", Vector2i(0, 0)], ["square", Vector2i(0, 3)], ["square", Vector2i(3, 3)]]},
	{"name": "long + 2 squares (long at the front)", "slots": [["square", Vector2i(0, 0)], ["square", Vector2i(3, 0)], ["long_i", Vector2i(0, 3)]]},
	{"name": "long + 2 squares (long on the left)", "slots": [["long_j", Vector2i(0, 0)], ["square", Vector2i(3, 0)], ["square", Vector2i(3, 3)]]},
	{"name": "long + 2 squares (long on the right)", "slots": [["square", Vector2i(0, 0)], ["square", Vector2i(0, 3)], ["long_j", Vector2i(3, 0)]]},
	{"name": "2 longs (across)", "slots": [["long_i", Vector2i(0, 0)], ["long_i", Vector2i(0, 3)]]},
	{"name": "2 longs (side by side)", "slots": [["long_j", Vector2i(0, 0)], ["long_j", Vector2i(3, 0)]]},
	{"name": "landmark", "slots": [["landmark", Vector2i(0, 0)]]},
]
const TRIES := 400


## A random valid piece from a theme (empty dictionary if none could be made).
static func generate(theme: String, rng: RandomNumberGenerator) -> Dictionary:
	var rule: Dictionary = CellDB.THEME_RULES.get(theme, {})
	var layouts := []
	for lay in LAYOUTS:
		if _layout_possible(theme, rule, lay):
			layouts.append(lay)
	if layouts.is_empty():
		return {}
	for attempt in TRIES:
		var lay: Dictionary = layouts[rng.randi() % layouts.size()]
		var piece := _fill(theme, rule, lay, rng)
		if not piece.is_empty() and problems(piece).is_empty():
			return piece
	return {}


static func _pool(theme: String, kind: String) -> Array:
	match kind:
		"square":
			return CellDB.cells_of(theme, "square")
		"landmark":
			return CellDB.cells_of(theme, "landmark")
		"long_i":
			return CellDB.cells_of(theme, "long").filter(func(c): return c.size == CellDB.LI)
		"long_j":
			return CellDB.cells_of(theme, "long").filter(func(c): return c.size == CellDB.LJ)
	return []


static func _layout_possible(theme: String, rule: Dictionary, lay: Dictionary) -> bool:
	var own := false
	for slot in lay.slots:
		if not _pool(theme, slot[0]).is_empty():
			own = true
		elif not rule.has("filler") or _pool(rule.filler, slot[0]).is_empty():
			return false
	return own


static func _fill(theme: String, rule: Dictionary, lay: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var cells := []
	var used := {}
	var own := 0
	var max_own: int = rule.get("max", 99)
	var slots: Array = lay.slots.duplicate()
	# themes with a cap (Gutted Rooms) get at least one of their own, the rest from the filler
	var own_target := max_own
	if rule.has("filler"):
		own_target = 1 + rng.randi() % max_own
	var order := range(slots.size())
	_shuffle(order, rng)
	var take_own := {}
	for k in order:
		if take_own.size() < own_target and not _pool(theme, slots[k][0]).is_empty():
			take_own[k] = true
	for k in slots.size():
		var kind: String = slots[k][0]
		var pool := _pool(theme, kind) if (take_own.has(k) or not rule.has("filler")) else _pool(rule.filler, kind)
		var choices := pool.filter(func(c): return not used.has(c.id))
		if choices.is_empty():
			choices = pool
		if choices.is_empty():
			return {}
		var c: Dictionary = choices[rng.randi() % choices.size()]
		used[c.id] = true
		if c.theme == theme:
			own += 1
		cells.append({"id": c.id, "at": slots[k][1]})
	if own > max_own or (rule.has("filler") and own == 0):
		return {}
	return {"theme": theme, "layout": lay.name, "cells": cells}


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## What's wrong with a piece (empty = it can be offered).
static func problems(piece: Dictionary) -> Array:
	var out := []
	var cells := _resolve(piece)
	# fills the 6 x 6 exactly, no overlaps
	var covered := {}
	for pc in cells:
		var s: Vector2i = pc.cell.size
		for j in s.y:
			for i in s.x:
				var t: Vector2i = pc.at + Vector2i(i, j)
				if t.x < 0 or t.y < 0 or t.x >= SIZE or t.y >= SIZE:
					out.append("%s sticks out of the piece" % pc.cell.id)
				elif covered.has(t):
					out.append("%s overlaps %s" % [pc.cell.id, covered[t]])
				covered[t] = pc.cell.id
	if covered.size() != SIZE * SIZE:
		out.append("the piece isn't filled (%d of 36 tiles)" % covered.size())
	# every cell reachable from every other through open shared sides
	if cells.size() > 1:
		var seen := {0: true}
		var queue := [0]
		while not queue.is_empty():
			var a: int = queue.pop_front()
			for b in cells.size():
				if not seen.has(b) and _joined(cells[a], cells[b]):
					seen[b] = true
					queue.append(b)
		if seen.size() < cells.size():
			var cut := []
			for b in cells.size():
				if not seen.has(b):
					cut.append(cells[b].cell.id)
			out.append("cut off inside the piece: " + ", ".join(cut))
	var lights := 0
	var cover := 0
	for pc in cells:
		var lc := light_and_cover(pc.cell)
		lights += lc.x
		cover += lc.y
	if lights == 0:
		out.append("no light")
	if cover == 0:
		out.append("no cover")
	if open_segments(piece).is_empty():
		out.append("no open side to attach by")
	return out


static func _resolve(piece: Dictionary) -> Array:
	var out := []
	for c in piece.cells:
		out.append({"cell": CellDB.get_cell(c.id), "at": c.at})
	return out


## Lights and cover in a cell, from its prop list.
static func light_and_cover(cell: Dictionary) -> Vector2i:
	var lights := 0
	var cover := 0
	for pr in cell.props:
		var what: String = pr[0]
		if CellBuilder.LIGHT_PROPS.has(what):
			lights += 1
		if CellBuilder.COVER_PROPS.has(what) or what.begins_with("city:"):
			cover += 1
		elif what.begins_with("t:") or what.begins_with("p:"):
			if not CellBuilder.FLAT.has(what.get_file()):
				cover += 1
	return Vector2i(lights, cover)


## Openings of two neighbouring sides must overlap by this much (tiles) for people to cross.
const MIN_OVERLAP := 0.75


# The 3-tile segments along one side of a placed cell: [{from, runs}], 'from' = where the segment
# starts along the side (piece tiles), runs = its open stretches [a, b] in piece tiles.
static func _side_segments(pc: Dictionary, side: String) -> Array:
	var cell: Dictionary = pc.cell
	var at: Vector2i = pc.at
	var s: Vector2i = cell.size
	var out := []
	var along := s.y if side in ["nw", "se"] else s.x
	var base := at.y if side in ["nw", "se"] else at.x
	for k in along / 3:
		var from := base + 3 * k
		var runs := []
		for r in CellDB.openings(cell, side, k):
			runs.append([from + r[0], from + r[1]])
		out.append({"from": from, "runs": runs})
	return out


## Do two lists of open stretches overlap enough to walk through?
static func overlap(ra: Array, rb: Array) -> bool:
	for a in ra:
		for b in rb:
			if minf(a[1], b[1]) - maxf(a[0], b[0]) >= MIN_OVERLAP - 0.01:
				return true
	return false


# Do two placed cells share a side where their openings meet?
static func _joined(a: Dictionary, b: Dictionary) -> bool:
	var sa: Vector2i = a.cell.size
	var sb: Vector2i = b.cell.size
	var pairs := []
	if a.at.x + sa.x == b.at.x:
		pairs.append(["se", "nw"])
	if b.at.x + sb.x == a.at.x:
		pairs.append(["nw", "se"])
	if a.at.y + sa.y == b.at.y:
		pairs.append(["sw", "ne"])
	if b.at.y + sb.y == a.at.y:
		pairs.append(["ne", "sw"])
	for p in pairs:
		for x in _side_segments(a, p[0]):
			for y in _side_segments(b, p[1]):
				if x.from == y.from and overlap(x.runs, y.runs):
					return true
	return false


## The piece's own outer segments that are open: ["nw0", "ne1", ...].
static func open_segments(piece: Dictionary) -> Array:
	var out := []
	for side in ["nw", "ne", "se", "sw"]:
		for k in 2:
			if segment_open(piece, side, k):
				out.append(side + str(k))
	return out


static func segment_open(piece: Dictionary, side: String, index: int) -> bool:
	return not segment_runs(piece, side, index).is_empty()


## The open stretches of one outer segment of the piece (side nw/ne/se/sw, index 0 or 1 from the
## top corner), as [a, b] in tiles along that side of the piece (0..6).
static func segment_runs(piece: Dictionary, side: String, index: int) -> Array:
	var from := 3 * index
	for pc in _resolve(piece):
		var at: Vector2i = pc.at
		var s: Vector2i = pc.cell.size
		var on_side := false
		match side:
			"nw": on_side = at.x == 0
			"ne": on_side = at.y == 0
			"se": on_side = at.x + s.x == SIZE
			"sw": on_side = at.y + s.y == SIZE
		if not on_side:
			continue
		for seg in _side_segments(pc, side):
			if seg.from == from:
				return seg.runs
	return []


## Builds a piece: a node holding its cells (each placed at its tile offset).
static func build(piece: Dictionary, seed := 0) -> Node2D:
	var root := Node2D.new()
	root.name = "Piece"
	root.y_sort_enabled = true
	root.set_meta("container", true)
	root.set_meta("piece", piece)
	var rim := Rim.new()
	rim.name = "Rim"
	rim.z_index = -8
	rim.corners = outline()
	root.add_child(rim)
	var k := 0
	for c in piece.cells:
		k += 1
		var cell := CellDB.get_cell(c.id)
		var node := CellBuilder.build(cell, seed + k * 101)
		node.position = CellBuilder.tile_pos(c.at.x, c.at.y)
		root.add_child(node)
	return root


## The piece's outline on the floor (local pixels).
static func outline() -> PackedVector2Array:
	return CellBuilder.outline(Vector2i(SIZE, SIZE))
