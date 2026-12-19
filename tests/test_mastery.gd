extends SceneTree

func _initialize():
	call_deferred("_run")


func _key(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


func _click(control: Control, at: Vector2):
	var event := InputEventMouseButton.new()
	event.position = control.get_global_transform_with_canvas()*at
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


func _snap(id: String):
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/mastery_"+id+".png")


func _run():
	var run = root.get_node("Run")
	var profile = run.mastery
	assert(profile.path=="")
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.menu_volume = 0
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 55: await process_frame
	_key(KEY_1)
	assert(menu.roster.chosen=="swarm")
	await _snap("train")
	_click(menu.roster.locker_button,menu.roster.locker_button.size*.5)
	await process_frame
	var locker = menu.get_child(-1)
	assert(menu.busy and locker.hero=="swarm")
	_click(locker.board,locker._row(1).get_center())
	_key(KEY_ENTER)
	assert(locker.selected==2 and profile.worn("swarm",0)==0)
	await _snap("locked")
	assert(not profile.earn("swarm",59))
	assert(profile.earn("swarm",1) and profile.rank("swarm")==1)
	assert(profile.earn("swarm",570))
	_key(KEY_ENTER)
	assert(profile.worn("swarm",0)==2 and profile.rank("swarm")==4)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	for i in 43: await process_frame
	await _snap("trail")
	assert(profile.worn("swarm",1)==4)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	assert(profile.worn("swarm",2)==3)
	_key(KEY_ESCAPE)
	await process_frame
	assert(not menu.busy)
	menu.queue_free()
	await process_frame
	run.new_run("swarm")
	run.loadout_done = true
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	assert(player.hit_material.get_shader_parameter("outfit")==2 and player.mastery_aura.style==3)
	_key(KEY_TAB)
	await process_frame
	await _snap("tab")
	var inv = player.get_node("RunInventory")
	_key(KEY_L)
	await process_frame
	assert(paused and inv.skills_open)
	locker = inv.backdrop.get_child(-1)
	_key(KEY_DOWN)
	assert(locker.selected==5)
	_key(KEY_ENTER)
	assert(player.hit_material.get_shader_parameter("outfit")==2)
	profile.earn("swarm",4000)
	_click(locker.board,locker._row(4).get_center())
	_click(locker.board,locker.APPLY.get_center())
	assert(player.hit_material.get_shader_parameter("outfit")==10)
	_click(locker.board,locker._tab_rect(2).get_center())
	_click(locker.board,locker._row(3).get_center())
	_key(KEY_ENTER)
	assert(player.mastery_aura.style==9)
	_click(locker.board,locker._tab_rect(0).get_center())
	await _snap("max")
	_key(KEY_ESCAPE)
	await process_frame
	assert(paused and not inv.skills_open)
	_key(KEY_TAB)
	assert(not paused)
	assert(profile.rank("volt")==0 and not profile.equip("volt",0,10))
	profile.path = "res://tests/results/mastery_test.cfg"
	for hero in run.CHARACTERS:
		run.character = hero
		profile.earn(hero,5000)
		for slot in 3:
			for id in profile.TRACKS[slot]:
				if id>10: continue
				assert(profile.equip(hero,slot,id))
				await process_frame
		assert(player.hit_material.get_shader_parameter("outfit")==10)
		assert(player.mastery_aura.style==9)
		assert(not profile.equip(hero,0,9))
	var restored = load("res://scripts/run/mastery_profile.gd").new()
	restored.restore(profile.path)
	assert(restored.points==profile.points and restored.equipped==profile.equipped)
	player.queue_free()
	await process_frame
	await process_frame
	print("Mastery rank boundaries, locks, menu, Tab, all looks, rider isolation and save round trip OK")
	profile.path = ""
	profile.points.clear()
	profile.equipped.clear()
	run.new_run("hotwire")
	run.loadout_done = true
	run.round_num = 8
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var director = level.get_node("CellDirector")
	director.map_seed = 4545
	director.rival_chance = 100
	director.event_chance = 0
	if "--preview" in OS.get_cmdline_user_args():
		for kind in director.ENEMY_SCENES: director._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	while director.phase!=director.Phase.FIGHT: await process_frame
	var rider = director._player()
	rider.invulnerable = 999.
	var rival = director.rivals.active
	assert(is_instance_valid(rival))
	var expected = 25+50+(director.alive.size()-1)*5
	rival._go_down()
	if not rival.dead: rival._go_down()
	assert(profile.points.hotwire==50)
	director.on_enemy_down(rival)
	assert(profile.points.hotwire==50)
	for foe in director.alive.duplicate(): foe._go_down()
	assert(director.phase==director.Phase.CHEST)
	assert(profile.points.hotwire==expected and profile.rank("hotwire")==1)
	assert(profile.rank("swarm")==0 and profile.equip("hotwire",1,1))
	run.reset_skills("hotwire")
	assert(profile.points.hotwire==expected)
	print("Wave, rival, duplicate kill protection and mastery persistence OK")
	for n in 100: await physics_frame
	level.queue_free()
	await process_frame
	await process_frame
	quit()
