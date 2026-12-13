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
	run.loadout_done = true
	run.augments = ["spectral_pulse","blink","hardlight_dome","rupture"]
	run.equipment = "sentry_turret"
	run.equipment_level = 3
	run.add_chips(["gunsmith","gunsmith","technician","capacitor"])
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	var inv = player.get_node("RunInventory")
	_key(KEY_TAB)
	await process_frame
	assert(paused and inv.cards.size() == 8)
	assert(player.abilities.damage_for("sentry_turret") == 13.5)
	for b in inv.cards:
		b.mouse_entered.emit()
		assert(inv.current == b)
	inv.cards[1].mouse_entered.emit()
	if DisplayServer.get_name() != "headless":
		for k in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://tests/results/loadout.jpg",.96)
	_key(KEY_ESCAPE)
	assert(not paused)
	_key(KEY_TAB)
	_key(KEY_TAB)
	assert(not paused)
	paused = true
	_key(KEY_TAB)
	assert(paused and not inv.backdrop)
	paused = false
	print("Inventory checks passed")
	quit()
