extends NavigationRegion2D
## Works out where enemies can walk, so they find their way AROUND props instead of getting
## stuck on them. When the level starts it takes the floor area and cuts out the base
## (Footprint) of every prop under the Props node. Move, add or remove props freely: this
## re-does itself every time the level loads.
## Areas that are still locked (see scripts/run/round_director.gd) are cut out too, and it's
## worked out again whenever one opens.

@export var props_path: NodePath = ^"../Props"
## The walkable floor, as corner points (matches the test grid: 40 tiles of 128 x 64).
@export var floor_outline := PackedVector2Array([Vector2(0, -1280), Vector2(2560, 0), Vector2(0, 1280), Vector2(-2560, 0)])
## How far enemies keep from prop edges (about their own width).
@export var keep_away := 44.0

## Locked areas (corner points, in world space): enemies can't go there.
var blocked: Array = []
## More walkable floor (corner points, in world space), e.g. the map pieces of a cell-built map.
var extra_floor: Array = []
var city = null


func _physics_process(_delta: float) -> void:
	if city and city.enabled != enabled:
		city.sync_enabled(enabled)


func _ready() -> void:
	# CellDirector builds the real streets. A temporary default floor can
	# survive in the navigation server and route actors outside the map.
	if not get_node_or_null("../CellDirector"):
		rebake()


func rebake() -> void:
	if city:
		city.invalidate()
		city.rebuild(self)
		return
	var nav := NavigationPolygon.new()
	nav.agent_radius = keep_away
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(floor_outline)
	for outline in extra_floor:
		var pts := PackedVector2Array()
		for p in outline:
			pts.append(global_transform.affine_inverse() * p)
		source.add_traversable_outline(pts)
	var obstacles := []
	var props := get_node_or_null(props_path)
	if props:
		_add_props(props, obstacles)
	# stairs and landings: on the ground they're in the way (enemies walk up them on purpose,
	# from the bottom of the stairs - see npc_wander.gd)
	for w in get_tree().get_nodes_in_group("walkable"):
		for poly in w.nav_obstructions():
			var pts := PackedVector2Array()
			for p in poly:
				pts.append(global_transform.affine_inverse() * p)
			obstacles.append(pts)
	for poly in blocked:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(global_transform.affine_inverse() * p)
		obstacles.append(pts)
	# obstacles that overlap or share an edge are merged first: edges lying on top of each other
	# make the navigation mesh fail to load
	for poly in _merge(obstacles):
		source.add_obstruction_outline(poly)
	NavigationServer2D.bake_from_source_geometry_data(nav, source)
	_finish_bake(nav)


# Every prop's base (Footprint, and Footprint2, 3... for props made of several parts). Map cells
# (nodes marked "container") hold their props one level down.
func _add_props(parent: Node, out: Array) -> void:
	for prop in parent.get_children():
		if prop.get_meta("container", false):
			_add_props(prop, out)
			continue
		for foot in prop.get_children():
			if not (foot is CollisionPolygon2D) or not String(foot.name).begins_with("Footprint"):
				continue
			var xf: Transform2D = foot.global_transform
			var pts := PackedVector2Array()
			for p in foot.polygon:
				pts.append(global_transform.affine_inverse() * (xf * p))
			out.append(pts)


static func bounds(poly: PackedVector2Array) -> Rect2:
	var rect := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		rect = rect.expand(point)
	return rect


# Unions of the obstacles (each grown by a pixel so ones that just touch are joined too).
static func _merge(polys: Array) -> Array:
	var merged := []
	var boxes: Array[Rect2] = []
	for poly in polys:
		if poly.size() < 3:
			continue
		# Preserve straight corners to avoid tiny bevel edges on large city meshes.
		var grown := Geometry2D.offset_polygon(poly, 1.0, Geometry2D.JOIN_MITER)
		if grown.is_empty():
			continue
		var cur: PackedVector2Array = grown[0]
		var box := bounds(cur)
		var i := 0
		while i < merged.size():
			if box.intersects(boxes[i], true) and not Geometry2D.intersect_polygons(cur, merged[i]).is_empty():
				# the union's outline is its biggest part (any others are holes inside it)
				var best := PackedVector2Array()
				var best_area := 0.0
				for part in Geometry2D.merge_polygons(cur, merged[i]):
					var a := absf(_area(part))
					if a > best_area:
						best_area = a
						best = part
				if best.is_empty():
					best = merged[i]
				cur = best
				box = bounds(cur)
				boxes.remove_at(i)
				merged.remove_at(i)
				i = 0
				continue
			i += 1
		merged.append(cur)
		boxes.append(box)
	return merged


func _finish_bake(nav: NavigationPolygon) -> void:
	navigation_polygon = nav
	if nav.get_polygon_count() == 0:
		push_warning("EnemyNavigation: nothing walkable was found - check Floor Outline.")


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s / 2.0
