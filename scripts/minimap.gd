extends Node2D
## A small map in the top-right corner: the floor (road, concrete, metal yard), buildings and
## other solid things, stairs/landings, you (pink arrow, pointing the way you face) and every
## henchman who's up (red dots). It's drawn the same way round as the game (a diamond), so
## up on the map is up on screen. Hidden while you're inside a building. M shows/hides it.

@export var map_width := 300.0                ## Width of the map on screen (pixels). Height is half.
@export var margin := Vector2(20, 20)         ## Gap from the top-right corner of the screen.
@export var world_path: NodePath = ^"../../World"
@export var floor_path: NodePath = ^"../../Floor"
@export var nav_path: NodePath = ^"../../EnemyNavigation"
@export var enemy_dot_size := 3.5
@export var show_map := true                  ## Press M in the game to switch.

const C_PANEL := Color(0.04, 0.03, 0.06, 0.82)
const C_BORDER := Color(1.0, 0.45, 0.8, 0.85)
const C_CONCRETE := Color(0.22, 0.2, 0.25)
const C_ROAD := Color(0.11, 0.11, 0.14)
const C_CROSSWALK := Color(0.3, 0.3, 0.33)
const C_METAL := Color(0.27, 0.27, 0.33)
const C_SOLID := Color(0.58, 0.5, 0.58)
const C_CLIMB := Color(0.55, 0.4, 0.75)
const C_PLAYER := Color(1.0, 0.45, 0.8)
const C_ENEMY := Color(1.0, 0.15, 0.15)

var _min := Vector2.ZERO        # world bounds of the map
var _scale := 1.0
var _size := Vector2.ZERO
var _terrain: Node2D            # drawn once (it doesn't change)
var _ready_done := false


func _ready() -> void:
	z_index = 5
	_terrain = Terrain.new()
	_terrain.show_behind_parent = true      # the dots (drawn by this node) go on top
	_terrain.map = self
	add_child(_terrain)
	call_deferred("_measure")      # wait until the level has built its pieces


func _measure() -> void:
	var outline := PackedVector2Array()
	var nav := get_node_or_null(nav_path)
	if nav and "floor_outline" in nav:
		outline = nav.floor_outline
	if outline.size() < 3:
		return
	var lo := outline[0]
	var hi := outline[0]
	for p in outline:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	_min = lo
	_scale = map_width / maxf(hi.x - lo.x, 1.0)
	_size = (hi - lo) * _scale
	_terrain.outline = outline
	_ready_done = true
	_terrain.queue_redraw()


## World position -> position on the little map (relative to its top-left corner).
func to_map(p: Vector2) -> Vector2:
	return (p - _min) * _scale


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		show_map = not show_map


func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	position = Vector2(view.x - _size.x - margin.x, margin.y)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	# hidden while indoors (the rooms are far off the map)
	var indoors := p != null and _ready_done and not Rect2(Vector2.ZERO, _size).grow(40).has_point(to_map(p.global_position))
	visible = show_map and _ready_done and not indoors
	queue_redraw()


func _draw() -> void:
	if not _ready_done:
		return
	# enemies
	for h in get_tree().get_nodes_in_group("npc"):
		if h.get("dead") == true:
			continue
		var m := to_map(h.global_position)
		draw_circle(m, enemy_dot_size + 1.2, Color(0, 0, 0, 0.8))
		draw_circle(m, enemy_dot_size, C_ENEMY)
	# you: an arrow the way you face
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		var m := to_map(p.global_position)
		var dir := Vector2.RIGHT
		if p.has_method("facing_vector"):
			dir = p.facing_vector()
		var side := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([m + dir * 8.0, m - dir * 5.0 + side * 5.0, m - dir * 2.5, m - dir * 5.0 - side * 5.0])
		draw_colored_polygon(tri, C_PLAYER)
		tri.append(tri[0])
		draw_polyline(tri, Color(0, 0, 0, 0.9), 1.2)


## The part that doesn't change: floor, buildings, stairs, the map's edge. Drawn once.
class Terrain extends Node2D:
	var map
	var outline := PackedVector2Array()

	func _draw() -> void:
		if outline.size() < 3:
			return
		var edge := PackedVector2Array()
		for q in outline:
			edge.append(map.to_map(q))
		# panel behind the diamond
		var r: Rect2 = Rect2(Vector2.ZERO, map._size).grow(8)
		draw_rect(r, C_PANEL)
		draw_rect(r, C_BORDER, false, 1.5)
		draw_colored_polygon(edge, C_CONCRETE)
		# floor tiles: road / crosswalk / metal yard shades (the dark ring outside the map is skipped)
		var floor: Node = map.get_node_or_null(map.floor_path)
		if floor:
			var hw: float = 128.0 * float(map._scale)
			var hh: float = 64.0 * float(map._scale)
			for t in floor.get_children():
				if not (t is Sprite2D) or t.texture == null or t.modulate != Color.WHITE:
					continue
				var tex_name: String = t.texture.resource_path.get_file()
				var col := C_CONCRETE
				if tex_name.begins_with("floor_floor_03"):
					col = C_CROSSWALK
				elif tex_name.begins_with("floor_floor_01") or tex_name.begins_with("floor_floor_02") or tex_name.begins_with("floor_floor_04"):
					col = C_ROAD
				elif tex_name.begins_with("floor_floor_1") and tex_name.substr(13, 1) in ["1", "2", "3", "4", "5"]:
					col = C_METAL
				if col == C_CONCRETE:
					continue
				var c: Vector2 = map.to_map(t.position)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hh), c + Vector2(hw, 0), c + Vector2(0, hh), c + Vector2(-hw, 0)]), col)
		# solid things (buildings, walls, props) and stairs/landings
		var world: Node = map.get_node_or_null(map.world_path)
		if world:
			for body in world.find_children("*", "StaticBody2D", true, false):
				if not (body.collision_layer & 1) and not (body.collision_layer & 4):
					continue
				for s in body.get_children():
					if s is CollisionPolygon2D and s.polygon.size() >= 3:
						var pts := PackedVector2Array()
						for q in s.polygon:
							pts.append(map.to_map(s.global_transform * q))
						if Geometry2D.triangulate_polygon(pts).size() > 0:
							draw_colored_polygon(pts, C_SOLID)
		for w in map.get_tree().get_nodes_in_group("walkable"):
			var pts2 := PackedVector2Array()
			for q in w.outline:
				pts2.append(map.to_map(w.to_global(q)))
			if pts2.size() >= 3 and Geometry2D.triangulate_polygon(pts2).size() > 0:
				draw_colored_polygon(pts2, C_CLIMB)
		edge.append(edge[0])
		draw_polyline(edge, Color(0.75, 0.6, 0.75), 1.5)
