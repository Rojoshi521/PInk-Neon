extends SceneTree
## Render the walk-around level with the actual player, light and camera.
## Godot --path . --script res://tests/render_terrain.gd
const Piece = preload("res://scripts/map/piece_builder.gd")
const Cells = preload("res://scripts/map/cell_db.gd")

func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	seed(39)
	var vp := SubViewport.new()
	vp.size = Vector2i(1480, 940)
	vp.world_2d = World2D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage = load("res://scenes/levels/sakura_crossing.tscn").instantiate()
	vp.add_child(stage)
	stage.get_node("HUD").hide()
	var cam: Camera2D = stage.get_node("Player/Camera2D")
	cam.position_smoothing_enabled = false
	cam.target_zoom = .86
	cam.zoom = Vector2.ONE * .86
	cam.offset = Vector2(0,-94)
	cam.make_current()
	for i in 16:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://tests/results/sakura_crossing.png")
	print("Sakura Crossing saved")
	vp.remove_child(stage)
	stage.free()
	if OS.get_environment("GALLERY") == "1":
		await _gallery(vp)
	quit()


func _gallery(vp: SubViewport) -> void:
	vp.size = Vector2i(1760, 1590)
	var rng := RandomNumberGenerator.new()
	rng.seed = 65
	var pages := [[], []]
	for theme in Cells.themes():
		if theme != "district":
			pages[0].append(Piece.generate(theme, rng))
	for cell in Cells.cells_of("district"):
		pages[1].append({"theme":"district", "layout":"landmark","cells":[{"id":cell.id,"at":Vector2i.ZERO}]})
	for page in pages.size():
		var holder := Node2D.new()
		vp.add_child(holder)
		for i in mini(9,pages[page].size()):
			var piece: Dictionary = pages[page][i]
			var node := Piece.build(piece,39)
			node.scale = Vector2.ONE * .354
			node.position = Vector2(294 + 586 * (i%3), 194 + 530 * (i/3))
			holder.add_child(node)
			var label := Label.new()
			label.text = Cells.get_cell(piece.cells[0].id).name if page else Cells.THEMES[piece.theme][0]
			label.position = node.position + Vector2(-210,282)
			label.add_theme_font_size_override("font_size",21)
			label.add_theme_color_override("font_color",Color("#ffbadb"))
			label.size.x = 420
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			holder.add_child(label)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://tests/results/terrain_%d.png" % page)
		holder.free()
