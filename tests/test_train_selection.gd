extends SceneTree

func _initialize():
	call_deferred("_run")


func snap(id):
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/train_"+id+".png")


func _run():
	var run = root.get_node("Run")
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.choose("start")
	assert(not menu.busy)
	var roster = menu.roster
	for i in 6:
		var pt = Vector2((roster.EDGES[i]+roster.EDGES[i+1])*.5,550)
		var motion = InputEventMouseMotion.new()
		motion.position = menu.get_global_transform()*pt
		root.push_input(motion,true)
		assert(roster.preview.hero == roster.SEATS[i])
		var click = InputEventMouseButton.new()
		click.position = motion.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click,true)
		click.pressed = false
		root.push_input(click,true)
		assert(roster.chosen == roster.SEATS[i])
		await process_frame
		if i == 4:
			await create_timer(.9).timeout
			await snap("hotwire")
	if "--preview" in OS.get_cmdline_user_args():
		menu.choose("options")
		await process_frame
		await snap("options")
		menu.options_panel.close()
		menu.choose("mechanics")
		await process_frame
		await snap("guide")
		menu.guide.closed.emit()
		await process_frame
	roster.focus_seat("photographer",true)
	menu.choose("start")
	for i in 250:
		await process_frame
		if current_scene and current_scene != menu and paused:
			break
	assert(run.character == "photographer" and run.roster_confirmed)
	var loadout = current_scene.find_children("*","CanvasLayer",true,false)
	for kind in ["augment","equipment"]:
		if "--preview" in OS.get_cmdline_user_args():
			await create_timer(.6).timeout
			await snap(kind)
		var found := false
		for node in loadout:
			if is_instance_valid(node) and node.get_script() == load("res://scripts/run/loadout_screen.gd"):
				assert(node.get_child(0).kind == kind)
				node.get_child(0).choose(0)
				found = true
				break
		assert(found)
		await process_frame
	assert(run.loadout_done)
	run.add_chips(["passive_1","passive_1","passive_1","passive_2"])
	var inv = current_scene.find_child("RunInventory",true,false)
	assert(inv)
	# Loadout closes before the city has finished staging the first fight.
	var director = get_first_node_in_group("run_director")
	for frame in 600:
		if director.phase==director.Phase.FIGHT: break
		await process_frame
	assert(director.phase==director.Phase.FIGHT and not paused)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_TAB
	root.push_input(key,true)
	await process_frame
	assert(inv.backdrop and paused)
	var strip = inv.panel.get_child(0)
	assert("7s cooldown" in strip.effect("freeze_frame",3))
	assert("10%" in strip.effect("perfect_focus",1))
	await snap("passives")
	inv.close()
	if "--preview" in OS.get_cmdline_user_args():
		await create_timer(.6).timeout
		await snap("hud")
	# Finish background loads before tearing down the renderer.
	if DisplayServer.get_name() != "headless":
		for kind in director.ENEMY_SCENES:
			assert(director._enemy_scene(kind))
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("Train selection and pink chips OK")
	quit()
