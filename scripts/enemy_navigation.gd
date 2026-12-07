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


func _ready() -> void:
	rebake()


func rebake() -> void:
	var nav := NavigationPolygon.new()
	nav.agent_radius = keep_away
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(floor_outline)
	var props := get_node_or_null(props_path)
	if props:
		for prop in props.get_children():
			var foot := prop.get_node_or_null("Footprint") as CollisionPolygon2D
			if foot == null:
				continue
			var xf := foot.global_transform
			var pts := PackedVector2Array()
			for p in foot.polygon:
				pts.append(global_transform.affine_inverse() * (xf * p))
			source.add_obstruction_outline(pts)
	# stairs and landings: on the ground they're in the way (enemies walk up them on purpose,
	# from the bottom of the stairs - see npc_wander.gd)
	for w in get_tree().get_nodes_in_group("walkable"):
		for poly in w.nav_obstructions():
			var pts := PackedVector2Array()
			for p in poly:
				pts.append(global_transform.affine_inverse() * p)
			source.add_obstruction_outline(pts)
	for poly in blocked:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(global_transform.affine_inverse() * p)
		source.add_obstruction_outline(pts)
	NavigationServer2D.bake_from_source_geometry_data(nav, source)
	navigation_polygon = nav
	if nav.get_polygon_count() == 0:
		push_warning("EnemyNavigation: nothing walkable was found - check Floor Outline.")
