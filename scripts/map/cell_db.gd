extends RefCounted

const Network = preload("res://scripts/map/cell_network.gd")
const BossCells = preload("res://scripts/map/boss_cells.gd")
const S3 := Vector2i(3, 3)    # square cell
const LI := Vector2i(6, 3)    # long cell running down-right
const LJ := Vector2i(3, 6)    # long cell running down-left
const BIG := Network.FULL
const THEMES := Network.THEMES
const Design = preload("res://scripts/map/cell_design.gd")
static var _cells: Array = []
static var _by_id := {}


static func all_cells() -> Array:
	if _cells.is_empty():
		_cells = Network.library()
		for cell in _cells:
			_by_id[cell.id] = cell
		for path in Design.files():
			var design := Design.read(path)
			if design and not design.live.is_empty() and not design.live.has("boss"):
				var cell: Dictionary = Network.full_size(design.live)
				if THEMES.has(cell.theme) and not _by_id.has(cell.id):
					_cells.append(cell)
					_by_id[cell.id] = cell
	return _cells


static func get_cell(id: String) -> Dictionary:
	if id.begins_with("boss/") and id.trim_prefix("boss/") in BossCells.SPECS:
		return BossCells.make(id.trim_prefix("boss/"))
	all_cells()
	return _by_id.get(id, {})


static func themes() -> Array:
	return THEMES.keys()


static func cells_of(theme: String, shape := "") -> Array:
	var out := []
	for c in all_cells():
		if c.theme == theme and (shape == "" or c.shape == shape):
			out.append(c)
	return out


static func shape_of(size: Vector2i) -> String:
	if size == BIG:
		return "landmark"
	if size == LI or size == LJ:
		return "long"
	return "square"


## The segments of a cell's sides: [{side, index, open}]. A 3-tile side has one segment, a
## full side two (index 0 starts at the top corner of that side).
static func segments(cell: Dictionary) -> Array:
	var out := []
	var size: Vector2i = cell.size
	for side in ["nw", "ne", "se", "sw"]:
		var length := size.y if side in ["nw", "se"] else size.x
		for k in length / 3:
			out.append({"side": side, "index": k, "open": is_open(cell, side, k)})
	return out


## The open stretches of one segment: [[from, to], ...] in tiles along it (0..3).
static func openings(cell: Dictionary, side: String, index: int) -> Array:
	var edges: Dictionary = cell.get("openings", {})
	return edges.get(side + str(index), [])


static func is_open(cell: Dictionary, side: String, index: int) -> bool:
	return not openings(cell, side, index).is_empty()
