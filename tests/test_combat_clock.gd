extends SceneTree

var run
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func check_clock(stopped: bool, label: String) -> void:
	var before: float = run.combat_seconds
	for i in 5:
		await physics_frame
	var elapsed: float = run.combat_seconds - before
	check(elapsed == 0 if stopped else elapsed > 0 and elapsed < .15, label)


func _run() -> void:
	run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	run.augments = ["blink"]
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var director = level.get_node("CellDirector")
	director.map_seed = 4545
	root.add_child(level)
	current_scene = level
	while director.phase != director.Phase.FIGHT:
		await physics_frame
	var player = director._player()
	player.invulnerable = 9999
	await check_clock(false, "Active combat")
	# Keep FIGHT active so the reward phase cannot mask a menu pause failure.
	for kind in ["chip", "augment", "equipment"]:
		var menu
		if kind == "chip":
			menu = director.ChipPicker.new()
			menu.prepare_chest()
		else:
			menu = director.OfferPicker.new()
			menu.kind = kind
			menu.choices = director.OfferPicker.roll(kind, 3)
		director.add_child(menu)
		await check_clock(true, kind)
		menu.choose(0)
		await check_clock(false, "Resume after " + kind)
	var hub = director.stations
	for kind in hub.DB.ITEMS:
		var body := Node2D.new()
		body.set_meta("station", kind)
		level.add_child(body)
		hub.open(body)
		check(hub.menu != null, "Open " + kind)
		await check_clock(true, kind)
		hub.close()
		await check_clock(false, "Resume after " + kind)
		body.queue_free()
	player.set_physics_process(false)
	await check_clock(true, "Player controls suspended")
	player.set_physics_process(true)
	await check_clock(false, "Controls restored")
	print("Combat clock failures ", failures)
	quit(1 if failures else 0)
