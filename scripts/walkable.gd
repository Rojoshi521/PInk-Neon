extends Node2D
## A piece you can walk up: stairs (or a ramp) and the landing/platform they lead to.
##
## Two ways to describe it:
##  * Stairs Outline (4 corners: bottom-left, bottom-right on the floor, then top-right,
##    top-left under the top step) + Flat Outline (the landing). Height goes from 0 at the
##    bottom edge to full at the top edge, matching the drawn stairs; full everywhere on the landing.
##  * Outline + Low Point + High Point: height rises along the line from low to high and stays
##    full beyond (a ramp up to a platform).
## Heights are in screen pixels: how far up a character standing there is drawn.
##
## You're only "up" if you walked up the stairs: someone on the ground walking into the outline
## from the side stays on the ground (under a balcony, say). The part of the stairs higher than
## the first steps - and the landing, unless Open Below is on - blocks people on the ground.

@export var outline: PackedVector2Array      ## Base on the floor (ramp style). Built from stairs + landing otherwise.
@export var flat_outline: PackedVector2Array ## The landing at the top (full height). Optional.
@export var low_point := Vector2.ZERO        ## Where the climb starts (height 0).
@export var high_point := Vector2.ZERO       ## Where full height is reached (top of the stairs).
@export var height := 100.0                  ## Full height, in screen pixels.
@export var open_below := false              ## People on the ground can walk under the landing (a balcony).
@export var stairs_outline: PackedVector2Array ## The stairs' 4 corners on the floor (see above).
## Optional (local): what it blocks on the ground is trimmed to this area. Map cells set it to
## the cell, so stairs drawn reaching into the next cell don't block that cell's floor.
@export var clip_to: PackedVector2Array

## Characters on the ground step onto a piece only where it's at most this high (the bottom steps).
const MOUNT_HEIGHT := 40.0
## People on the ground can't walk into the stairs above this fraction of the climb.
const BLOCK_FROM := 0.14
const GROUND_BLOCK_LAYER := 16

# The landing may overlap its own building at ground level.
@export_node_path("StaticBody2D") var building_path: NodePath
var supports: Array[StaticBody2D] = []
var modular := false
var district := false
var district_lift := 0.0
var raised_parts: Array = []
var base_height := 0.0
var connections := {} # adjacent surfaces -> midpoint of their shared walkable edge

# Use scene groups as a spatial index for fixed city geometry. The engine
# preserves tree order at shared seams and drops membership on scene exit.
const REGION := 512.
var _regions: Array[StringName] = []


static func _region_name(x: int,y: int) -> StringName:
	return StringName("floor_%d_%d" % [x,y])


func _index_floor():
	for key in _regions: remove_from_group(key)
	_regions.clear()
	var box := Rect2(global_position,Vector2.ZERO)
	for point in outline: box = box.expand(to_global(point))
	# Include the approach area just before the first step.
	box = box.grow(180. if height!=base_height else 2.)
	for x in range(floori(box.position.x/REGION),floori(box.end.x/REGION)+1):
		for y in range(floori(box.position.y/REGION),floori(box.end.y/REGION)+1):
			var key := _region_name(x,y)
			_regions.append(key)
			add_to_group(key)


func _notification(what: int):
	if what==NOTIFICATION_TRANSFORM_CHANGED and modular and is_inside_tree() and not _regions.is_empty():
		_index_floor()


static func _nearby(tree: SceneTree, point: Vector2) -> Array:
	# Legacy maps can mix freeform stair meshes and modular floors.
	if tree.get_node_count_in_group("walkable")!=tree.get_node_count_in_group("elevation"):
		return tree.get_nodes_in_group("walkable")
	return tree.get_nodes_in_group(_region_name(floori(point.x/REGION),floori(point.y/REGION)))


func _ready() -> void:
	if not building_path.is_empty():
		supports.append(get_node(building_path))
	add_to_group("walkable")
	if stairs_outline.size() == 4:
		# stairs + landing as one outline (the stairs grown a little so the two overlap and join)
		var grown := Geometry2D.offset_polygon(stairs_outline, 6.0)
		var base: PackedVector2Array = grown[0] if grown.size() > 0 else stairs_outline
		outline = base
		if flat_outline.size() >= 3:
			var best := 0.0
			for j in Geometry2D.merge_polygons(base, flat_outline):
				var a := absf(_area(j))
				if not Geometry2D.is_polygon_clockwise(j) or a > best:
					if a > best:
						best = a
						outline = j
		low_point = (stairs_outline[0] + stairs_outline[1]) / 2.0
		high_point = (stairs_outline[2] + stairs_outline[3]) / 2.0
	_make_ground_blockers()
	if modular:
		for other in get_tree().get_nodes_in_group("elevation"):
			if other.get_world_2d() == get_world_2d():
				_connect_surface(other)
		add_to_group("elevation")
		_index_floor()
		set_notify_transform(true)


func _exit_tree() -> void:
	for other in connections:
		if is_instance_valid(other):
			other.connections.erase(self)
	connections.clear()


func _connect_surface(other: Node2D) -> void:
	if (district or other.district) and get_parent() == other.get_parent():
		var floor_piece = self if district else other
		var part = other if district else self
		floor_piece.raised_parts.append(part)
		if part.base_height == floor_piece.height:
			var entry: Vector2 = part.to_global(part.low_point)
			connections[other] = entry
			other.connections[self] = entry
		return
	# In tile coordinates all four sides are axis aligned. Exclude corners
	# and mismatched heights, including ramps that only meet at one end.
	var a := Rect2(_floor(global_position), Vector2.ZERO)
	var b := Rect2(_floor(other.global_position), Vector2.ZERO)
	for p in outline:
		a = a.expand(_floor(to_global(p)))
	for p in other.outline:
		b = b.expand(_floor(other.to_global(p)))
	var lo := a.position.max(b.position)
	var hi := a.end.min(b.end)
	var span := hi - lo
	if absf(minf(span.x, span.y)) > .001 or maxf(span.x, span.y) < 1.0:
		return
	for p in [_screen(lo), _screen(hi)]:
		if absf(edge_height(p) - other.edge_height(p)) > 1:
			return
	var middle := _screen((lo + hi) * .5)
	connections[other] = middle
	other.connections[self] = middle


# Breadth-first search to the next piece on the way to a target, or to
# a ground entrance when approaching or leaving the elevated route.
func route_to_ground() -> Array:
	return route_to(null,true)


func route_to(target: Node, street_only := false) -> Array:
	var queue := [self]
	var previous := {self: null}
	while not queue.is_empty():
		var here = queue.pop_front()
		if (target == null and (here.base_height == 0 or (here.district and not street_only))) or here == target:
			var path := [here]
			while previous[here] != null:
				here = previous[here]
				path.push_front(here)
			return path
		for adjacent in here.connections:
			if not previous.has(adjacent):
				previous[adjacent] = here
				queue.append(adjacent)
	return []


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s / 2.0


## Height at a world point, or -1 if the point isn't on this piece.
func height_at(world_point: Vector2) -> float:
	var p := to_local(world_point)
	if modular:
		# Include both sides of a shared seam despite subpixel rounding.
		var extent := _floor(outline[0]).abs() + Vector2.ONE * .001
		var offset := _floor(p).abs()
		if offset.x > extent.x or offset.y > extent.y or not Geometry2D.is_point_in_polygon(p, clip_to):
			return -1.0
		if district:
			for part in raised_parts:
				if not part.open_below and part.height_at(world_point) >= 0:
					return -1.
		return edge_height(world_point)
	if not Geometry2D.is_point_in_polygon(p, outline):
		return -1.0
	if flat_outline.size() >= 3 and Geometry2D.is_point_in_polygon(p, flat_outline):
		return height
	return lerpf(base_height, height, clampf(_climb(p), 0.0, 1.0))


# Compare at the shared edge, even if this frame's motion has already
# carried the feet several pixels past it.
func edge_near(world_point: Vector2) -> Vector2:
	var p := to_local(world_point)
	var best := Vector2.INF
	for i in outline.size():
		var q := Geometry2D.get_closest_point_to_segment(p, outline[i - 1], outline[i])
		if p.distance_squared_to(q) < p.distance_squared_to(best):
			best = q
	return to_global(best)


# The exposed line the feet are crossing, in world coordinates. Clip lines
# also matter for terrain that extends past the boundary of its cell.
func rail_at(from: Vector2, toward: Vector2) -> PackedVector2Array:
	var start := to_local(from)
	var end := to_local(toward)
	var nearest := INF
	var rail := PackedVector2Array()
	for polygon in [outline, clip_to] if modular else [outline]:
		if Geometry2D.is_point_in_polygon(end, polygon): continue
		for i in polygon.size():
			var a: Vector2 = polygon[i-1]
			var b: Vector2 = polygon[i]
			var contact = Geometry2D.segment_intersects_segment(start,end,a,b)
			if contact==null: continue
			var dist := start.distance_squared_to(contact)
			if dist<nearest:
				nearest = dist
				rail = PackedVector2Array([to_global(a),to_global(b),to_global(contact)])
	return rail


func edge_height(world_point: Vector2) -> float:
	if on_landing(world_point):
		return height
	return lerpf(base_height, height, clampf(_climb(to_local(world_point)), 0.0, 1.0))


## How far up the climb a local point is: 0 at the bottom, 1 at the top.
func _climb(p: Vector2) -> float:
	if stairs_outline.size() == 4:
		return _inv_bilinear(p, stairs_outline[0], stairs_outline[1], stairs_outline[2], stairs_outline[3]).y
	var a := _floor(low_point)
	var ab := _floor(high_point) - a
	return (_floor(p) - a).dot(ab) / maxf(ab.length_squared(), 0.0001)


# Where p sits inside the 4-cornered stairs: x across (0..1), y up (0..1). Works outside too.
static func _inv_bilinear(p: Vector2, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Vector2:
	var e := b - a
	var f := d - a
	var g := a - b + c - d
	var h := p - a
	var k2 := g.cross(f)
	var k1 := e.cross(f) + h.cross(g)
	var k0 := h.cross(e)
	var vs: Array = []
	if absf(k2) < 0.0001:
		vs.append(-k0 / k1 if absf(k1) > 0.0001 else 0.0)
	else:
		var w := k1 * k1 - 4.0 * k0 * k2
		if w < 0.0:
			w = 0.0
		w = sqrt(w)
		vs.append((-k1 - w) / (2.0 * k2))
		vs.append((-k1 + w) / (2.0 * k2))
	var best := Vector2(-9, -9)
	var best_err := INF
	for v in vs:
		var den: Vector2 = e + g * v
		var u: float = (h.x - f.x * v) / den.x if absf(den.x) > absf(den.y) else (h.y - f.y * v) / den.y
		var q: Vector2 = a.lerp(b, u).lerp(d.lerp(c, u), v)
		var err := q.distance_to(p) + 0.001 * absf(v - 0.5)
		if err < best_err:
			best_err = err
			best = Vector2(u, v)
	return best


## Is this world point on the landing (flat, full height)?
func on_landing(world_point: Vector2) -> bool:
	var p := to_local(world_point)
	return flat_outline.size() >= 3 and Geometry2D.is_point_in_polygon(p, flat_outline)


## On the stairs part (not the landing)?
func on_stairs(world_point: Vector2) -> bool:
	var p := to_local(world_point)
	return Geometry2D.is_point_in_polygon(p, outline) and not on_landing(world_point)


## Where a world point sits on the stairs: x across (0..1), y up (0..1); outside gives values past 0..1.
func stair_uv(world_point: Vector2) -> Vector2:
	var p := to_local(world_point)
	if stairs_outline.size() == 4:
		return _inv_bilinear(p, stairs_outline[0], stairs_outline[1], stairs_outline[2], stairs_outline[3])
	return Vector2(0.5, _climb(p))


func _point_at(u: float, v: float) -> Vector2:
	var s := stairs_outline
	return s[0].lerp(s[1], u).lerp(s[3].lerp(s[2], u), v)


# The way up the stairs on the floor at a point, not normalized (follows the stairs' sides).
func _up_vector(world_point: Vector2) -> Vector2:
	if stairs_outline.size() != 4:
		return high_point - low_point
	var u := clampf(stair_uv(world_point).x, 0.0, 1.0)
	var s := stairs_outline
	return (s[3] - s[0]).lerp(s[2] - s[1], u)


## Direction to drift toward the middle of the steps (whichever way you're going), scaled by
## how far off-centre you are. Add it to the movement so you never slide off the side.
func center_pull(world_point: Vector2) -> Vector2:
	if modular:
		var across := (outline[3] - outline[0]).normalized()
		var offset := _floor(to_local(world_point)).dot(_floor(across).normalized())
		return -across * clampf(offset * .65, -.6, .6)
	if stairs_outline.size() != 4:
		return Vector2.ZERO
	var u := stair_uv(world_point).x
	var across := (stairs_outline[1] - stairs_outline[0]).normalized()
	return across * clampf((0.5 - u) * 1.6, -0.8, 0.8)


## The way up the stairs on the floor at a point...
func up_dir(world_point: Vector2) -> Vector2:
	return _up_vector(world_point).normalized()


## ...and the way that looks on screen (they rise as they go): push this way to climb.
func drawn_up_dir(world_point: Vector2) -> Vector2:
	var d := _up_vector(world_point)
	var along := d.length() / maxf(_up_vector_length(), 1.0)
	return (d - Vector2(0, (height - base_height) * along)).normalized()


func _up_vector_length() -> float:
	if stairs_outline.size() != 4:
		return (high_point - low_point).length()
	var s := stairs_outline
	return ((s[3] - s[0]).length() + (s[2] - s[1]).length()) / 2.0


## At the bottom of the stairs, on the floor?
func near_bottom(world_point: Vector2) -> bool:
	if stairs_outline.size() != 4:
		return to_local(world_point).distance_to(low_point) < 50.0
	var uv := stair_uv(world_point)
	return uv.y > -0.5 and uv.y < 0.1 and uv.x > -0.15 and uv.x < 1.15


## Up on the landing, right at the top of the stairs?
func near_top(world_point: Vector2) -> bool:
	if stairs_outline.size() != 4:
		return to_local(world_point).distance_to(high_point) < 50.0
	var uv := stair_uv(world_point)
	return on_landing(world_point) and uv.y > 0.85 and uv.y < 1.6 and uv.x > -0.15 and uv.x < 1.15


## Where to stand on the ground to walk up (just outside the bottom of the stairs).
func entry_point() -> Vector2:
	if stairs_outline.size() == 4:
		return to_global(_point_at(0.5, -0.4))
	return to_global(low_point - (high_point - low_point).normalized() * 70.0)


## Just past the top of the stairs, on the landing.
func high_global() -> Vector2:
	if stairs_outline.size() == 4:
		return to_global(_point_at(0.5, 1.1))
	return to_global(high_point + (high_point - low_point).normalized() * 10.0)


# Screen position -> position on the floor grid (undoes the 2:1 isometric squash).
static func _floor(v: Vector2) -> Vector2:
	const Grid = preload("res://scripts/map/cell_grid.gd")
	return Vector2(v.x / Grid.W + v.y / Grid.H, v.y / Grid.H - v.x / Grid.W)


static func _screen(f: Vector2) -> Vector2:
	return preload("res://scripts/map/cell_grid.gd").project(f.x, f.y) * .5


## Height at a world point for someone currently on 'current' (a piece, or null = the ground).
## Returns [height, piece or null]. On a piece you stay on it while inside its outline; from
## the ground you only get onto a piece at its bottom steps.
static func level_height(tree: SceneTree, world_point: Vector2, current: Node = null) -> Array:
	if current != null and is_instance_valid(current):
		var h: float = current.height_at(world_point)
		if h >= 0.0:
			return [h, current]
		if current.modular:
			for adjacent in current.connections:
				var next_height: float = adjacent.height_at(world_point)
				if next_height >= 0:
					if current.district and adjacent.get_parent() == current.get_parent() and next_height > current.height + 24:
						continue
					if adjacent.district and adjacent.get_parent() == current.get_parent() and current.edge_height(current.edge_near(world_point)) > adjacent.height + 24:
						continue
					return [next_height, adjacent]
	for w in _nearby(tree,world_point):
		# Picker previews explicitly leave the gameplay groups.
		if not w.is_in_group("walkable"): continue
		if w == current or (is_instance_valid(current) and current.modular and w.modular):
			continue
		var h2: float = w.height_at(world_point)
		if h2 < 0.0:
			continue
		if is_instance_valid(current) and (current.modular or w.modular):
			var edge: Vector2 = current.edge_near(world_point)
			var next: Vector2 = w.edge_near(edge)
			if edge.distance_to(next) <= 1.0 and absf(current.edge_height(edge) - w.edge_height(next)) <= 5.0:
				return [h2, w]
			continue
		if w.district or h2 <= w.mount_height():
			return [h2, w]
	return [0.0, null]


## Accept both the direction along the ground and the apparent slope on screen.
func ramp_intent(pos: Vector2, input: Vector2) -> float:
	var ground := input.dot(up_dir(pos))
	var drawn := input.dot(drawn_up_dir(pos))
	return ground if absf(ground) > absf(drawn) else drawn


## Score an approach in floor tiles, including a margin beyond each corner.
## Only connected decks may lead onto an elevated end.
func _approach(pos: Vector2, input: Vector2, deck_height: float) -> float:
	if height == base_height or not (deck_height == base_height or deck_height == height):
		return 0.
	var climb := deck_height == base_height
	var intent := ramp_intent(pos,input) * (1. if climb else -1.)
	if intent < .33:
		return 0.
	var axis := _floor(high_point - low_point).normalized()
	# Isometric diagonals overlap on screen. Reject movement parallel to
	# the entrance in floor coordinates, even if it looks uphill.
	var heading := _floor(input).normalized()
	if heading.dot(axis) * (1. if climb else -1.) < .18:
		return 0.
	var delta := _floor(to_local(pos) - (low_point if climb else high_point)) * .5
	var distance := delta.dot(axis) * (-1. if climb else 1.)
	var offset := delta.dot(axis.orthogonal())
	var half_width := _floor(outline[3] - outline[0]).length() * .25
	if distance < -.06 or distance > .74 or absf(offset) > half_width + .31:
		return 0.
	# Don't pull a passing player back toward a corner they are leaving.
	if absf(offset) > half_width * .65 and offset * heading.dot(axis.orthogonal()) > .14:
		return 0.
	return intent + .6 - distance * .5 - absf(offset) * .45


func guided_input(pos: Vector2, input: Vector2) -> Vector2:
	if modular:
		var intent := ramp_intent(pos, input.normalized())
		var travel := up_dir(pos) * signf(intent)
		var across := (outline[3] - outline[0]).normalized()
		var lateral := _floor(to_local(pos)).dot(_floor(across).normalized()) * .5
		# Steer inside the corner before advancing past the lip. Ease off
		# near the center so the player can reverse without zigzagging.
		var correction := clampf(lateral * 2.35, -1.45, 1.45)
		var speed := input.length()
		return (travel - across * correction).normalized() * speed
	var along := input.dot(drawn_up_dir(pos))
	return (up_dir(pos) * along + center_pull(pos) * absf(along)).limit_length()


## The stairs to steer by for someone pushing 'input' (screen direction) at 'pos', or null:
## on the stairs, at their bottom pushing up them, or on the landing at their top pushing down.
static func stairs_for(tree: SceneTree, pos: Vector2, piece: Node, input: Vector2) -> Node:
	if input == Vector2.ZERO:
		return null
	var direction := input.normalized()
	var best: Node = null
	var score := 0.
	if piece != null and is_instance_valid(piece):
		if piece.modular:
			if piece.base_height < piece.height:
				return piece if absf(piece.ramp_intent(pos,direction)) >= .24 else null
			for ramp in piece.connections:
				var candidate: float = ramp._approach(pos,direction,piece.height)
				if candidate > score:
					score = candidate
					best = ramp
			return best
		if piece.on_stairs(pos):
			return piece
		if piece.near_top(pos) and input.normalized().dot(-piece.drawn_up_dir(pos)) > 0.35:
			return piece
		return null
	for w in _nearby(tree,pos):
		if not w.is_in_group("walkable"): continue
		if w.modular:
			if w.base_height == 0 and pos.distance_squared_to(w.global_position) < 640000.:
				var candidate: float = w._approach(pos,direction,0.)
				if candidate > score:
					score = candidate
					best = w
			continue
		if w.near_bottom(pos) and input.normalized().dot(w.drawn_up_dir(pos)) > 0.35:
			return w
	return best


## How far up the stairs (0..1) the wall under them starts: past the first steps, and at
## least 50 pixels in (so someone stepping on at the bottom never touches it).
func block_from() -> float:
	return clampf(maxf(BLOCK_FROM, 60.0 / maxf(_up_vector_length(), 1.0)), 0.0, 0.6)


## From the ground you can step onto the stairs anywhere below the wall under them.
func mount_height() -> float:
	if modular:
		return district_lift + 24.0
	return maxf(MOUNT_HEIGHT, height * block_from() + 4.0)

## The parts people on the ground can't walk into (local polygons).
func ground_block_polygons() -> Array:
	if district:
		return []
	if modular and base_height > district_lift:
		return [] if open_below else _clipped([outline])
	var result := []
	if stairs_outline.size() == 4:
		var s := stairs_outline
		var bf := block_from()
		result.append(PackedVector2Array([s[0].lerp(s[3], bf), s[1].lerp(s[2], bf), s[2], s[3]]))
	else:
		var a := _floor(low_point)
		var ab := _floor(high_point) - a
		var n := Vector2(-ab.y, ab.x).normalized() * 100.0
		var base := a + ab * block_from()
		var far := ab.normalized() * 100.0
		var half := PackedVector2Array([_screen(base - n), _screen(base + n), _screen(base + n + far), _screen(base - n + far)])
		var stairs: Array = [outline]
		if flat_outline.size() >= 3:
			stairs = Geometry2D.clip_polygons(outline, flat_outline)
		for st in stairs:
			for piece in Geometry2D.intersect_polygons(st, half):
				result.append(piece)
	if not open_below and flat_outline.size() >= 3:
		result.append(flat_outline)
	return _clipped(result)


func _clipped(polys: Array) -> Array:
	if clip_to.size() < 3:
		return polys
	var out := []
	for p in polys:
		for part in Geometry2D.intersect_polygons(p, clip_to):
			out.append(part)
	return out


## What enemies' pathfinding should treat as blocked on the ground (world polygons): the whole
## stairs (they walk up via entry_point on purpose) and the landing unless it's open below.
func nav_obstructions() -> Array:
	if district or (modular and open_below):
		return []
	var polys: Array = [outline]
	if open_below and flat_outline.size() >= 3:
		polys = [stairs_outline] if stairs_outline.size() == 4 else Geometry2D.clip_polygons(outline, flat_outline)
	var out := []
	for p in _clipped(polys):
		var g := PackedVector2Array()
		for v in p:
			g.append(to_global(v))
		out.append(g)
	return out


func _make_ground_blockers() -> void:
	var body := StaticBody2D.new()
	body.name = "GroundBlock"
	body.collision_layer = GROUND_BLOCK_LAYER
	body.collision_mask = 0
	for poly in ground_block_polygons():
		if poly.size() < 3:
			continue
		var c := CollisionPolygon2D.new()
		c.polygon = poly
		body.add_child(c)
	add_child(body)
