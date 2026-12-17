extends SceneTree

func _initialize():
	call_deferred("_run")


func _key(code):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)
	e = e.duplicate()
	e.pressed = false
	root.push_input(e)


func _run():
	var run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	run.new_run("protagonist")
	run.equipment = "sentry_turret"
	run.augments = ["bullet_storm"]
	assert(run.synergy_points("red") == 0)
	run.loadout_done = true
	assert(run.synergy_points("red") == 2 and run.count("red") == 0)
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0
	root.add_child(level)
	current_scene = level
	d._player().invulnerable = 999
	for i in 160:
		await process_frame
		if run.combat_seconds > .25:
			break
	assert(run.combat_seconds > 0)
	var menu = d.unlocks
	paused = true
	run.add_chip("gunsmith")
	assert(run.tier("red") == 1 and run.count("red") == 1)
	assert(is_equal_approx(run.add("dmg") - run._skill_mods.get("dmg",0.), .2))
	await process_frame
	await process_frame
	assert(not menu.visible and paused)
	paused = false
	await process_frame
	await process_frame
	assert(menu.visible and menu.hue == "red" and menu.step == 0 and paused)
	assert(menu.card.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center()) < 2)
	var clock = run.combat_seconds
	for i in 15:
		await process_frame
	assert(run.combat_seconds == clock)
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/Synergy-Unlock.png")
	_key(KEY_ENTER)
	assert(not paused and not menu.visible)
	run.add_chip("gunsmith")
	await process_frame
	await process_frame
	assert(not paused and run.combat_seconds > clock)
	_key(KEY_H)
	assert(paused)
	_key(KEY_H)
	assert(not paused)
	run.add_chips(["lightborn","lightborn","lightborn","marksman","marksman","marksman","marksman","marksman"])
	await process_frame
	await process_frame
	assert(paused and menu.pending.size() == 2 and menu.hue == "pink")
	menu.action.pressed.emit()
	assert(paused and menu.step == 1 and menu.hue == "red")
	_key(KEY_SPACE)
	assert(paused and menu.step == 2)
	_key(KEY_ESCAPE)
	assert(not paused)
	run.equip_augment(0, "mirror_field")
	assert(run.tier("red") == 2)
	await process_frame
	await process_frame
	assert(not paused)
	run.augments = ["mirror_field","adrenal_surge","cellular_repair","bullet_storm"]
	await process_frame
	await process_frame
	assert(menu.visible and menu.step == 2)
	menu.action.pressed.emit()
	run.add_chip("power_trip")
	assert(run.tier("red") == 2 and run.augment_points("red") == 0)
	run.add_chips(["lightborn","lightborn","saturation_dampener","saturation_dampener","saturation_dampener","saturation_dampener","saturation_dampener","photonic_charge","photonic_charge"])
	await process_frame
	await process_frame
	assert(menu.visible and menu.hue == "pink" and menu.step == 1)
	menu.action.pressed.emit()
	menu.action.pressed.emit()
	assert(paused and menu.step == 3)
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/Synergy-Ascension.png")
	_key(KEY_ENTER)
	assert(not paused)
	run.round_num = 2
	for enemy in d.alive.duplicate():
		d.on_enemy_down(enemy)
		enemy.queue_free()
	assert(d.phase == d.Phase.CHEST)
	d.chest_opened()
	d.picker._chosen.append("trigger_finger")
	d.picker._finish()
	assert(paused and menu.visible and menu.hue == "red" and menu.step == 2)
	await process_frame
	await process_frame
	assert(run.round_num == 2 and not d.picker)
	_key(KEY_ENTER)
	await process_frame
	await process_frame
	assert(run.round_num == 3 and paused and d.picker and not menu.visible)
	paused = false
	level.queue_free()
	for i in 90:
		await process_frame
	run.new_run()
	assert(run.synergy_points("red") == 0 and not paused)
	print("Synergy source, queue, timer, H guide, swap and reset checks passed")
	quit()
