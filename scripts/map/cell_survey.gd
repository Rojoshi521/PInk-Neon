extends RefCounted
## Shared by the workshop and cell tests. Measure exits using real physics in
## the cell's own world, with no neighbouring cells or actors in the way.
const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const Grid = preload("res://tests/floor_grid.gd")
const PER_TILE := Grid.PER_TILE
const PLAYER_RADIUS := Grid.PLAYER_RADIUS
const MIN_GAP := 6                  # a gap this many samples wide (0.75 tile) somewhere along a side
const POCKET := 13                  # cut-off floor this big (samples, = 0.2 tile) is checked
const SPLIT := 96                   # cut-off floor this big (1.5 tiles) means the cell is split: fails
const GROUND_MASK := Grid.GROUND_MASK
const MIN_SPACE := {"square": 0.40, "long": 0.40, "landmark": 0.25, "boss": 0.55}
const MAX_OVERHANG := 0.4

var world: Node2D
var keep_off: StaticBody2D
var g: Grid
var start := -1
var space := 0.0
var fails := []
var notes := []
var open_text := []
var targets := []
var measured := {}


func inspect(cell: Dictionary, node: Node2D, park := Callable()) -> void:
	world = node.get_parent()
	var tree := world.get_tree()
	var info: Dictionary = node.get_meta("info")
	# ---- build
	for e in info.errors:
		fails.append(["build", e])
	# ---- inside
	for o in info.overhang:
		var label: String = o[0]
		if CellBuilder._is_line(label):
			continue
		if o[1] > MAX_OVERHANG:
			fails.append(["inside", "%s is %d%% outside" % [label, int(o[1] * 100)]])
	# ---- floor samples
	# walking on the ground keeps off stairs entirely (as enemy pathfinding does): stepping onto
	# their bottom steps would start a climb. The player doesn't bump into this (layer 4 only).
	keep_off = StaticBody2D.new()
	keep_off.collision_layer = 4
	keep_off.collision_mask = 0
	for w in tree.get_nodes_in_group("walkable"):
		if node.is_ancestor_of(w):
			for poly in w.nav_obstructions():
				var cp := CollisionPolygon2D.new()
				cp.polygon = poly
				keep_off.add_child(cp)
	world.add_child(keep_off)
	# for the floor inside the cell, assume the worst about the neighbours: a wall right against
	# every side, so no route inside the cell relies on squeezing past across its edge. Taken
	# away again before the sides themselves are measured.
	var ring := Grid.ring_body(Vector2i.ZERO, cell.size)
	world.add_child(ring)
	await tree.physics_frame
	g = Grid.new(cell.size, world.get_world_2d().direct_space_state)
	if park.is_valid():
		await park.call()
	else:
		await tree.physics_frame
	g.scan()
	# usable floor: where a player fits on the ground, plus stairs, ramps and landings (you stand
	# on those too); not counting the outermost row of samples, which depends on next door
	var mine := []
	for w in tree.get_nodes_in_group("walkable"):
		if node.is_ancestor_of(w):
			mine.append(w)
	var usable := 0
	var total := 0
	for jj in range(1, g.nj - 1):
		for ii in range(1, g.ni - 1):
			var k := jj * g.ni + ii
			total += 1
			if g.free[k] == 1:
				usable += 1
			else:
				for w in mine:
					if w.height_at(g.world_at(k)) >= 0.0:
						usable += 1
						break
	space = float(usable) / maxf(total, 1)
	if space < MIN_SPACE[cell.shape]:
		fails.append(["space", "only %d%% of the floor is walkable" % int(space * 100)])
	# ---- spot
	start = g.nearest_free(cell.spot)
	if not g.free_at(g.index_of(cell.spot)):
		var sug := g.tile_at(g.roomy_near(cell.spot))
		fails.append(["spot", "start point %s is blocked (open floor nearby: (%.2f, %.2f))" % [str(cell.spot), sug.x, sug.y]])
	if start < 0:
		fails.append(["spot", "no free floor at all"])
		ring.free()
		return
	g.flood(start)
	var cut_off := g.pockets()
	ring.free()
	await tree.physics_frame
	if cell.has("boss"):
		if g.reach[g.index_of(cell.boss_spot)] == 0:
			fails.append(["boss", "The boss start is blocked or unreachable."])
		for area in cut_off:
			if area.size() >= POCKET:
				fails.append(["connected", "Isolated arena floor near " + str(g.tile_at(area[0]))])
		return
	# ---- connected
	# floor that can't be reached from the start: a small nook behind a prop that opens onto an
	# open side is fine (it's reached from the next cell); sealed floor, or a big cut-off part
	# (the cell split in two), is not
	for pocket in cut_off:
		if pocket.size() < POCKET:
			continue
		var c := g.tile_at(pocket[0])
		var tiles: float = pocket.size() / float(PER_TILE * PER_TILE)
		var exits: bool = _pocket_exits(g, pocket)
		if pocket.size() >= SPLIT:
			fails.append(["connected", "%.1f tiles of floor near (%.1f, %.1f) are cut off from the start (the cell is split)" % [tiles, c.x, c.y]])
		elif not exits:
			fails.append(["connected", "%.1f tiles of floor near (%.1f, %.1f) are sealed off" % [tiles, c.x, c.y]])
		else:
			notes.append("%.1f-tile nook near (%.1f, %.1f), reached from outside" % [tiles, c.x, c.y])
	# ---- edges
	var segs := CellDB.segments(cell)
	for s in segs:
		var row := g.edge_row(s.side, s.index)
		var out_dir: Vector2 = {"nw": Vector2(-1, 0), "ne": Vector2(0, -1), "se": Vector2(1, 0), "sw": Vector2(0, 1)}[s.side]
		# a spot along the side is passable if the floor just inside is reachable and the
		# player's body can slide straight out across the side from there
		# every stretch at least MIN_GAP samples wide is an opening: [from, to] in tiles along the
		# segment (0..3). Neighbouring cells join only where their openings overlap.
		var runs := []
		var cur := []
		var best := []
		for idx in row.size() + 1:
			var ok := false
			if idx < row.size():
				var k: int = row[idx]
				var t := g.tile_at(k) + out_dir * 0.6
				ok = g.reach[k] == 1 and clear_path(g.world_at(k), CellBuilder.tile_pos(t.x, t.y))
			if ok:
				cur.append(idx)
			else:
				if cur.size() >= MIN_GAP:
					runs.append([cur[0] / float(PER_TILE), (cur[cur.size() - 1] + 1) / float(PER_TILE)])
					if cur.size() > best.size():
						best = cur.duplicate()
				cur = []
		var name: String = s.side + ("" if (cell.size.y if s.side in ["nw", "se"] else cell.size.x) == 3 else str(s.index))
		var key: String = s.side + str(s.index)
		measured[key] = runs
		if not runs.is_empty():
			open_text.append(name)
			# the goal: through the middle of the widest opening, just outside the cell
			var mid: int = row[best[best.size() / 2]]
			var t := g.tile_at(mid) + out_dir * 0.6
			targets.append([name, mid, CellBuilder.tile_pos(t.x, t.y)])
	if targets.is_empty():
		fails.append(["edges", "no open side at all"])


func finish() -> void:
	keep_off.free()


# Does a cut-off pocket of floor open onto a side (can you walk out of the cell from it)?
func _pocket_exits(g: Grid, pocket: Array) -> bool:
	for k in pocket:
		var ii: int = k % g.ni
		var jj: int = k / g.ni
		var t := g.tile_at(k)
		var outs := []
		if ii <= 1:
			outs.append(Vector2(-1, 0))
		if jj <= 1:
			outs.append(Vector2(0, -1))
		if ii >= g.ni - 2:
			outs.append(Vector2(1, 0))
		if jj >= g.nj - 2:
			outs.append(Vector2(0, 1))
		for o in outs:
			var to: Vector2 = t + o * 0.6
			if clear_path(g.world_at(k), CellBuilder.tile_pos(to.x, to.y)):
				return true
	return false


# Can the player's feet slide in a straight line from a to b without touching anything solid?
func clear_path(a: Vector2, b: Vector2) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = PLAYER_RADIUS + 2.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.collision_mask = GROUND_MASK
	q.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, a)
	var state := world.get_world_2d().direct_space_state
	# already touching something: a cast from here can't be trusted
	if not state.intersect_shape(q, 1).is_empty():
		return false
	q.motion = b - a
	var r := state.cast_motion(q)
	return r.size() == 2 and r[0] >= 1.0
