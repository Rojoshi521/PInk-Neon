extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/test_weapon_balance.gd

var world: Node2D
var p
var run
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _check_shot(label: String, damage: float, reach: float) -> void:
	var shot = world.get_child(-1)
	_check(shot.color == p.aim_cone_color, label + " projectile should match the character's cone")
	_check(is_equal_approx(shot.damage, damage), label + " damage")
	_check(is_equal_approx(shot.max_distance, reach), label + " range")
	var sector: Dictionary = p.AimCone.sector(p)
	_check(is_equal_approx(sector.tail, reach) and sector.reach < sector.tail, label + " cone")
	# One deliberately long physics step must still end exactly at the range limit.
	var start: Vector2 = shot.global_position
	shot._physics_process(1.0)
	_check(shot.is_queued_for_deletion() and is_equal_approx(start.distance_to(shot.global_position), reach),
			label + " went past its range")


func _profile(hero: String, slot: String, label: String, damage: float, ticks: int, reach: float) -> void:
	run.character = hero
	p.weapon_index = p.weapon_slots.find(slot)
	p.aim_override = p.global_position + p.muzzle_position() + Vector2.RIGHT * 4000.0
	_check(p.weapon_stats[slot].label == label, hero + " weapon label")
	_check(p.weapon_stats[slot].automatic == (slot != "pistol"), label + " trigger mode")
	var fired := []
	for tick in range(3 * ticks + 1):
		if tick == 0 or (slot == "pistol" and tick % 2 == 0):
			Input.action_press("fire")
		await physics_frame
		var before: int = p.ammo[slot]
		p.update_shooting(1.0 / 60.0)
		if p.ammo[slot] < before:
			fired.append(tick)
			if tick == 0:
				_check_shot(label, damage, reach)
		if slot == "pistol":
			Input.action_release("fire")
	Input.action_release("fire")
	_check(fired == [0, ticks, 2 * ticks, 3 * ticks], label + " fired on ticks " + str(fired))


func _run() -> void:
	run = root.get_node("Run")
	run.new_run()
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	p.get_node("Camera2D").enabled = false
	world.add_child(p)
	p.set_physics_process(false)
	p.abilities.set_physics_process(false)
	p.shell_casings = false
	p.screen_shake = false
	p.crit_chance = 0.0
	p.facing = "e"
	await _profile("protagonist", "pistol", "PISTOL", 30, 12, 1080)
	await _profile("photographer", "rifle", "MARKSMAN RIFLE", 50, 24, 2400)
	await _profile("protagonist", "rifle", "RIFLE", 15, 6, 1800)
	await _profile("volt", "rifle", "SMG", 11, 4, 900)

	# A non-integer interval should retain its fractional ticks during a burst.
	run.add_chips(["gunsmith", "trigger_finger"])
	p.debuffs.short_range = 5.0
	p.debuff_strength.short_range = 0.85
	p.fire_timer = 0.0
	var before: int = p.ammo.rifle
	Input.action_press("fire")
	for tick in 60:
		await physics_frame
		p.update_shooting(1.0 / 60.0)
		if tick == 0:
			_check_shot("Modified SMG", 12.1, 135)
	Input.action_release("fire")
	_check(before - p.ammo.rifle == 17, "Trigger Finger should grant 16.5 shots/s starting at tick zero")
	_check(checks == 38, "Missing weapon scenario")
	print("Weapon balance: %d checks, %d failures" % [checks, failures])
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
