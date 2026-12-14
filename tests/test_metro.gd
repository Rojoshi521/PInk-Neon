extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	print("Viewport ", root.size, " menu ",menu.global_position, " canvas ",menu.get_global_transform())
	print("Loop mode ", menu.music.stream.loop_mode, " length ", menu.music.stream.get_length())
	for i in 4:
		if i > 0:
			var key := InputEventKey.new()
			key.keycode = KEY_DOWN
			key.pressed = true
			root.push_input(key,true)
			key.pressed = false
			root.push_input(key,true)
		assert(menu.selected == i)
		var frames := 72 if "--reel" in OS.get_cmdline_user_args() else 32
		for j in frames:
			await process_frame
		if "--preview" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/metro%d.png" % i)
		assert(menu.item_at(menu.ITEMS[i].rect.get_center()) == i)
	assert(menu.train.riders.size() == 6)
	assert(menu.music.playing == root.get_node("Settings").menu_music)
	menu.choose("options")
	await process_frame
	assert(menu.options_panel.visible)
	if "--reel" in OS.get_cmdline_user_args():
		await create_timer(1.0).timeout
	menu.options_panel.close()
	assert(not menu.busy)
	assert(menu.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	menu.music.stop()
	await create_timer(.15).timeout
	print("Metro OK")
	quit()
