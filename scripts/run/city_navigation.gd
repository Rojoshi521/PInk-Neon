extends RefCounted
## Bake overlapping input rectangles, trimmed to shared straight edges. A
## diamond-shaped block may affect several rectangles, including its rims.
const SIZE := Vector2(2048, 1280)
const ORIGIN := Vector2(-1024, -256)
const BORDER := 96.0
var director
var blocks := {}
var geometry := {}
var dirty := {}
var regions := {}
var enabled := true
var in_arena := false
var arena_region: NavigationRegion2D
var last_count := 0
var last_usec := 0


func register(owner_node, grid: Vector2i, block: Node2D):
	director = owner_node
	blocks[grid] = block
	dirty[grid] = true
	# A lower neighbour insets the high side of the street.
	for offset in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
		var near: Vector2i = grid + offset
		if geometry.has(near) and geometry[near].floor != director._street_outline(near):
			dirty[near] = true


func invalidate(prop: Node = null):
	if prop and director.arena and director.arena.is_ancestor_of(prop):
		return
	while prop:
		if prop.has_meta("grid"):
			dirty[prop.get_meta("grid")] = true
			return
		prop = prop.get_parent()
	for grid in blocks:
		dirty[grid] = true


func sync_enabled(value: bool):
	enabled = value
	if arena_region: arena_region.enabled = value and in_arena
	for region in regions.values():
		region.enabled = enabled and not in_arena


func _obstacles(nav, block: Node2D) -> Array:
	var obstacles := []
	nav._add_props(block, obstacles)
	for child in block.find_children("*", "Node2D", true, false):
		if child.is_in_group("walkable"):
			obstacles.append_array(child.nav_obstructions())
	return obstacles


func _touch(bounds: Rect2, affected: Dictionary):
	var lo := Vector2i(((bounds.position - ORIGIN) / SIZE).floor())
	var hi := Vector2i(((bounds.end - ORIGIN) / SIZE).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			affected[Vector2i(x, y)] = true


func _update(nav, grid: Vector2i, affected: Dictionary):
	var floor_poly: PackedVector2Array = director._street_outline(grid)
	var bounds: Rect2 = nav.bounds(floor_poly)
	var obstacles := _obstacles(nav, blocks[grid])
	var boxes: Array[Rect2] = []
	for poly in obstacles:
		var box: Rect2 = nav.bounds(poly) if not poly.is_empty() else Rect2()
		boxes.append(box)
		bounds = bounds.merge(box)
	if geometry.has(grid):
		_touch(geometry[grid].bounds.grow(BORDER), affected)
	geometry[grid] = {"floor":floor_poly, "bounds":bounds, "obs":obstacles, "boxes":boxes}
	_touch(bounds.grow(BORDER), affected)


func _bake(nav, index: Vector2i):
	var clip := Rect2(ORIGIN + Vector2(index) * SIZE, SIZE).grow(BORDER)
	var source := NavigationMeshSourceGeometryData2D.new()
	var obstacles := []
	for block in geometry.values():
		if not clip.intersects(block.bounds, true):
			continue
		source.add_traversable_outline(block.floor)
		for i in block.obs.size():
			if clip.intersects(block.boxes[i], true):
				obstacles.append(block.obs[i])
	for poly in nav._merge(obstacles):
		source.add_obstruction_outline(poly)
	var mesh := NavigationPolygon.new()
	mesh.agent_radius = nav.keep_away
	mesh.baking_rect = clip
	mesh.border_size = BORDER
	NavigationServer2D.bake_from_source_geometry_data(mesh, source)
	if mesh.get_polygon_count() == 0:
		if regions.has(index):
			regions[index].queue_free()
			regions.erase(index)
		return
	if not regions.has(index):
		var region := NavigationRegion2D.new()
		region.enabled = enabled
		nav.add_child(region)
		regions[index] = region
	regions[index].navigation_polygon = mesh


func rebuild(nav) -> bool:
	var start := Time.get_ticks_usec()
	last_count = 0
	var arena: Node2D = director.arena
	var switched := in_arena != (arena != null)
	if nav.city == null or switched:
		nav.city = self
		if arena_region:
			arena_region.queue_free()
			arena_region = null
		in_arena = arena != null
		sync_enabled(nav.enabled)
	if in_arena:
		# Unregister the whole temporary region on exit. Clearing a mesh
		# resource alone can leave the old floor available to path queries.
		var outline: PackedVector2Array = director.CellBuilder.outline(director.CellDB.BossCells.SIZE)
		for i in outline.size():
			outline[i] += director.ARENA_ORIGIN
		var source := NavigationMeshSourceGeometryData2D.new()
		source.add_traversable_outline(outline)
		for poly in nav._merge(_obstacles(nav, arena)):
			source.add_obstruction_outline(poly)
		var mesh := NavigationPolygon.new()
		mesh.agent_radius = nav.keep_away
		NavigationServer2D.bake_from_source_geometry_data(mesh, source)
		if not arena_region:
			arena_region = NavigationRegion2D.new()
			arena_region.enabled = enabled
			nav.add_child(arena_region)
		arena_region.navigation_polygon = mesh
		last_count = 1
	else:
		var affected := {}
		for grid in dirty:
			_update(nav, grid, affected)
		dirty.clear()
		for index in affected:
			_bake(nav, index)
		last_count = affected.size()
	last_usec = Time.get_ticks_usec() - start
	return switched or last_count > 0
