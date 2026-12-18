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
	run.new_run("swarm","orange")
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
	assert(inv.panel.get_children().any(func(c): return c is Label and c.text=="FOCUS  /  ORANGE"))
	assert(player.abilities.damage_for("sentry_turret") == 13.5)
	for b in inv.cards:
		b.mouse_entered.emit()
		assert(inv.current == b)
	inv.cards[1].mouse_entered.emit()
	if DisplayServer.get_name() != "headless":
		for k in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://tests/results/loadout.jpg",.96)
	for button in inv.panel.get_children():
		if button is Button and button.text.contains("SETS"):
			button.pressed.emit()
			break
	assert(inv.synergies and inv.synergies.category==inv.synergies.Data.SET_TAB)
	assert(inv.synergies.entries.size()==36 and inv.synergies.entries[0].number==20)
	_key(KEY_ESCAPE)
	assert(not inv.synergies and paused)
	_key(KEY_ESCAPE)
	assert(not paused)
	_key(KEY_TAB)
	_key(KEY_TAB)
	assert(not paused)
	run.add_chips(["gunsmith","gunsmith","gunsmith","glass_cannon"])
	run.install_gold("overkill")
	_key(KEY_TAB)
	_key(KEY_K)
	await process_frame
	var book = inv.synergies
	assert(paused and not inv.panel.visible and book.tabs.size()==book.Data.Categories.size())
	assert(book.entries[book.index].id==run.character)
	assert(book.detail.get_child(-1).text.contains("homing stingers"))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/run_mechanics.png")
	_key(KEY_RIGHT)
	assert(book.category==1)
	_key(KEY_LEFT)
	book._filter("Perfect Step")
	assert(book.entries.size()==1 and book.entries[0].id=="volt")
	_key(KEY_ESCAPE)
	assert(paused and inv.panel.visible)
	for button in inv.panel.get_children():
		if button is Button and button.text.contains("MECHANICS"):
			button.pressed.emit()
	assert(inv.synergies and inv.synergies.category==0)
	_key(KEY_H)
	await process_frame
	assert(paused and inv.synergies and not inv.panel.visible)
	var guide = inv.synergies
	assert(guide.entries[guide.index].id=="red" and run.count("red")==5)
	assert(guide.detail.find_children("*","Label",true,false).any(func(l): return l.text=="2 more for Major"))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/live_synergies.png")
	_key(KEY_ESCAPE)
	assert(paused and not inv.synergies and inv.panel.visible)
	for button in inv.panel.get_children():
		if button is Button and button.text.contains("SYNERGIES"):
			button.pressed.emit()
	assert(paused and inv.synergies)
	_key(KEY_TAB)
	assert(not paused and not inv.backdrop)
	paused = true
	_key(KEY_TAB)
	assert(paused and not inv.backdrop)
	paused = false
	print("Inventory checks passed")
	quit()
