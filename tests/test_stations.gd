extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/test_stations.gd
## No project files are written. Inject the same design into the live DB in memory.
const DB = preload("res://scripts/map/cell_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const Stations = preload("res://scripts/run/station_db.gd")
var run
var hub
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _frames(n := 3) -> void:
	for i in n:
		await physics_frame


func _machine(kind: String) -> Node2D:
	for m in hub.machines:
		if m.get_meta("station") == kind:
			return m
	return null


func _interact() -> void:
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	root.push_input(press, true)


func _select(i: int) -> void:
	var button: Button = hub.menu.options.get_child(i)
	check(not button.disabled, "Unexpected disabled action " + button.name)
	button.pressed.emit()


func _defeat(list: Array) -> void:
	for enemy in list.duplicate():
		enemy.hit(100000,enemy.global_position,Vector2.ZERO,{"player":true})


func _run() -> void:
	run = root.get_node("Run")
	var workshop = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await _frames()
	var c = workshop.canvas
	var points := [Vector2(.5,2),Vector2(2,.25),Vector2(.5,4),Vector2(4,1),Vector2(2,4.75),
		Vector2(4.75,2),Vector2(3.5,4.75),Vector2(4.75,3.5),Vector2(.5,.25),Vector2(3,.25)]
	var k := 0
	for kind in Stations.ITEMS:
		c.choose(Stations.PREFIX + kind)
		c.click(points[k])
		k += 1
	c.choose("Streetlamp")
	c.click(Vector2(2.0,1.5))
	c.choose("start")
	c.click(Vector2(1.5,2))
	var layout: Dictionary = workshop._snapshot()
	check(layout.props.size() == 11, "Missing machine in layout")
	var survey = workshop.Survey.new()
	await survey.inspect(layout,c.built)
	survey.finish()
	layout.openings = survey.measured
	check(survey.fails.is_empty(), "Test layout invalid " + str(survey.fails))
	workshop._toggle_play()
	await _frames(12)
	hub = c.stations
	for id in hub.RARE:
		check(not run.ChipDB.get_chip(id).is_empty(), "Unknown rare chip reward " + id)
	check(hub.machines.size() == 10,"Workshop registration")
	check(hub.nearest() == _machine("microchips"),"Nearest machine")
	_interact()
	await process_frame
	check(paused and hub.menu and hub.menu.kind == "microchips","E opens vendor")
	_select(3)
	check(run.scrap == 97,"Reroll cost")
	_machine("microchips").set_meta("stock", run.PASSIVE_CHIPS.duplicate())
	hub.menu._stock()
	_select(2)
	check(not paused and run.has("passive_3") and run.scrap == 82, "Passive chip purchase")
	check(hub.message.contains("HOT SWAP+"), "Vendor did not identify the active character's upgrade")
	hub.open(_machine("fence"))
	hub.menu._fence("lightborn")
	_select(1)
	check(not run.has("darkwalker") and not run.has("lightborn"), "Chip fusion")
	hub.open(_machine("fence"))
	hub.menu._fence("barrier")
	_select(0)
	check(not run.has("barrier") and run.scrap == 90,"Sale")
	hub.open(_machine("workbench"))
	var cd: float = c.player.abilities.length(4)
	_select(0)
	_select(0)
	check(run.equipment_level == 3 and c.player.abilities.max_charges(4) == 2 and c.player.abilities.length(4) < cd,"Equipment levels")
	hub.close()
	hub.open(_machine("rehab"))
	_select(0)
	_select(1)
	check(c.player.abilities.slots[0] == run.augments[0] and run.augments[0] != "spectral_pulse","Swap")
	hub.open(_machine("slots"))
	_select(0)
	if paused and not hub.menu:
		hub.get_child(-1).choose(0)
	check(_machine("slots").get_meta("spent",false) and not paused, "Slots")
	hub.open(_machine("tuner"))
	_select(1)
	await _frames(4)
	var lamp = hub.affected[0]
	check(lamp.colour == "red","Tuner")
	hub.end_round()
	hub.open(_machine("generator"))
	_select(0)
	check(lamp.is_broken(),"Blackout")
	hub.end_round()
	check(not lamp.is_broken(),"Blackout expiry")
	for type in ["beacon","bounty","vault"]:
		var chips: int = run.chips.size()
		c.player.global_position = _machine(type).global_position + Vector2(0,100)
		hub.open(_machine(type))
		_select(0)
		check(not paused and hub.guards.size() > 0, type + " fight")
		if paused:
			hub.close()
			continue
		await _frames(3)
		_defeat(hub.guards)
		if type == "vault":
			check(hub.encounter == "vault", "Cannot skip the timer")
			c.player.global_position = hub.zone.global_position + Vector2(0,105)
			hub.held = 7.99
		await _frames(4)
		check(hub.encounter == "" and run.chips.size() == chips + 1,type + " payout")
		print(type, "  ", hub.message)
	workshop._toggle_play()
	check(run.chips.is_empty() and run.scrap == 20 and run.equipment_level == 1,"Playtest state leaked")
	workshop._toggle_play()
	await _frames(8)
	hub = c.stations
	hub.open(_machine("generator"))
	_select(1)
	check(hub.menu.options.get_child_count() == 4, "Playtest chest bonus")
	_select(0)
	check(not paused and run.chips.size() == 4 and run.scrap == 100, "Sample chest reward")
	hub.open(_machine("rehab"))
	_select(0)
	_select(0)
	check(run.upgraded_augments.has("spectral_pulse") and run.scrap == 85, "Augment upgrade")
	_stack_trades()
	await _corporate(c.player)
	workshop._toggle_play()
	workshop.free()
	await _frames()
	await _live(layout)
	print("Special terrain finished with %d failures" % failures)
	quit(0 if failures == 0 else 1)


func _corporate(actor):
	var vault := _machine("vault")
	actor.global_position = vault.global_position+Vector2(0,100)
	for win in [false,true]:
		vault.set_meta("spent",false)
		hub.open(vault)
		_select(1)
		check(paused and hub.menu.briefing.visible and hub.encounter=="","Corporate briefing")
		hub.menu.briefing.back.pressed.emit()
		check(hub.menu.panel.visible and not vault.get_meta("spent"),"Back preserves vault")
		_select(1)
		hub.menu.briefing.begin.pressed.emit()
		check(vault.get_node("Sprite").texture==hub.Menu.Corporate.ART,"Corporate vault sprite")
		check(hub.encounter=="corporate" and hub.guards.size()==3,"Corporate elites")
		if paused:
			hub.close()
			return
		check(actor._healing_rate()==0.,"Corporate healing disabled")
		if win:
			_defeat(hub.guards)
			check(hub.encounter=="corporate" and not paused,"Corporate timer required")
			hub.held = 59.99
		else:
			actor.global_position += Vector2(520,0)
		await _frames(4)
		check(paused==win and hub.encounter=="" and actor._healing_rate()>0.,"Corporate resolution")
		if paused:
			hub.get_child(-1).choose(0)
		actor.global_position = vault.global_position+Vector2(0,100)
	check(run.gold.size()==1,"One vault legendary")


func _stack_trades() -> void:
	run.new_run()
	run.scrap = 100
	run.add_chips(["wanted", "barrier", "barrier", "barrier", "barrier"])
	run.exchange_chips(["wanted"])
	var vendor := _machine("microchips")
	vendor.set_meta("stock", ["wanted", "barrier"])
	hub.open(vendor)
	check(vendor.get_meta("stock") == ["barrier"], "Stale corrupted stock or missing regular duplicate")
	hub.menu._buy("wanted")
	check(run.scrap == 100, "Rejected purchase charged Scrap")
	_select(0)
	check(run.scrap == 85 and run.copies("barrier") == 5, "Buying fifth copy")
	var fence := _machine("fence")
	hub.open(fence)
	check(hub.menu.options.get_child_count() == 2, "Legendary fusion plus one entry per stack")
	_select(1)
	_select(1)
	check(run.copies("barrier") == 3 and run.count("blue") == 4, "Fuse two copies into a different chip")
	hub.open(fence)
	hub.menu._fence("barrier")
	_select(0)
	check(run.scrap == 93 and run.copies("barrier") == 2, "One-copy sale")
	run.add_chips(["barrier", "barrier", "barrier"])
	vendor.set_meta("spent", false)
	vendor.set_meta("stock", ["barrier", "wanted", "gunsmith"])
	hub.open(vendor)
	check(vendor.get_meta("stock") == ["gunsmith"], "Stock included a sixth copy")
	hub.menu._buy("barrier")
	check(run.scrap == 93, "Maxed chip cost Scrap")
	hub.close()


func _live(layout: Dictionary) -> void:
	# One legal starting piece in every pool, so the actual director can
	# choose any theme while this test always starts next to the machines.
	# Keep the city's fixed expansion templates accessible by ID.
	DB.all_cells().clear()
	for key in DB.themes():
		var data := layout.duplicate(true)
		data.id = key + "/station_test"
		data.theme = key
		DB._cells.append(data)
		DB._by_id[data.id] = data
	run.augments = ["spectral_pulse"]
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	var director = level.get_node("CellDirector")
	hub = director.stations
	for i in 400:
		await physics_frame
		if director.phase == director.Phase.FIGHT:
			break
	check(director.alive.size() == 3 and hub.machines.size() == 10,"Run registration and wave")
	_defeat(director.alive)
	await _frames(4)
	check(director.phase == director.Phase.CHEST, "Normal chest missing")
	var chest = director.chest
	var before: int = run.scrap
	hub.player.global_position = level.get_node("World").get_child(0).position
	for child in level.get_children():
		if child.get_script() == hub.Pickup:
			hub.player.global_position = child.global_position
			break
	await _frames(3)
	check(run.scrap > before,"Scrap pickup")
	hub.open(_machine("beacon"))
	_select(0)
	check(not paused and hub.guards.size() == 1, "Optional elite")
	if paused:
		hub.close()
	await _frames(3)
	_defeat(hub.guards)
	check(director.chest == chest and director.alive.is_empty() and hub.encounter == "", "Optional fight changed normal chest")
	hub.open(_machine("generator"))
	_select(1)
	hub.open(_machine("tuner"))
	_select(0)
	hub.open(_machine("bounty"))
	_select(0)
	check(hub.next_bounty == "steady" and hub.next_color == "pink" and hub.next_power == "bonus", "Next round pending")
	director.chest_opened()
	check(director.picker.choices.size() == 3,"Early chest bonus")
	director.picker.choose(0)
	for i in 8:
		await process_frame
		while director.unlocks.visible:
			director.unlocks.action.pressed.emit()
		if director.picker:
			break
	if not director.picker:
		check(false,"No area picker after the first chest")
		level.free()
		return
	# Special offers can use a different layout. Take the injected station room.
	for site in director.picker.sites:
		if director.picker.sites[site][0].cells[0].id.ends_with("/station_test"):
			director.picker.select_site(site)
			break
	director.picker.choose(0)
	for i in 400:
		await physics_frame
		if director.phase == director.Phase.FIGHT:
			break
	check(hub.machines.size() == 20 and hub.bounty == "steady" and hub.affected.size() == 1,
		"Next piece setup %d machines, bounty %s, %d tuned lights" % [hub.machines.size(),hub.bounty,hub.affected.size()])
	if not hub.affected.is_empty():
		check(hub.affected[0].colour == "pink", "New lights did not change")
	var n: int = run.chips.size()
	run.dashes += 1
	_defeat(director.alive)
	check(run.chips.size() == n and hub.bounty == "", "Failed bounty was paid")
	director.chest_opened()
	# The first pick may change the offer. High Roller always deals two.
	var expected := 5 if run.has("black_market") else 4
	if run.has("high_roller"):
		expected = 2
	check(hub.chest_bonus == 1 and director.picker.choices.size() == expected, "Next chest bonus")
	paused = false
	level.free()
	await _frames()
