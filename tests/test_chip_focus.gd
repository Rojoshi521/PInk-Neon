extends SceneTree
var run

func _initialize():
	call_deferred("_run")


func sample(hue: String, n: int) -> Dictionary:
	run.new_run("volt",hue)
	var totals := {}
	for draw in n:
		var ids: Array = run.chest_offers()
		assert(ids.size()==3)
		var seen := {}
		for id in ids:
			var col: String = run.ChipDB.get_chip(id).color
			assert(col=="corrupted" or not seen.has(col))
			assert(ids.count(id)==1)
			seen[col] = true
			totals[col] = totals.get(col,0)+1
	assert(absf(totals.corrupted/(3.*n)-.12)<.02)
	return totals


func _run():
	run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	seed(683705)
	var n := 3000
	var baseline := sample("",n)
	for hue in run.Synergies.SYNERGIES:
		var totals := sample(hue,n)
		print(hue, " in three choices  %.1f%% -> %.1f%%" % [100.*baseline[hue]/n,100.*totals[hue]/n])
		assert(totals[hue]>baseline[hue]+n*.17)
	run.new_run("volt","orange")
	for chip in run.ChipDB.CHIPS:
		if chip.color=="orange":
			for i in run.STACK_LIMIT: run.add_chip(chip.id)
	var all: Array = run.roll_chips(120)
	assert(all.size()>20)
	for id in all:
		assert(run.ChipDB.get_chip(id).color!="orange" and all.count(id)==1)
	for invalid in ["gold","corrupted","unknown",""]:
		run.new_run("volt",invalid)
		assert(run.chip_focus=="")
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await create_timer(.95).timeout
	var panel = menu.roster.focus_panel
	assert(not panel.visible)
	menu.roster.focus_seat("volt",true)
	assert(panel.visible and panel.selected=="")
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	root.push_input(key,true)
	assert(panel.selected=="pink")
	panel.buttons[""].pressed.emit()
	assert(panel.selected=="")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = panel.buttons.orange.get_global_transform()*Vector2(84,24)
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	assert(panel.selected=="orange")
	await process_frame
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/Chip-Focus.png")
	menu.choose("start")
	await scene_changed
	assert(run.character=="volt" and run.chip_focus=="orange")
	for tick in 250:
		await process_frame
		if paused: break
	assert(paused)
	for node in current_scene.find_children("*","CanvasLayer",true,false):
		if node.get_script()==load("res://scripts/run/loadout_screen.gd"):
			for kind in ["augment","equipment"]:
				assert(node.get_child(0).kind==kind)
				node.get_child(0).choose(0)
				await process_frame
			break
	assert(run.loadout_done and run.chip_focus=="orange")
	await create_timer(.5).timeout
	# Finish the director's background loads before releasing the renderer.
	var director = get_first_node_in_group("run_director")
	if DisplayServer.get_name()!="headless":
		for kind in director.ENEMY_SCENES:
			assert(director._enemy_scene(kind))
	# Finish active music streams before releasing the test scene.
	for voice in current_scene.find_children("*","AudioStreamPlayer",true,false):
		voice.stop()
	await create_timer(.25).timeout
	current_scene.queue_free()
	await process_frame
	await process_frame
	run.new_run()
	assert(run.chip_focus=="")
	print("Focus selection, start, reset, weights, caps and distinct offers OK")
	quit()
