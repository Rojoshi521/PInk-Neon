extends RefCounted
## Floor samples over an area of the map (a cell, a piece or a whole map), used by the tests:
## which spots a player-sized body fits on, which it can walk between (a real shape cast between
## neighbouring samples), which can be reached from a start, and walking paths that keep away
## from props.
##
##   var g := FloorGrid.new(Vector2i(6, 6), space, Vector2i.ZERO)   # size and top corner in tiles
##   g.scan()
##   g.flood(g.nearest_free(Vector2(1.5, 1.5)))

const PER_TILE := 8                 # samples per tile, each way
const PLAYER_RADIUS := 30.0         # the player's feet: a 30 px circle squashed to half height
const GROUND_MASK := 1 | 4 | 16     # what blocks someone walking on the ground (solid, climbable, under stairs)

var size: Vector2i
var ni: int
var nj: int
var step: float
var space: PhysicsDirectSpaceState2D
var free := PackedByteArray()
var reach := PackedByteArray()
var parent := PackedInt32Array()

var origin := Vector2i.ZERO       # tile of the area's top corner

func _init(s: Vector2i, sp: PhysicsDirectSpaceState2D, o := Vector2i.ZERO) -> void:
	origin = o
	size = s
	space = sp
	ni = s.x * PER_TILE
	nj = s.y * PER_TILE
	step = 1.0 / PER_TILE

func cells() -> int:
	return ni * nj

func tile_at(k: int) -> Vector2:
	return Vector2(origin.x - 0.5 + (k % ni + 0.5) * step, origin.y - 0.5 + (k / ni + 0.5) * step)

func world_at(k: int) -> Vector2:
	var t := tile_at(k)
	return _tile_pos(t.x, t.y)

func index_of(t: Vector2) -> int:
	var ii := clampi(int(floor((t.x - origin.x + 0.5) / step)), 0, ni - 1)
	var jj := clampi(int(floor((t.y - origin.y + 0.5) / step)), 0, nj - 1)
	return jj * ni + ii

func free_at(k: int) -> bool:
	return free[k] == 1

func free_count() -> int:
	return free.count(1)

func scan() -> void:
	var circle := CircleShape2D.new()
	circle.radius = PLAYER_RADIUS
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.collision_mask = GROUND_MASK
	free.resize(cells())
	for k in cells():
		q.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, world_at(k))
		free[k] = 1 if space.intersect_shape(q, 1).is_empty() else 0

func nearest_free(t: Vector2) -> int:
	var best := -1
	var bd := INF
	for k in cells():
		if free[k] == 1:
			var d := tile_at(k).distance_squared_to(t)
			if d < bd:
				bd = d
				best = k
	return best

## The free sample nearest t with nothing solid within two steps (a good start point).
func roomy_near(t: Vector2) -> int:
	var room := _room()
	var best := -1
	var bd := INF
	for k in cells():
		if free[k] == 1 and room[k] == 0:
			var d := tile_at(k).distance_squared_to(t)
			if d < bd:
				bd = d
				best = k
	return best if best >= 0 else nearest_free(t)

func _neighbours(k: int) -> Array:
	var out := []
	var ii := k % ni
	var jj := k / ni
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var a: int = ii + d.x
		var b: int = jj + d.y
		if a < 0 or b < 0 or a >= ni or b >= nj:
			continue
		var n := b * ni + a
		if free[n] != 1:
			continue
		# diagonal steps only between two free straight neighbours (no squeezing past corners)
		if d.x != 0 and d.y != 0 and (free[jj * ni + a] != 1 or free[b * ni + ii] != 1):
			continue
		# and only if the player's body really slides from one to the other
		if not _can_slide(k, n):
			continue
		out.append(n)
	return out

var _slide := {}
var _cast: PhysicsShapeQueryParameters2D

func _can_slide(a: int, b: int) -> bool:
	var key := mini(a, b) * cells() + maxi(a, b)
	if _slide.has(key):
		return _slide[key]
	if _cast == null:
		var circle := CircleShape2D.new()
		circle.radius = PLAYER_RADIUS
		_cast = PhysicsShapeQueryParameters2D.new()
		_cast.shape = circle
		_cast.collision_mask = GROUND_MASK
	var pa := world_at(a)
	_cast.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, pa)
	_cast.motion = world_at(b) - pa
	var r := space.cast_motion(_cast)
	var ok := r.size() == 2 and r[0] >= 1.0
	_slide[key] = ok
	return ok

func flood(start: int) -> void:
	reach.resize(cells())
	reach.fill(0)
	parent.resize(cells())
	parent.fill(-1)
	var queue := [start]
	reach[start] = 1
	var head := 0
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		for n in _neighbours(k):
			if reach[n] == 0:
				reach[n] = 1
				parent[n] = k
				queue.append(n)

## Free floor that can't be reached from the start, as groups of samples.
func pockets() -> Array:
	var seen := reach.duplicate()
	var out := []
	for k in cells():
		if free[k] == 1 and seen[k] == 0:
			var group := [k]
			seen[k] = 1
			var head := 0
			while head < group.size():
				for n in _neighbours(group[head]):
					if seen[n] == 0:
						seen[n] = 1
						group.append(n)
				head += 1
			out.append(group)
	return out

## The samples just inside one 3-tile segment of a side (second row in from the edge).
func edge_row(side: String, index: int) -> Array:
	var out := []
	var a := index * 3 * PER_TILE
	var length := nj if side in ["nw","se"] else ni
	for s in (3 * PER_TILE if index == 0 else length - a):
		match side:
			"nw": out.append((a + s) * ni + 1)
			"se": out.append((a + s) * ni + ni - 2)
			"ne": out.append(ni * 1 + a + s)
			"sw": out.append(ni * (nj - 2) + a + s)
	return out

## The longest run of reachable samples in a row.
func best_gap(row: Array) -> Array:
	var best := []
	var cur := []
	for k in row:
		if reach[k] == 1:
			cur.append(k)
			if cur.size() > best.size():
				best = cur.duplicate()
		else:
			cur = []
	return best

## A walking path that keeps away from props where it can (the way a person walks down the
## middle of a gap rather than scraping along one side): cheapest path where floor close to
## something solid costs more.
func path(from: int, to: int) -> Array:
	var room := _room()
	var cost := PackedInt32Array()
	cost.resize(cells())
	cost.fill(1 << 30)
	var prev := PackedInt32Array()
	prev.resize(cells())
	prev.fill(-1)
	cost[from] = 0
	var buckets := {0: [from]}
	var cur := 0
	var left := 1
	while left > 0:
		while not buckets.has(cur):
			cur += 1
		var list: Array = buckets[cur]
		buckets.erase(cur)
		for k in list:
			left -= 1
			if cost[k] != cur:
				continue
			if k == to:
				left = 0
				break
			for n in _neighbours(k):
				var diag: bool = (n % ni != k % ni) and (n / ni != k / ni)
				var c: int = cur + (14 if diag else 10) + room[n]
				if c < cost[n]:
					cost[n] = c
					prev[n] = k
					if not buckets.has(c):
						buckets[c] = []
					buckets[c].append(n)
					left += 1
	var out := []
	var k := to
	while k != -1 and k != from:
		out.push_front(k)
		k = prev[k]
	out.push_front(from)
	return out

var _room_cost := PackedInt32Array()

# Extra cost per sample: 6 for each blocked sample within two steps.
func _room() -> PackedInt32Array:
	if _room_cost.size() == cells():
		return _room_cost
	_room_cost.resize(cells())
	for k in cells():
		var ii := k % ni
		var jj := k / ni
		var n := 0
		for b in range(jj - 2, jj + 3):
			for a in range(ii - 2, ii + 3):
				if a >= 0 and b >= 0 and a < ni and b < nj and free[b * ni + a] == 0:
					n += 1
		_room_cost[k] = n * 6
	return _room_cost


static func _tile_pos(i: float, j: float) -> Vector2:
	return preload("res://scripts/map/cell_grid.gd").project(i, j)


## A wall hugging the outside of an area (tiles from 'origin', 'size' across), 0.3 tile thick:
## the worst a neighbour could put against its sides.
static func ring_body(origin: Vector2i, size: Vector2i) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_mask = 0
	var a := Vector2(origin.x - 0.5, origin.y - 0.5)
	var b := Vector2(origin.x + size.x - 0.5, origin.y + size.y - 0.5)
	var t := 0.3
	for r in [[Vector2(a.x - t, a.y - t), Vector2(b.x + t, a.y)], [Vector2(a.x - t, b.y), Vector2(b.x + t, b.y + t)],
			[Vector2(a.x - t, a.y), Vector2(a.x, b.y)], [Vector2(b.x, a.y), Vector2(b.x + t, b.y)]]:
		var cp := CollisionPolygon2D.new()
		cp.polygon = rect(r[0], r[1])
		body.add_child(cp)
	return body


## A rectangle in tiles, as a polygon on screen.
static func rect(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([_tile_pos(a.x, a.y), _tile_pos(b.x, a.y), _tile_pos(b.x, b.y), _tile_pos(a.x, b.y)])


## Share of the floor a player fits on, not counting the outermost row of samples (that row
## depends on what's next door).
func inner_free_share() -> float:
	var n := 0
	var f := 0
	for jj in range(1, nj - 1):
		for ii in range(1, ni - 1):
			n += 1
			if free[jj * ni + ii] == 1:
				f += 1
	return float(f) / maxf(n, 1)
