extends SceneTree
## Two connected cells at a shared level-two pedestrian crossing.
const CB = preload("res://scripts/map/cell_builder.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1920,1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := Node2D.new()
	world.y_sort_enabled = true
	world.scale = Vector2.ONE*.68
	world.position = Vector2(655,142)
	vp.add_child(world)
	for i in 2:
		var cell := CB.CellDB.Network.make_cell(["alley","street"][i],["2243","2322"][i])
		var node := CB.build(cell,39)
		node.position = CB.tile_pos(7*i,0)
		world.add_child(node)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	vp.get_texture().get_image().save_png("res://tests/results/city_routes.png")
	quit()
