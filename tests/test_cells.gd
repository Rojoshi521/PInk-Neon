extends SceneTree
## Tests every map cell (scripts/map/cell_db.gd), one at a time, with the real collision, enemy
## pathfinding and the real player:
##
##   build      the cell builds with no missing art or props
##   inside     nothing solid sits mostly outside the cell (walls and fences on an edge excepted)
##   spot       the player's start point is free
##   space      enough of the floor is walkable
##   connected  every walkable part of the floor can be reached from the start (no sealed or cut-off areas)
##   edges      where each side can be walked across (stretches at least 3/4 tile wide where the
##              player slides from reachable floor out across the side) matches
##              scripts/map/cell_openings.gd, which pieces use to join cells. After changing a
##              cell, run once with UPDATE_OPENINGS=1 to measure and rewrite that file.
##   enemies    enemy pathfinding reaches every open side from the start
##   walk       the player, steered along a path, actually walks to every open side
##   climb      every stairs / ramp can be walked up to full height and back down again
##
## Run (whole library, ~1-2 minutes):
##   Godot --headless --fixed-fps 60 --path <project> --script res://tests/test_cells.gd
## Only some cells: set CELL to part of an id first, e.g. CELL=alley/  or  CELL=garage
## Writes tests/results/cells.md and exits with 0 only if every cell passed.

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const Grid = preload("res://tests/floor_grid.gd")
const NavScript = preload("res://scripts/enemy_navigation.gd")

const PER_TILE := Grid.PER_TILE
const PLAYER_RADIUS := Grid.PLAYER_RADIUS
const MIN_GAP := 6                  # a gap this many samples wide (0.75 tile) somewhere along a side
const POCKET := 13                  # cut-off floor this big (samples, = 0.2 tile) is checked
const SPLIT := 96                   # cut-off floor this big (1.5 tiles) means the cell is split: fails
const GROUND_MASK := Grid.GROUND_MASK
const MIN_SPACE := {"square": 0.40, "long": 0.40, "landmark": 0.25}
const MAX_OVERHANG := 0.4
const WALK_FRAMES := 900            # 15 s to walk to a side
const CLIMB_FRAMES := 300

var world: Node2D
var player: CharacterBody2D
var report := PackedStringArray()
var failed := 0
var passed := 0
var check_fails := {}
var all_openings := {}     # cell id -> {segment: [[from, to]...]} as measured


func _initialize() -> void:
	var only := OS.get_environment("CELL")
	var run := root.get_node_or_null("Run")
	if run:
		run.loadout_done = true
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	root.add_child(world)
	player = load("res://scenes/player.tscn").instantiate()
	player.position = Vector2(0, -5000)
	world.add_child(player)
	await physics_frame
	player.max_health = 1.0e6
	player.health = 1.0e6
	var t0 := Time.get_ticks_msec()
	var cells := CellDB.all_cells()
	report.append("# Map cell test")
	report.append("")
	report.append("| Cell | Shape | Result | Free floor | Open sides | Notes |")
	report.append("|---|---|---|---|---|---|")
	for cell in cells:
		if only != "" and not String(cell.id).contains(only):
			continue
		await _test_cell(cell)
	if OS.get_environment("UPDATE_OPENINGS") == "1":
		if only != "":
			print("UPDATE_OPENINGS needs the whole library (no CELL filter) - not written")
		else:
			_write_openings()
	report.append("")
	report.append("**%d passed, %d failed** (%.0f s)" % [passed, failed, (Time.get_ticks_msec() - t0) / 1000.0])
	if not check_fails.is_empty():
		report.append("")
		report.append("Failures by check: " + str(check_fails))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	var f := FileAccess.open("res://tests/results/cells.md", FileAccess.WRITE)
	f.store_string("\n".join(report) + "\n")
	f.close()
	print("\n%d passed, %d failed  -> tests/results/cells.md" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_cell(cell: Dictionary) -> void:
	var node := CellBuilder.build(cell, 1)
	world.add_child(node)
	for k in 3:
		await physics_frame
	var info: Dictionary = node.get_meta("info")
	var fails := []      # [check, detail]
	var notes := []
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
	var keep_off := StaticBody2D.new()
	keep_off.collision_layer = 4
	keep_off.add_to_group("test_keep_off")
	keep_off.collision_mask = 0
	for w in get_nodes_in_group("walkable"):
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
	await physics_frame
	var g := Grid.new(cell.size, world.get_world_2d().direct_space_state)
	await _park_player()
	g.scan()
	# usable floor: where a player fits on the ground, plus stairs, ramps and landings (you stand
	# on those too); not counting the outermost row of samples, which depends on next door
	var mine := []
	for w in get_nodes_in_group("walkable"):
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
	var space := float(usable) / maxf(total, 1)
	if space < MIN_SPACE[cell.shape]:
		fails.append(["space", "only %d%% of the floor is walkable" % int(space * 100)])
	# ---- spot
	var spot := CellBuilder.tile_pos(cell.spot.x, cell.spot.y)
	var start := g.nearest_free(cell.spot)
	if not g.free_at(g.index_of(cell.spot)):
		var sug := g.tile_at(g.roomy_near(cell.spot))
		fails.append(["spot", "start point %s is blocked (open floor nearby: (%.2f, %.2f))" % [str(cell.spot), sug.x, sug.y]])
	if start < 0:
		fails.append(["spot", "no free floor at all"])
		ring.free()
		_finish(cell, node, fails, notes, space, "")
		return
	g.flood(start)
	var cut_off := g.pockets()
	ring.free()
	await physics_frame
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
	var open_text := []
	var targets := []     # [segment name, sample index]
	var measured := {}
	all_openings[cell.id] = measured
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
				ok = g.reach[k] == 1 and _clear(g.world_at(k), CellBuilder.tile_pos(t.x, t.y))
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
		var stored := CellDB.openings(cell, s.side, s.index)
		if not _same_runs(runs, stored):
			fails.append(["edges", "%s openings are %s but cell_openings.gd says %s (cell changed? run with UPDATE_OPENINGS=1)" % [name, _runs_text(runs), _runs_text(stored)]])
	if targets.is_empty():
		fails.append(["edges", "no open side at all"])
	# ---- enemies
	# one side at a time: the cell's floor plus open ground a tile deep beyond that side only
	# (where the neighbour's floor would be), so the path from the start has to go through the
	# cell itself to reach it
	var e := Vector2(cell.size.x - 0.5, cell.size.y - 0.5)
	var strips := {"nw": [Vector2(-1.5, -0.5), Vector2(-0.5, e.y)], "ne": [Vector2(-0.5, -1.5), Vector2(e.x, -0.5)],
		"se": [Vector2(e.x, -0.5), Vector2(e.x + 1.0, e.y)], "sw": [Vector2(-0.5, e.y), Vector2(e.x, e.y + 1.0)]}
	var map := world.get_world_2d().navigation_map
	for t in targets:
		var side: String = String(t[0]).substr(0, 2)
		var nav: NavigationRegion2D = NavScript.new()
		nav.floor_outline = CellBuilder.outline(cell.size)
		nav.keep_away = CellBuilder.NAV_KEEP_AWAY
		nav.extra_floor = [Grid.rect(strips[side][0], strips[side][1])]
		nav.props_path = NodePath("../" + String(node.name))
		var before := NavigationServer2D.map_get_iteration_id(map)
		world.add_child(nav)
		# regions load in the background: wait until this one is in the map
		var to: Vector2 = t[2]
		for k in 300:
			await physics_frame
			if NavigationServer2D.map_get_iteration_id(map) > before + 1 and NavigationServer2D.map_get_closest_point(map, to).distance_to(to) < 40.0:
				break
		var path := NavigationServer2D.map_get_path(map, g.world_at(start), to, true)
		if path.is_empty() or path[path.size() - 1].distance_to(to) > 40.0:
			var got := "nothing" if path.is_empty() else "%d px short" % int(path[path.size() - 1].distance_to(to))
			fails.append(["enemies", "no enemy path from the start to %s (%s)" % [t[0], got]])
		world.remove_child(nav)
		nav.free()
		await physics_frame
	# ---- walk
	for t in targets:
		var res := await _walk(g, start, t[1], t[2])
		if not res.ok:
			fails.append(["walk", "the player got stuck walking to %s at tile (%.2f, %.2f), %d px short" % [t[0], res.at.x, res.at.y, int(res.left)]])
	# ---- climb
	for w in get_nodes_in_group("walkable"):
		if not node.is_ancestor_of(w):
			continue
		var cres := await _climb(w)
		if not cres.ok:
			fails.append(["climb", "%s: %s" % [w.get_parent().name if w.name == "Walkable" else w.name, cres.why]])
		else:
			notes.append("climbs %s to %d px" % [w.get_parent().name if w.name == "Walkable" else w.name, int(cres.top)])
	_finish(cell, node, fails, notes, space, ", ".join(open_text))


func _finish(cell: Dictionary, node: Node, fails: Array, notes: Array, space: float, open_text: String) -> void:
	var ok := fails.is_empty()
	if ok:
		passed += 1
	else:
		failed += 1
	var details := []
	for f in fails:
		details.append("**%s**: %s" % f)
		check_fails[f[0]] = check_fails.get(f[0], 0) + 1
	details.append_array(notes)
	report.append("| %s | %s | %s | %d%% | %s | %s |" % [cell.id, cell.shape, "PASS" if ok else "FAIL", int(space * 100), open_text, "; ".join(details)])
	print("%s  %s%s" % ["PASS" if ok else "FAIL", cell.id, "" if ok else "  " + str(fails)])
	for k in get_nodes_in_group("test_keep_off"):
		k.free()
	world.remove_child(node)
	node.free()


# Steers the real player along the floor path to a gap in a side and out through it; reports
# whether he got there.
func _walk(g: Grid, from: int, to: int, goal: Vector2) -> Dictionary:
	var pts := []
	for k in g.path(from, to):
		pts.append(g.world_at(k))
	pts.append(goal)
	player.on_piece = null
	player.global_position = pts[0]
	player.velocity = Vector2.ZERO
	player._update_height()
	await physics_frame
	var k := 0
	var frames := 0
	var last_check := Vector2(INF, INF)
	var side_frames := 0
	var side_sign := 1.0
	while frames < WALK_FRAMES:
		var pos := player.global_position
		if pos.distance_to(goal) < 24.0:
			break
		# head for the furthest path point (a few ahead) the player's body can slide straight to
		# where along the path he is now: the nearest point a little ahead
		var near := k
		for j in range(k, mini(k + 12, pts.size())):
			if pos.distance_to(pts[j]) < pos.distance_to(pts[near]):
				near = j
		k = near
		if k < pts.size() - 1 and pos.distance_to(pts[k]) < 12.0:
			k += 1
		var aim := k
		for j in range(k + 1, mini(k + 8, pts.size())):
			if _clear(pos, pts[j]):
				aim = j
		# caught on a corner (hardly moved for a quarter second): step sideways for a moment
		if frames % 15 == 0:
			if frames > 0 and pos.distance_to(last_check) < 4.0:
				side_frames = 12
				side_sign = -side_sign
			last_check = pos
		var want: Vector2 = (pts[aim] - pos).normalized()
		if side_frames > 0:
			side_frames -= 1
			want = (want * 0.3 + want.orthogonal() * side_sign).normalized()
		_push(want)
		await physics_frame
		frames += 1
	_push(Vector2.ZERO)
	var left := player.global_position.distance_to(goal)
	var hit := player.get_last_slide_collision()
	if left >= 24.0:
		print("   stuck: against %s, aiming at path point %d/%d %s from %s state=%s vel=%s vault=%s piece=%s h=%.0f" % [hit.get_collider().name if hit else "nothing", k, pts.size(), str(pts[k]), str(player.global_position), player.state, str(player.velocity.round()), str(player._vaulting), str(player.on_piece), player.height])
	return {"ok": left < 24.0, "left": left, "at": CellBuilder.tile_of(player.global_position)}


func _climb(w: Node) -> Dictionary:
	player.on_piece = null
	player.global_position = w.entry_point()
	player.velocity = Vector2.ZERO
	player._update_height()
	await physics_frame
	var top := 0.0
	for f in CLIMB_FRAMES:
		_push(w.drawn_up_dir(player.global_position))
		await physics_frame
		top = maxf(top, player.height)
	_push(Vector2.ZERO)
	if top < w.height * 0.9:
		return {"ok": false, "why": "only got %d of %d px up" % [int(top), int(w.height)], "top": top}
	# and back down
	player.on_piece = w
	player.global_position = w.high_global()
	player._update_height()
	await physics_frame
	for f in CLIMB_FRAMES:
		_push(-w.drawn_up_dir(player.global_position))
		await physics_frame
		if player.on_piece == null:
			break
	_push(Vector2.ZERO)
	if player.on_piece != null or player.height > 5.0:
		return {"ok": false, "why": "couldn't get back down (still %d px up)" % int(player.height), "top": top}
	return {"ok": true, "top": top}


func _same_runs(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(a[i][0] - b[i][0]) > 0.13 or absf(a[i][1] - b[i][1]) > 0.13:
			return false
	return true


func _runs_text(r: Array) -> String:
	if r.is_empty():
		return "walled off"
	return ", ".join(r.map(func(x): return "%.2f-%.2f" % [x[0], x[1]]))


# scripts/map/cell_openings.gd, from what was measured (UPDATE_OPENINGS=1).
func _write_openings() -> void:
	var lines := PackedStringArray()
	lines.append("extends RefCounted")
	lines.append("## Generated by tests/test_cells.gd (UPDATE_OPENINGS=1) - do not edit by hand.")
	lines.append("## Where each cell's sides can be walked across: per 3-tile segment (\"nw0\", \"ne1\"...), the")
	lines.append("## open stretches [from, to] in tiles along the segment (0..3, from its top-corner end).")
	lines.append("## A segment that isn't listed is walled off. Neighbouring cells join where openings overlap.")
	lines.append("")
	lines.append("const OPENINGS := {")
	var ids := all_openings.keys()
	ids.sort()
	for id in ids:
		var parts := []
		var segs: Dictionary = all_openings[id]
		var keys := segs.keys()
		keys.sort()
		for k in keys:
			if segs[k].is_empty():
				continue
			parts.append("\"%s\": [%s]" % [k, ", ".join(segs[k].map(func(x): return "[%s, %s]" % [str(x[0]), str(x[1])]))])
		lines.append("\t\"%s\": {%s}," % [id, ", ".join(parts)])
	lines.append("}")
	lines.append("")
	var f := FileAccess.open("res://scripts/map/cell_openings.gd", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("wrote scripts/map/cell_openings.gd (%d cells)" % ids.size())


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
			if _clear(g.world_at(k), CellBuilder.tile_pos(to.x, to.y)):
				return true
	return false


# Can the player's feet slide in a straight line from a to b without touching anything solid?
func _clear(a: Vector2, b: Vector2) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = PLAYER_RADIUS + 2.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.collision_mask = GROUND_MASK
	q.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, a)
	var space := world.get_world_2d().direct_space_state
	# already touching something: a cast from here can't be trusted
	if not space.intersect_shape(q, 1).is_empty():
		return false
	q.motion = b - a
	var r := space.cast_motion(q)
	return r.size() == 2 and r[0] >= 1.0


func _push(dir: Vector2) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if dir.x > 0.01:
		Input.action_press("move_right", dir.x)
	if dir.x < -0.01:
		Input.action_press("move_left", -dir.x)
	if dir.y > 0.01:
		Input.action_press("move_down", dir.y)
	if dir.y < -0.01:
		Input.action_press("move_up", -dir.y)



# The player's own body would count as an obstacle in a floor scan: move him well away first.
func _park_player() -> void:
	player.on_piece = null
	player.global_position = Vector2(0, -90000)
	player.velocity = Vector2.ZERO
	await physics_frame
