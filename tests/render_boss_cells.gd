extends SceneTree
## Render the actual Workshop playtest, including actors, rim and fixtures.
const DB = preload("res://scripts/map/cell_db.gd")

func _initialize():
	call_deferred("_run")

func _run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	var editor = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	var canvas = editor.canvas
	for id in DB.BossCells.SPECS:
		editor._new_cell(DB.BossCells.SIZE,DB.get_cell("boss/"+id))
		editor._toggle_play()
		for frame in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		canvas.view.get_texture().get_image().save_png("res://tests/results/arena_"+id+".png")
		editor._toggle_play()
		await process_frame
	quit()
