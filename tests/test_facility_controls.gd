extends SceneTree
var lab
var run

func _initialize():
	start.call_deferred()

func key(code):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	root.push_input(e,true)
	e = e.duplicate()
	e.pressed = false
	root.push_input(e,true)
	await process_frame
	await process_frame

func click(panel,point: Vector2,button := MOUSE_BUTTON_LEFT):
	var mouse := InputEventMouseButton.new()
	mouse.button_index = button
	mouse.position = panel.board.get_global_transform_with_canvas()*point
	mouse.pressed = true
	root.push_input(mouse,true)
	mouse = mouse.duplicate()
	mouse.pressed = false
	root.push_input(mouse,true)
	await process_frame
	await process_frame

func start():
	root.get_node("MenuAudio").silent_simulation = true
	run = root.get_node("Run")
	lab = run.training
	lab.enter("protagonist")
	change_scene_to_file("res://scenes/levels/training.tscn")
	await scene_changed
	await key(KEY_F1)
	assert(paused)
	var ui = current_scene.console
	await click(ui,Vector2(115,250))
	assert(ui.page==1 and not ui.kit.chips)
	await click(ui,Vector2(530,260))
	await click(ui,Vector2(530,260))
	assert(ui.kit.chips.size()==2)
	await click(ui,Vector2(530,260),MOUSE_BUTTON_RIGHT)
	assert(ui.kit.chips.size()==1)
	await click(ui,Vector2(153,508))
	assert(ui.page==5)
	await click(ui,Vector2(1360,408))
	assert(ui.cfg.placements.get(Vector2i(4,4))=="water")
	await click(ui,Vector2(565,677))
	assert(ui.popup)
	await click(ui,Vector2(325,242))
	assert(ui.cfg.count==0 and ui.popup.is_empty())
	await click(ui,Vector2(116,784))
	await click(ui,Vector2(951,180))
	await click(ui,Vector2(1544,262))
	assert(lab.scenarios[0].cfg.area==5)
	print("Mouse navigation, chip stacking, painting, dropdown and scenario save OK")
	await key(KEY_ENTER)
	if not current_scene or not current_scene.sim: await scene_changed
	for i in 60: await physics_frame
	assert(current_scene.director.terrain.tiles.has(Vector2i(4,4)) and run.chips.size()==1)
	await key(KEY_F1)
	ui = current_scene.console
	await click(ui,Vector2(100,178))
	await key(KEY_ESCAPE)
	assert(not paused and lab.cfg.area==5)
	var first = current_scene
	await key(KEY_F2)
	if is_instance_valid(first) or not current_scene: await scene_changed
	for i in 30: await physics_frame
	assert(lab.active and lab.cfg.area==5)
	lab.path = "res://tests/results/training_sandbox.cfg"
	lab.award(4)
	lab.save()
	var fresh = lab.get_script().new()
	fresh.restore(lab.path)
	assert(not fresh.save_error and 4 in fresh.awards and fresh.scenarios[0].cfg.placements[Vector2i(4,4)]=="water")
	print("Launch, resume, reset and persistent training records OK")
	await key(KEY_F1)
	ui = current_scene.console
	await click(ui,Vector2(530,923))
	if not current_scene or lab.active: await scene_changed
	assert(not lab.active and not paused)
	print("Exit from training menu OK")
	current_scene.free()
	await process_frame
	quit()
