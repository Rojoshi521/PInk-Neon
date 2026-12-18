extends SceneTree

func _initialize():
	call_deferred("_run")


func ticks(n: int):
	for i in n: await physics_frame


func _run():
	var run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	var key := InputEventKey.new()
	key.keycode = KEY_T
	key.pressed = true
	menu._unhandled_input(key)
	assert(not menu.busy and not menu.roster.training_button.visible)
	menu.roster.focus_seat("protagonist",true)
	assert(menu.roster.training_button.visible)
	menu.roster.training_button.pressed.emit()
	await scene_changed
	for hero in run.CHARACTERS:
		var room = current_scene
		var p = room.get_node("Player")
		var board = room.get_node("HUD/Breakdown")
		var dummy = room.get_node("Dummy")
		assert(run.character==hero and board.total==0.)
		assert(root.get_camera_2d()==room.get_node("Camera2D"))
		var kit = p.abilities.AugDB.BY_RIDER[hero]
		assert(p.abilities.slots.slice(0,4)==kit.slice(0,4))
		var swap := InputEventKey.new()
		swap.pressed = true
		swap.keycode = KEY_5
		room._unhandled_input(swap)
		assert(p.abilities.slots[3]==kit[4])
		room._unhandled_input(swap)
		assert(p.abilities.slots[3]==kit[3])
		p.aim_override = dummy.position-Vector2(0,100)
		await ticks(6)
		if hero!="hotwire": p.current_spread = 0.
		p.fire(p.weapon_stats[p.weapon()])
		await ticks(28)
		print(hero," ",board.amounts)
		assert(board.amounts.has(run.CHARACTERS[hero].weapons[p.weapon()].label))
		assert(not dummy.dead and dummy.health==dummy.max_health and run.kills==0)
		if hero=="protagonist":
			p.position.x = 625
			p.abilities.use(3)
			await ticks(4)
			assert(board.amounts.has("REPULSION"))
			p.abilities.use_equipment()
			await ticks(65)
			print(board.amounts)
			assert(board.amounts.has("SENTRY TURRET"))
			var sum := 0.
			for label in board.ranked:
				sum += board.amounts[label]
				assert(board.amounts[label]<=board.amounts[board.ranked[0]])
			assert(is_equal_approx(sum,board.total))
			if "--preview" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/results/Training.png")
			var reset := InputEventKey.new()
			reset.keycode = KEY_F
			reset.pressed = true
			room._unhandled_input(reset)
			await scene_changed
			await ticks(25)
			assert(current_scene.get_node("HUD/Breakdown").total==0.)
		if hero=="photographer":
			p.abilities.use(2)
			await ticks(22)
			assert(board.amounts.has("RUPTURE"))
			for i in 4:
				dummy.hit(20.,dummy.position,Vector2.RIGHT,{"player":true,"weapon":"rifle"})
			await ticks(30)
			assert(board.amounts.has("DOUBLE EXPOSURE"))
		if hero=="swarm":
			room._unhandled_input(swap)
			p.aim_override = room.get_node("PracticeLight").projected_center()-Vector2(0,80)
			assert(p.abilities.target_light()==room.get_node("PracticeLight"))
			p.abilities.use(3)
			assert(Engine.time_scale<1.)
		if hero=="hotwire":
			assert(Engine.time_scale==1.)
			p.trio._pulse()
			await ticks(3)
			assert(board.amounts.has("SHORT CIRCUIT"))
			p.position.x = 625
			p.abilities.use(2)
			await ticks(4)
			assert(board.amounts.has("SPECTRAL PULSE"))
		if hero=="highscore":
			await ticks(310)
			assert(board.rolling==0. and board.total>0.)
		if hero!="highscore":
			var next = run.CHARACTERS.keys()[run.CHARACTERS.keys().find(hero)+1]
			current_scene.free()
			run.new_run(next)
			change_scene_to_file("res://scenes/levels/training.tscn")
			await scene_changed
	var preview := InputEventKey.new()
	preview.pressed = true
	preview.keycode = KEY_V
	for index in [0,2]:
		current_scene._unhandled_input(preview)
		assert(paused)
		var picker = current_scene.get_child(-1)
		picker.choose(index)
		await picker.closed
		await ticks(2)
		assert(not paused and run.prestige==run.PrestigeDB.PATHS.highscore[index])
		assert(current_scene.get_node("Player").motion.costume.form==run.prestige)
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.pressed = true
	root.push_input(back)
	await process_frame
	assert(paused and current_scene.has_node("PauseMenu"))
	current_scene.get_node("PauseMenu").buttons[3].pressed.emit()
	await scene_changed
	assert(current_scene.get("roster")!=null and not run.loadout_done and run.prestige=="")
	# The dummy audio driver mixes in wall time even at fixed FPS.
	OS.delay_msec(100)
	current_scene.music.stop()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("Training entry, all six kits, sorted damage, reset and exit passed")
	quit()
