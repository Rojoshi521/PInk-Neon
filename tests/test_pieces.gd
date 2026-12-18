extends SceneTree
## Tests map pieces (scripts/map/piece_builder.gd) and maps built from them (map_layout.gd):
##
##   generate   every theme makes valid pieces: filled 7 x 7, cells joined inside, light, cover,
##              an open side (60 random pieces per theme)
##   pieces     built for real (5 per theme): every cell's floor can be reached from the first
##              cell, nothing sealed off, and the player walks from the first cell to the furthest
##   maps       maps grown the way a run grows them (offer 3, attach one where it fits), 9 pieces:
##              every piece joined, reachable on foot, enemy pathfinding reaches every piece, and
##              the player walks from the start to the furthest piece
##
##   Godot --headless --fixed-fps 60 --path <project> --script res://tests/test_pieces.gd
## Writes tests/results/pieces.md; exit code 0 only if everything passed.

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const MapLayout = preload("res://scripts/map/map_layout.gd")
const Grid = preload("res://tests/floor_grid.gd")
const NavScript = preload("res://scripts/enemy_navigation.gd")

const GEN_PER_THEME := 60
const BUILD_PER_THEME := 5
const MAPS := 6
const MAP_PIECES := 9
const BUILT_MAPS := 2
const SPLIT := 96

var world: Node2D
var player: CharacterBody2D
var report := PackedStringArray()
var fails := []


func _initialize() -> void:
	var run := root.get_node_or_null("Run")
	if run:
		run.loadout_done = true
	world = Node2D.new()
	world.y_sort_enabled = true
	root.add_child(world)
	player = load("res://scenes/player.tscn").instantiate()
	player.position = Vector2(0, -9000)
	world.add_child(player)
	await physics_frame
	player.max_health = 1.0e6
	player.health = 1.0e6
	var t0 := Time.get_ticks_msec()
	report.append("# Map piece test")
	report.append("")
	_test_generate()
	await _test_pieces()
	await _test_maps()
	report.append("")
	report.append("**%s** (%.0f s)" % ["all passed" if fails.is_empty() else "%d failures" % fails.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	for f in fails:
		report.append("- " + f)
	var f := FileAccess.open("res://tests/results/pieces.md", FileAccess.WRITE)
	f.store_string("\n".join(report) + "\n")
	f.close()
	print("\n%s -> tests/results/pieces.md" % ("all passed" if fails.is_empty() else "%d failures" % fails.size()))
	quit(0 if fails.is_empty() else 1)


func _fail(msg: String) -> void:
	fails.append(msg)
	print("FAIL ", msg)


# ---------------------------------------------------------------- generate

func _test_generate() -> void:
	report.append("## Generating pieces (%d per theme)" % GEN_PER_THEME)
	report.append("")
	report.append("| Theme | Made | Different | Layouts | Cells used |")
	report.append("|---|---|---|---|---|")
	for theme in CellDB.themes():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(theme)
		var made := 0
		var distinct := {}
		var layouts := {}
		var used := {}
		for k in GEN_PER_THEME:
			var p := PieceBuilder.generate(theme, rng)
			if p.is_empty():
				_fail("%s: couldn't make a piece (try %d)" % [theme, k])
				continue
			var probs := PieceBuilder.problems(p)
			if not probs.is_empty():
				_fail("%s: generated a bad piece: %s" % [theme, str(probs)])
			made += 1
			var key := []
			for c in p.cells:
				key.append("%s@%s" % [c.id, str(c.at)])
				used[c.id] = true
			key.sort()
			distinct[",".join(key)] = true
			layouts[p.layout] = layouts.get(p.layout, 0) + 1
		var own := CellDB.cells_of(theme).size()
		var lay_text := []
		for l in layouts:
			lay_text.append("%s: %d" % [l, layouts[l]])
		report.append("| %s | %d/%d | %d | %s | %d of %d |" % [theme, made, GEN_PER_THEME, distinct.size(), "; ".join(lay_text), used.size(), own])
		print("generate %s: %d made, %d different" % [theme, made, distinct.size()])
	report.append("")


# ---------------------------------------------------------------- pieces built for real

func _test_pieces() -> void:
	report.append("## Pieces built for real (%d per theme)" % BUILD_PER_THEME)
	report.append("")
	report.append("| Theme | Piece | Result | Notes |")
	report.append("|---|---|---|---|")
	for theme in CellDB.themes():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(theme) + 77
		for k in BUILD_PER_THEME:
			var p := PieceBuilder.generate(theme, rng)
			if p.is_empty():
				continue
			var node := PieceBuilder.build(p, k)
			world.add_child(node)
			var keep := _keep_off_stairs(node)
			var ring := Grid.ring_body(Vector2i.ZERO, CellDB.BIG)
			world.add_child(ring)
			for f in 3:
				await physics_frame
			var label := ", ".join(p.cells.map(func(c): return "%s@%d,%d" % [String(c.id).get_file(), c.at.x, c.at.y]))
			var probs := []
			var g := Grid.new(CellDB.BIG, world.get_world_2d().direct_space_state)
			await _park_player()
			g.scan()
			var spots := []
			for c in p.cells:
				var cell := CellDB.get_cell(c.id)
				spots.append(Vector2(c.at.x + cell.spot.x, c.at.y + cell.spot.y))
			var start := g.nearest_free(spots[0])
			g.flood(start)
			var far := start
			for s in spots:
				var k2 := g.nearest_free(s)
				if g.reach[k2] != 1:
					probs.append("cell start (%.1f, %.1f) can't be reached from the first cell" % [s.x, s.y])
				elif g.tile_at(k2).distance_to(g.tile_at(start)) > g.tile_at(far).distance_to(g.tile_at(start)):
					far = k2
			probs.append_array(_pocket_problems(g))
			ring.free()
			var walk := await _walk(g, start, far)
			if not walk.ok:
				probs.append("the player got stuck walking across the piece (%d px short)" % int(walk.left))
			for pr in probs:
				_fail("%s piece %d (%s): %s" % [theme, k, label, pr])
			report.append("| %s | %s | %s | %s |" % [theme, label, "PASS" if probs.is_empty() else "FAIL", "; ".join(probs)])
			keep.free()
			world.remove_child(node)
			node.free()
	report.append("")


func _keep_off_stairs(node: Node) -> StaticBody2D:
	var keep := StaticBody2D.new()
	keep.collision_layer = 4
	keep.collision_mask = 0
	for w in get_nodes_in_group("walkable"):
		if node.is_ancestor_of(w):
			for poly in w.nav_obstructions():
				var cp := CollisionPolygon2D.new()
				cp.polygon = poly
				keep.add_child(cp)
	world.add_child(keep)
	return keep


# Floor nobody can reach: sealed off (no way out to an outer side) or a big cut-off part.
func _pocket_problems(g: Grid) -> Array:
	var out := []
	for pocket in g.pockets():
		if pocket.size() < 13:
			continue
		var c := g.tile_at(pocket[0])
		var tiles: float = pocket.size() / float(Grid.PER_TILE * Grid.PER_TILE)
		var touches_edge := false
		for k in pocket:
			var ii: int = k % g.ni
			var jj: int = k / g.ni
			if ii <= 1 or jj <= 1 or ii >= g.ni - 2 or jj >= g.nj - 2:
				touches_edge = true
				break
		if pocket.size() >= SPLIT:
			out.append("%.1f tiles near (%.1f, %.1f) cut off" % [tiles, c.x, c.y])
		elif not touches_edge:
			out.append("%.1f tiles near (%.1f, %.1f) sealed off" % [tiles, c.x, c.y])
	return out


# ---------------------------------------------------------------- maps

func _test_maps() -> void:
	report.append("## Maps grown like a run (%d pieces each)" % MAP_PIECES)
	report.append("")
	report.append("| Map | Pieces (grid spot: theme) | Joined | Built and walked |")
	report.append("|---|---|---|---|")
	for m in MAPS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + m
		var layout := MapLayout.new()
		var first := PieceBuilder.generate(CellDB.themes()[rng.randi() % 6], rng)
		layout.place(first, Vector2i.ZERO)
		var order := [Vector2i.ZERO]
		while layout.pieces.size() < MAP_PIECES:
			var offer := layout.offer(rng, 3)
			if offer.size() < 3:
				_fail("map %d: only %d pieces offered after %d placed" % [m, offer.size(), layout.pieces.size()])
			var themes := {}
			for p in offer:
				if themes.has(p.theme):
					_fail("map %d: two offered pieces share the theme %s" % [m, p.theme])
				themes[p.theme] = true
			if offer.is_empty():
				break
			var pick: Dictionary = offer[rng.randi() % offer.size()]
			var spots := layout.spots_for(pick)
			if spots.is_empty():
				_fail("map %d: an offered piece fits nowhere" % m)
				break
			var at: Vector2i = spots[rng.randi() % spots.size()]
			layout.place(pick, at)
			order.append(at)
		var joined := layout.all_connected()
		if not joined:
			_fail("map %d: not every piece is joined to the rest" % m)
		var desc := []
		for at in order:
			desc.append("%s: %s" % [str(at), layout.pieces[at].cells[0].id])
		var built := "-"
		if m < BUILT_MAPS:
			var probs := await _build_map(layout, order, m)
			built = "PASS" if probs.is_empty() else "FAIL: " + "; ".join(probs)
			for pr in probs:
				_fail("map %d: %s" % [m, pr])
		report.append("| %d | %s | %s | %s |" % [m, ", ".join(desc), "yes" if joined else "NO", built])
		print("map %d: %d pieces, joined=%s" % [m, layout.pieces.size(), joined])


func _build_map(layout: MapLayout, order: Array, m: int) -> Array:
	var probs := []
	var holder := Node2D.new()
	holder.name = "MapPieces"
	holder.y_sort_enabled = true
	holder.set_meta("container", true)
	world.add_child(holder)
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	var floors := []
	var k := 0
	for at in order:
		var node := PieceBuilder.build(layout.pieces[at], m * 100 + k)
		var o := MapLayout.tile_origin(at)
		node.position = CellBuilder.tile_pos(o.x, o.y)
		holder.add_child(node)
		lo = Vector2i(mini(lo.x, o.x), mini(lo.y, o.y))
		hi = Vector2i(maxi(hi.x, o.x + PieceBuilder.SIZE), maxi(hi.y, o.y + PieceBuilder.SIZE))
		var ring := PackedVector2Array()
		for p in PieceBuilder.outline():
			ring.append(p + node.position)
		floors.append(ring)
		k += 1
	var keep := _keep_off_stairs(holder)
	# nobody walks off the map: a wall round it, and the empty grid spots inside it filled in
	var walls := Grid.ring_body(lo, hi - lo)
	for x in range(lo.x / PieceBuilder.SIZE, hi.x / PieceBuilder.SIZE):
		for y in range(lo.y / PieceBuilder.SIZE, hi.y / PieceBuilder.SIZE):
			if not layout.pieces.has(Vector2i(x, y)):
				var cp := CollisionPolygon2D.new()
				cp.polygon = Grid.rect(Vector2(x * PieceBuilder.SIZE - 0.5, y * PieceBuilder.SIZE - 0.5), Vector2(x * PieceBuilder.SIZE + PieceBuilder.SIZE - .5, y * PieceBuilder.SIZE + PieceBuilder.SIZE - .5))
				walls.add_child(cp)
	world.add_child(walls)
	for f in 3:
		await physics_frame
	# on foot
	var g := Grid.new(hi - lo, world.get_world_2d().direct_space_state, lo)
	await _park_player()
	g.scan()
	var start_cell := CellDB.get_cell(layout.pieces[order[0]].cells[0].id)
	var s0: Vector2 = Vector2(layout.pieces[order[0]].cells[0].at) + start_cell.spot
	var start := g.nearest_free(s0)
	g.flood(start)
	var targets := []
	for at in order:
		var p: Dictionary = layout.pieces[at]
		var cell := CellDB.get_cell(p.cells[0].id)
		var t: Vector2 = Vector2(MapLayout.tile_origin(at) + p.cells[0].at) + cell.spot
		var kk := g.nearest_free(t)
		targets.append([at, kk])
		if g.reach[kk] != 1:
			probs.append("piece at %s can't be reached on foot from the start" % str(at))
	# enemy pathfinding over the whole map
	var nav: NavigationRegion2D = NavScript.new()
	nav.floor_outline = floors[0]
	nav.keep_away = CellBuilder.NAV_KEEP_AWAY
	nav.extra_floor = floors.slice(1)
	nav.props_path = NodePath("../MapPieces")
	world.add_child(nav)
	var map := world.get_world_2d().navigation_map
	var probe := g.world_at(targets[targets.size() - 1][1])
	for f in 300:
		await physics_frame
		if NavigationServer2D.map_get_iteration_id(map) > 0 and NavigationServer2D.map_get_closest_point(map, probe).distance_to(probe) < 80.0:
			break
	for t in targets:
		var to := g.world_at(t[1])
		var path := NavigationServer2D.map_get_path(map, g.world_at(start), to, true)
		if path.is_empty() or path[path.size() - 1].distance_to(to) > 80.0:
			probs.append("enemy pathfinding can't reach the piece at %s" % str(t[0]))
	nav.queue_free()
	# the player walks to the furthest piece
	var far: Array = targets[0]
	for t in targets:
		if g.reach[t[1]] == 1 and g.tile_at(t[1]).distance_to(g.tile_at(start)) > g.tile_at(far[1]).distance_to(g.tile_at(start)):
			far = t
	walls.free()
	await physics_frame
	# A street-only flood can lead straight into a district retaining wall.
	# When crossing a raised district, follow the actual connecting surfaces.
	var path := _district_path(g.world_at(start),g.world_at(far[1]))
	var walk: Dictionary
	if path.is_empty():
		walk = await _walk(g,start,far[1],3600)
	else:
		walk = await _cross_district(g,start,far[1],path)
	if not walk.ok:
		probs.append("the player got stuck walking to the piece at %s (%d px short)" % [str(far[0]), int(walk.left)])
	keep.free()
	world.remove_child(holder)
	holder.free()
	return probs


# ---------------------------------------------------------------- walking (as in test_cells.gd)

func _district_path(start: Vector2, end: Vector2) -> Array:
	var entrances := []
	var exits := []
	for w in get_nodes_in_group("elevation"):
		if w.base_height > 0 and not w.district:
			continue
		var tile := CellBuilder.tile_of(w.global_position)
		for point in [start,end]:
			if ((CellBuilder.tile_of(point)+Vector2(.5,.5))/7.).floor() == ((tile+Vector2(.5,.5))/7.).floor():
				(entrances if point == start else exits).append(w)
	# A flat destination can be one block beyond the last ramp. Walk down
	# in that neighbor, then cover the remaining distance on the street.
	if exits.is_empty():
		var end_block := ((CellBuilder.tile_of(end)+Vector2(.5,.5))/7.).floor()
		for w in get_nodes_in_group("elevation"):
			if w.base_height>0 or w.district: continue
			var block := ((CellBuilder.tile_of(w.global_position)+Vector2(.5,.5))/7.).floor()
			if block.distance_squared_to(end_block)==1.: exits.append(w)
	for first in entrances:
		for last in exits:
			var route: Array = first.route_to(last)
			if route.any(func(w): return w.district):
				return route
	return []


func _cross_district(g: Grid,start: int,end: int,path: Array) -> Dictionary:
	var first = path.front()
	var last = path.back()
	var entry: Vector2 = first.global_position + first.low_point * 1.5
	var exit: Vector2 = last.global_position + last.low_point * 1.5
	var walk := await _walk(g,start,g.nearest_free(CellBuilder.tile_of(entry)))
	if not walk.ok:
		return walk
	var goals := [entry]
	for i in path.size():
		goals.append(path[i].global_position)
		if i+1 < path.size():
			goals.append(path[i].connections[path[i+1]])
	goals.append(exit)
	for goal in goals:
		for frame in 480:
			if player.global_position.distance_to(goal)<8:
				break
			_push(player.global_position.direction_to(goal))
			await physics_frame
		_push(Vector2.ZERO)
		if player.global_position.distance_to(goal)>10:
			print("Stuck at ",CellBuilder.tile_of(player.global_position)," aiming for ",CellBuilder.tile_of(goal)," height ",player.height)
			return {"ok":false,"left":player.global_position.distance_to(g.world_at(end))}
	return await _walk(g,g.nearest_free(CellBuilder.tile_of(exit)),end,1800,false)


func _walk(g: Grid, from: int, to: int, frames_max := 1800, reset := true) -> Dictionary:
	var pts := []
	for k in g.path(from, to):
		pts.append(g.world_at(k))
	var goal: Vector2 = pts[pts.size() - 1]
	if reset:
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
	while frames < frames_max:
		var pos := player.global_position
		if pos.distance_to(goal) < 24.0:
			break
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
	return {"ok": left < 24.0, "left": left}


func _clear(a: Vector2, b: Vector2) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = Grid.PLAYER_RADIUS + 2.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.collision_mask = Grid.GROUND_MASK
	q.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, a)
	var space := world.get_world_2d().direct_space_state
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
