extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/test_terrain.gd
const Art = preload("res://scripts/map/city_art.gd")
const Ground = preload("res://scripts/map/city_ground.gd")
const DB = preload("res://scripts/map/cell_db.gd")
const Piece = preload("res://scripts/map/piece_builder.gd")
const Layout = preload("res://scripts/map/map_layout.gd")
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		errors += 1


func _run() -> void:
	for name in Art.Atlas.REGIONS:
		var region: Array = Art.Atlas.REGIONS[name]
		var size := Art.texture(region[0]).get_size()
		check(Rect2(Vector2.ZERO, size).encloses(region[1]), "Out of bounds: " + name)
	for name in Ground.TILES:
		var tile := Ground.tile(name, Vector2.ZERO)
		for p in tile.uv:
			check(Rect2(Vector2.ZERO,tile.texture.get_size()).has_point(p), "Invalid UV: " + name)
		tile.free()
	for key in Art.VARIANTS:
		for variant in Art.VARIANTS[key]:
			check(Art.Atlas.REGIONS.has(variant), "Missing variant: " + variant)
	var stage = load("res://scenes/levels/sakura_crossing.tscn").instantiate()
	root.add_child(stage)
	var advance := InputEventKey.new()
	advance.physical_keycode = KEY_N
	advance.pressed = true
	var seen := {}
	var layout := Layout.new()
	for cell in DB.cells_of("district"):
		for frame in 4:
			await physics_frame
		var piece: Dictionary = stage.layout.pieces[Vector2i.ZERO]
		check(piece.cells[0].id == cell.id, "Preview order: " + cell.id)
		check(Piece.problems(piece).is_empty(), "Invalid piece: " + cell.id)
		layout.place(piece, Vector2i(seen.size(),0))
		seen[cell.id] = true
		var fixtures := get_nodes_in_group("light_fixture")
		var expected := 1
		if cell.get("handmade", false):
			expected = cell.props.filter(func(p): return p[0] in ["Streetlamp", "LampOff", "Betty", "HalfWall", "FloorLight"]).size()
		check(fixtures.size() == expected, "Unexpected fixture count: " + cell.id)
		for fixture in fixtures:
			var s: Sprite2D = fixture.get_node("Sprite")
			var sheet := s.texture
			fixture._set_colour("green")
			check(s.texture == sheet and s.material.get_shader_parameter("tube") == fixture.LIGHT.green,
				"Light changed sheet or lost tint: " + cell.id)
			fixture._set_power(0.0)
			check(s.material.get_shader_parameter("power") == 0.0, "Light stayed on: " + cell.id)
		stage._unhandled_input(advance)
	check(stage.first_landmark == "district/sakura_crossing","Preview did not loop")
	stage.free()
	for spot in layout.pieces:
		var node := Piece.build(layout.pieces[spot], 38)
		var rim = node.get_node("Rim")
		rim.connect_piece(spot, layout)
		check(rim.exposed == [true, spot.x == seen.size()-1, true, spot.x == 0],
			"Rim at internal seam: " + str(spot))
		node.free()
	print("%d regions, %d surfaces, %d playable district previews, %d failures" % [
		Art.Atlas.REGIONS.size(), Ground.TILES.size(), seen.size(), errors])
	quit(1 if errors else 0)
