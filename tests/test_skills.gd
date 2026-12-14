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
		root.get_texture().get_image().save_png("res://tests/results/skills_"+id+".png")


func _run():
	var run = root.get_node("Run")
	var profile = run.skills
	assert(profile.path == "")
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.menu_volume = 0
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 55:
		await process_frame
	_key(KEY_1)
	assert(menu.roster.chosen == "swarm")
	profile.award("swarm")
	profile.award("swarm")
	menu.roster.focus_seat("swarm",true)
	await _snap("train")
	_click(menu.roster.skill_button,menu.roster.skill_button.size*.5)
	await process_frame
	assert(menu.busy)
	var tree = menu.get_child(-1)
	_click(tree.board,tree._rect(1).get_center())
	assert(tree.selected == 1)
	_click(tree.board,tree.BUY.get_center())
	assert(profile.available("swarm") == 2)
	_click(tree.board,tree._rect(0).get_center())
	_click(tree.board,tree.BUY.get_center())
	assert(profile.available("swarm") == 1)
	_key(KEY_2)
	await _snap("board")
	_click(tree.board,tree.RESET.get_center())
	assert(tree.confirming)
	await _snap("refund")
	_key(KEY_ESCAPE)
	assert(not tree.confirming and profile.available("swarm") == 1)
	_key(KEY_R)
	_click(tree.board,tree.CONFIRM.get_center())
	assert(profile.available("swarm") == 2 and not profile.owns("swarm","hive_mind"))
	_key(KEY_R)
	assert(not tree.confirming)
	_key(KEY_1)
	_key(KEY_ENTER)
	assert(profile.available("swarm") == 1)
	_key(KEY_E)
	assert(tree.page == 1)
	_click(tree.board,tree._tab(2).get_center())
	assert(tree.page == 2)
	_key(KEY_E)
	assert(tree.page == 0)
	_key(KEY_ESCAPE)
	await process_frame
	assert(not menu.busy)
	menu.queue_free()
	await process_frame
	run.new_run("swarm")
	run.loadout_done = true
	assert(run.passive_value("hive_mind") == 4)
	run.add_chip("passive_1")
	assert(run.passive_value("hive_mind") == 5)
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	var inv = player.get_node("RunInventory")
	_key(KEY_P)
	await process_frame
	assert(paused and inv.skills_open)
	_key(KEY_2)
	_key(KEY_ENTER)
	assert(is_equal_approx(run.mult("reload"),1.12))
	_key(KEY_R)
	_key(KEY_ENTER)
	assert(paused and profile.available("swarm") == 2)
	assert(run.passive_value("hive_mind") == 4 and run.copies("passive_1") == 1)
	assert(is_equal_approx(run.mult("reload"),1.))
	_key(KEY_1)
	_key(KEY_ENTER)
	_key(KEY_2)
	_key(KEY_ENTER)
	_key(KEY_P)
	await process_frame
	assert(not paused and not inv.skills_open)
	_key(KEY_TAB)
	await process_frame
	await _snap("tab")
	_key(KEY_P)
	await process_frame
	assert(inv.skills_open)
	_key(KEY_ESCAPE)
	await process_frame
	assert(paused and not inv.skills_open)
	_key(KEY_TAB)
	assert(not paused)
	player.queue_free()
	await process_frame
	run.new_run("protagonist")
	assert(is_equal_approx(run.mult("reload"),1.))
	assert(not run.learn("protagonist","encore",0))
	assert(not run.learn("protagonist","hive_mind",0))
	for hero in run.CHARACTERS:
		run.new_run(hero)
		for branch in run.CHARACTERS[hero].passives:
			for i in profile.SIZE:
				if profile.owns(hero,branch,i):
					continue
				profile.award(hero)
				if i == 3:
					assert(not run.learn(hero,branch,7))
				if i == 5:
					assert(not run.learn(hero,branch,8))
				assert(run.learn(hero,branch,i),branch)
				assert(not run.learn(hero,branch,i))
				if i == 0:
					if branch == "freeze_frame":
						assert(run.flash_cooldown(0) == 7.)
					else:
						assert(run.passive_value(branch) != run.PASSIVE_UPGRADES[branch][0],branch)
				elif i >= 3:
					assert(run.skill(profile.PATHS[branch][i-3][1]))
				else:
					var leaf = profile.BRANCHES[branch][i+1]
					assert(is_equal_approx(run.add(leaf[1]),leaf[2]),leaf[0])
		assert(profile.available(hero) == 0 and profile.learned[hero].size() == 27)
	profile.path = ProjectSettings.globalize_path("res://tests/results/skill_test.cfg")
	profile.award("volt")
	profile.award("volt")
	assert(not profile.save_error)
	var restored = load("res://scripts/run/skill_profile.gd").new()
	restored.restore(profile.path,run.CHARACTERS)
	assert(restored.available("volt") == 2)
	assert(restored.learned == profile.learned)
	assert(run.reset_skills("volt") == 27)
	assert(run.reset_skills("volt") == 0 and profile.available("volt") == 29)
	assert(run.skill("free_play") and profile.available("highscore") == 0)
	var saved = load("res://scripts/run/skill_profile.gd").new()
	saved.restore(profile.path,run.CHARACTERS)
	assert(saved.available("volt") == 29 and saved.learned.volt.is_empty())
	assert(saved.learned.highscore.size() == 27)
	run.new_run("highscore")
	var arcade = load("res://scenes/player.tscn").instantiate()
	root.add_child(arcade)
	arcade.health = arcade.max_health*.5
	var before: float = arcade.health
	run.extra_life_used = true
	assert(run.reset_skills("highscore") == 27)
	assert(not run.skill("free_play") and run.extra_life_used)
	assert(arcade.trio.energy <= arcade.trio.capacity())
	assert(run.learn("highscore","extra_life",0))
	assert(run.learn("highscore","extra_life",1))
	assert(is_equal_approx(before,arcade.health))
	arcade.queue_free()
	await process_frame
	print("Refunds OK - cancel, pause, chips, health, save, rider isolation and repurchase")
	print("Skills OK - 162 upgrades, prerequisites, train, inventory, stacking and saves")
	quit()
