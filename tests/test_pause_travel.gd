extends SceneTree
var preview := "--preview" in OS.get_cmdline_user_args()
var errors := 0

class TestLamp extends Node2D:
	var colour := "orange"
	func covers(_point,_height): return true
	func is_lit(): return true

func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		errors += 1


func esc():
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)


func shot(tag: String):
	if preview:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/play_"+tag+".png")


func _run():
	print("Initial window mode ",DisplayServer.window_get_mode())
	check(ProjectSettings.get_setting("display/window/size/mode")==Window.MODE_FULLSCREEN,"Startup mode")
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.rival_chance = 0.
	d.event_chance = 0.
	for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	var p = d._player()
	while d.phase!=d.Phase.FIGHT: await process_frame
	for enemy in d.alive:
		enemy.set_physics_process(false)
	var cone = p.get_node("AimCone")
	await process_frame
	await process_frame
	await shot("pointer")
	esc()
	await process_frame
	var menu = level.get_node_or_null("PauseMenu")
	check(menu and paused and not cone.reticle.visible,"Escape should pause")
	if not menu:
		quit(1)
		return
	var before: float = run.combat_seconds
	await shot("pause")
	for i in [1,2]:
		menu.buttons[i].pressed.emit()
		await process_frame
		check(menu.page and menu.page.visible and paused,"Open page")
		await shot("options" if i==1 else "guide")
		if i==1:
			menu.page.open_sound()
			esc()
			check(menu.page and not menu.page.sound.visible and paused,"Sound back to options")
		esc()
		await process_frame
		check(not menu.page and menu.board.visible and paused,"Return to pause")
	check(run.combat_seconds==before,"Pause should freeze the run")
	esc()
	await process_frame
	await process_frame
	check(not paused and cone.reticle.visible and not level.has_node("PauseMenu"),"Resume with Esc")
	for l in get_nodes_in_group("light_fixture"): l.remove_from_group("light_fixture")
	var lamp := TestLamp.new()
	level.add_child(lamp)
	lamp.add_to_group("light_fixture")
	# Exercise the live repeat timer. Fresh lamp contact should hit on landing.
	p.debuffs.clear()
	p.exposure = 0.
	p.in_light = true
	run.add_chip("afterglow")
	var start: Vector2 = p.global_position
	p.traverse_to(start+Vector2(25,0),null,.25,50.,false,"Zip line",start)
	for i in 4: await physics_frame
	check(p.light_immune() and not p.in_light and p.exposure==0. and not p.debuffs.has("slow"),"Zip line should bypass exposure and contact")
	while p._vaulting: await physics_frame
	await physics_frame
	check(not p.light_immune() and p.exposure>0. and p.debuffs.has("slow"),"Destination light should hit on arrival")
	check(p.reserves.afterglow==0.,"Landing back inside the light should not pay Afterglow")
	lamp.remove_from_group("light_fixture")
	p.debuffs.clear()
	p.exposure = 0.
	p.warded = false
	p.traverse_to(start,null,.25,0.,false,"Wall run",start-Vector2(60,20),start+Vector2(60,40))
	check(p.light_immune(),"Wall run")
	var hp: float = p.health+p.shield
	p.weapon_index = 1
	for hue in ["red","orange","purple","blue","green","pink"]: p.light_hit(hue,null)
	p.hit(15.,p.global_position,Vector2.ZERO,{"kind":"light"})
	check(p.health+p.shield==hp and p.debuffs.is_empty() and not p.warded and p.weapon_index==1 and p.exposure==0.,"All six colors")
	while p._vaulting: await physics_frame
	check(not p.light_immune(),"Wall arrival")
	await physics_frame
	check(p.reserves.afterglow>0.,"Leaving the light should pay Afterglow on arrival")
	p.slam_to(p.global_position,0.,50.,null,.12)
	check(p.light_immune(),"Kinetic leap")
	while p._vaulting: await process_frame
	check(not p.light_immune(),"Leap landing")
	p.start_thrust(.12)
	check(p.light_immune(),"Thruster pack")
	while p.thrust_time>0: await physics_frame
	check(not p.light_immune(),"Thruster expiry")
	p.velocity_time = .1
	check(p.light_immune(),"Velocity")
	while p.velocity_time>0: await physics_frame
	check(not p.light_immune(),"Velocity expiry")
	d.terrain.ride = p.global_position+Vector2(35,18)
	check(p.light_immune(),"Rail ride")
	d.terrain.ride = Vector2.INF
	p.phase_dash(1.)
	check(p.light_immune(),"Phase Dash")
	while p.dash_timer>0: await physics_frame
	check(not p.light_immune(),"Phase Dash end")
	esc()
	await process_frame
	menu = level.get_node("PauseMenu")
	menu.buttons[0].pressed.emit()
	await process_frame
	check(not paused,"Resume button")
	esc()
	await process_frame
	menu = level.get_node("PauseMenu")
	if "--quit-button" in OS.get_cmdline_user_args():
		print("Testing Quit, failures ",errors)
		menu.buttons[4].pressed.emit()
		for i in 6: await process_frame
		quit(1)
		return
	menu.buttons[3].pressed.emit()
	await scene_changed
	check(not paused and current_scene.name=="MainMenu" and Engine.time_scale==1.,"Main menu return")
	current_scene.queue_free()
	await process_frame
	# Allow the dummy audio mixer to finish the menu transition.
	OS.delay_msec(100)
	await process_frame
	print("Pause and travel checks, failures ",errors)
	quit(1 if errors else 0)
