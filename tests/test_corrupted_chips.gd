extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/test_corrupted_chips.gd
var run
var player
var world: Node2D
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _black_heart() -> void:
	var base: float = player.max_health
	run.add_chip("black_heart")
	_check(is_equal_approx(player.max_health, base * 1.75), "Black Heart maximum health")
	player.health = 5
	player.heal(20)
	_check(player.health == 15, "Instant healing")
	run.add_chip("regenerator")
	player._update_run(1, false)
	_check(is_equal_approx(player.health, 15.75), "Passive regeneration")
	run.add_chips(["vampire", "symbiosis"])
	player.health = 5
	player.heal(20)
	_check(is_equal_approx(player.health, 16.5), "Halve healing after green bonuses")
	player.add_hot(20, 2)
	player._update_augment_effects(1)
	_check(is_equal_approx(player.health, 22.25), "Cellular Repair")
	run.exchange_chips(["black_heart"])
	player._update_augment_effects(1)
	_check(is_equal_approx(player.health, 33.75), "Selling Black Heart should restore ongoing healing")
	_check(is_equal_approx(player.max_health, base * 1.15), "Selling Black Heart should keep green bonuses")
	run.new_run()


func _power_trip() -> void:
	var ab = player.abilities
	var old: float = ab.length(4)
	ab.charges[4] = 0
	ab.cd_left[4] = old / 2
	run.add_chip("power_trip")
	_check(is_equal_approx(ab.length(4), old / 1.75), "Power Trip should multiply recharge rate by 1.75")
	_check(is_equal_approx(ab.cd_left[4], ab.length(4) / 2), "Power Trip lost existing progress")
	_check(ab.filled() == [0, 1, 2] and run.active_augments().size() == 3, "Disabled slot counted for synergies")
	ab.use(3)
	_check(ab.charges[3] == 1 and ab.cd_left[3] == 0 and not player.mirror_time, "Locked V activated")
	ab._physics_process(ab.cd_left[4])
	_check(ab.charges[4] == 1, "Equipment did not recharge on time")
	ab.charges[3] = 0
	ab.cd_left[3] = 3.0
	ab.reduce_all(10)
	ab.reset_random()
	ab._physics_process(1)
	_check(ab.charges[3] == 0 and ab.cd_left[3] == 3, "Disabled slot spent a cooldown bonus")
	run.equipment_level = 2
	run.add_chip("technician")
	_check(is_equal_approx(ab.length(4), old * .8 * .85 / 1.75), "Equipment bonuses should stack")
	run.exchange_chips(["power_trip"])
	_check(ab.filled().size() == 4 and ab.slots[3] == "mirror_field", "Selling Power Trip lost the fourth augment")
	ab._physics_process(3)
	ab.use(3)
	_check(player.mirror_time > 0 and ab.charges[3] == 0, "Fourth augment did not unlock")
	run.new_run()


func _high_roller() -> void:
	run.add_chip("black_market")
	_check(run.chest_offers(1).size() == 5, "Black Market and Generator should stack")
	run.add_chip("high_roller")
	_check("High Roller" in run.chip_details("black_market").desc, "Black Market should explain the random draw")
	var draws := {}
	for i in 30:
		var pair: Array = run.chest_offers(1)
		_check(pair.size() == 2 and pair[0] != pair[1] and not run.has(pair[0]) and not run.has(pair[1]),
				"High Roller should draw two distinct unowned chips")
		draws[pair[0]] = true
	_check(draws.size() > 1 and run.roll_chips(3).size() == 3, "Random draw and regular shop")
	var picker = load("res://scripts/run/chip_picker.gd")
	var panel = picker.new()
	panel.prepare_chest()
	panel.choices = ["capacitor", "power_trip"]
	panel.picked.connect(run.add_chips)
	root.add_child(panel)
	await process_frame
	_check(paused and panel._reveal and panel._cards.size() == 2, "High Roller reveal")
	panel._continue.pressed.emit()
	_check(paused and panel._asking_ability and panel._cards.size() == 3, "Capacitor offered the locked slot")
	panel.choose(1)
	_check(not paused and run.has("capacitor") and run.has("power_trip") and run.capacitor_slots == [1],
			"Both chips should install with the selected extra charge")
	await process_frame
	panel = picker.new()
	panel.prepare_chest()
	panel.choices = ["barrier", "recharge"]
	panel.picked.connect(run.add_chips)
	root.add_child(panel)
	_check("2 / 3" in panel._cards[0]._synergy(), "Same-color draw should count both rewards")
	panel.choose(0)
	await process_frame
	for chip in run.ChipDB.CHIPS:
		if chip.id != "wanted":
			for i in run.STACK_LIMIT:
				run.add_chip(chip.id)
	_check(run.chest_offers() == ["wanted"], "One remaining reward")
	run.add_chip("wanted")
	_check(run.count("corrupted") == 10 and run.tier("corrupted") == 0, "Corrupted pool and synergies")
	panel = picker.new()
	panel.prepare_chest()
	panel.picked.connect(run.add_chips)
	root.add_child(panel)
	_check(panel.choices.is_empty() and panel._reveal, "Full collection should still allow continuing")
	panel.choose(0)
	await process_frame
	_check(not paused, "Full collection trapped the player")
	run.new_run()


func _wanted() -> void:
	for wave in [1, 4, 6, 10]:
		run.new_run()
		run.round_num = wave
		var normal: Array = run.wave_roster()
		run.add_chip("wanted")
		var extra: Array = run.wave_roster()
		_check(extra.size() == normal.size() + 1 and extra[0] in run.Difficulty.ENDLESS_ELITES, "Wanted wave %d" % wave)
		run.exchange_chips(["wanted"])
		_check(run.wave_roster().size() == normal.size(), "Wanted mutated the original roster")
	run.new_run()


func _live(path: String, director_name: String, pair_bonus := true) -> void:
	run.new_run()
	run.augments = ["spectral_pulse"]
	run.loadout_done = true
	run.add_chip("wanted")
	if pair_bonus: run.add_chip("high_roller")
	var level = load(path).instantiate()
	root.add_child(level)
	current_scene = level
	var director = level.get_node(director_name)
	for i in 600:
		await physics_frame
		if director.phase == director.Phase.FIGHT:
			break
	var elites: Array = director.alive.filter(func(n): return n.is_elite)
	_check(director.alive.size() == 4 and elites.size() == 1, director_name + " extra live elite")
	if elites.is_empty():
		level.free()
		return
	var cell := director_name == "CellDirector"
	if cell:
		director.stations.economy = true
	var actor = get_first_node_in_group("player")
	actor.set_physics_process(false)
	var before: int = run.scrap
	var elite = elites[0]
	elite.hit(100000, elite.global_position, Vector2.ZERO, {"player":true})
	var pickup = load("res://scripts/run/scrap_pickup.gd")
	var drops: Array = level.get_children().filter(func(n): return n.get_script() == pickup)
	var amount := 20 if cell else 15
	if pair_bonus: amount += 10 # Public Enemy, two different pieces.
	_check(drops.size() == 1 and drops[0].value == amount, "Wanted bonus drop in " + director_name)
	actor.global_position = elite.global_position
	await process_frame
	await process_frame
	_check(run.scrap == before + amount, "Collecting Wanted bonus in " + director_name)
	if not pair_bonus: run.add_chip("high_roller")
	if cell:
		run.round_num = 2 # First city chip chest.
	for n in director.alive.duplicate():
		n.hit(100000, n.global_position, Vector2.ZERO, {"player":true})
	_check(director.phase == director.Phase.CHEST, director_name + " wave should clear")
	director.chest_opened()
	var panel = director.get_child(-1)
	_check(panel._reveal and panel.choices.size() == 2, director_name + " reveal")
	var pair: Array = panel.choices
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event, true)
	_check(run.has(pair[0]) and run.has(pair[1]) and run.round_num == (3 if cell else 2) and run.chips.size() == 4,
			director_name + " should give both chips and advance once")
	for i in 5:
		await process_frame
	paused = false
	level.free()
	await process_frame


func _run() -> void:
	seed(708)
	run = root.get_node("Run")
	run.new_run()
	run.augments = ["spectral_pulse", "blink", "reboot_aug", "mirror_field"]
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	player = load("res://scenes/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.abilities.set_physics_process(false)
	_black_heart()
	_power_trip()
	await _high_roller()
	_wanted()
	world.free()
	await process_frame
	await _live("res://scenes/levels/cell_run.tscn", "CellDirector")
	await _live("res://scenes/levels/cell_run.tscn", "CellDirector", false)
	await _live("res://scenes/levels/alley.tscn", "RoundDirector")
	await _live("res://scenes/levels/alley.tscn", "RoundDirector", false)
	print("Corrupted chips: %d checks, %d failures" % [checks, failures])
	quit(1 if failures or checks < 70 else 0)
