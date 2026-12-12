extends SceneTree
## Godot --headless --path . --script res://tests/test_green_chips.gd

var run
var world: Node2D
var p
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _setup(chips: Array) -> void:
	if world:
		world.free()
	run.new_run()
	run.augments = ["mirror_field", "life_drain", "neural_echo", "reboot_aug"]
	run.equipment = "life_support"
	for id in chips:
		run.add_chip(id)
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	p.get_node("Camera2D").enabled = false
	world.add_child(p)
	p.set_physics_process(false)
	p.abilities.set_physics_process(false)
	p.health = 50.0


func _symbiosis() -> void:
	_setup(["symbiosis"])
	p.restore_shield(25.0)
	p.add_overshield(20.0, 4.0)
	_check(p.health == 50.0, "Full shield or temporary shield gave healing")
	p.shield -= 4.0
	p.restore_shield(100.0)
	_check(p.health == 50.0, "Refill counted excess beyond the cap")
	p.shield -= 30.0
	p.restore_shield(5.9)
	_check(p.health == 50.0, "Partial shield progress healed too early")
	p.restore_shield(0.1)
	_check(p.health == 52.0, "Lost fractional progress across refills")
	p.restore_shield(24.0)
	_check(p.health == 56.0, "Large refill missed a batch")
	p.shield = 0.0
	p.restore_shield(6.0)
	_check(p.health == 58.0, "Large refill lost the remainder")
	p.restore_shield(9.0)
	run.exchange_chips(["symbiosis"])
	p.restore_shield(10.0)
	run.add_chip("symbiosis")
	p.restore_shield(1.0)
	_check(p.health == 58.0, "Selling the chip kept its effect or progress")
	_setup(["symbiosis"])
	p.shield = 0.0
	for i in 30:
		p._update_run(1.0 / 60.0, false)
	_check(p.health == 52.0, "Normal regeneration at 60 Hz")
	var generator = load("res://scripts/effects/zone_device.gd").new()
	generator.kind = "shield_gen"
	world.add_child(generator)
	generator._process(0.4)
	_check(p.health == 54.0, "Generator refill did not count")


func _stem_cells() -> void:
	_setup(["stem_cells", "vitality"])
	var ab = p.abilities
	var amount: float = p.max_health * 0.03
	ab.use(1) # No enemy for Life Drain.
	ab.use(2) # No prior cast to echo.
	ab.use_equipment()
	_check(p.health == 50.0 and ab.charges[1] == 1 and ab.charges[2] == 1, "Invalid cast or equipment healed")
	ab.use(0)
	_check(is_equal_approx(p.health, 50.0 + amount), "First cast failed to heal from current max HP")
	for i in 299:
		ab._physics_process(1.0 / 60.0)
	ab.use(2)
	_check(is_equal_approx(p.health, 50.0 + amount), "Cooldown was early or per slot")
	ab._physics_process(1.0 / 60.0)
	ab.use(3)
	_check(is_equal_approx(p.health, 50.0 + 2 * amount), "Reboot did not heal at five seconds")
	ab._physics_process(5.0)
	ab._activate("mirror_field", 0.6, null) # Automatic repeats only apply the effect.
	_check(is_equal_approx(p.health, 50.0 + 2 * amount), "Automatic repeat healed")
	ab.use(2)
	_check(is_equal_approx(p.health, 50.0 + 3 * amount), "Neural Echo should heal once")
	run.exchange_chips(["stem_cells"])
	ab._physics_process(5.0)
	ab.use(0)
	_check(is_equal_approx(p.health, 50.0 + 3 * amount), "Sold Stem Cells still healed")


func _both() -> void:
	_setup(["symbiosis", "stem_cells"])
	p.shield = 0.0
	p.abilities.slots[0] = "shield_surge"
	p.abilities.use(0)
	_check(is_equal_approx(p.health, 50.0 + 4.0 + p.max_health * 0.03), "Shield Surge should trigger both chips")
	for id in ["vitality", "regenerator", "vampire", "metabolism", "transfusion", "harvest", "parasite"]:
		run.add_chip(id)
	_check(run.count("green") == 9 and run.tier("green") == 3, "Biological Overflow is unreachable")
	p.health = p.max_health
	p.restore_shield(5.0)
	_check(is_equal_approx(p.overheal, 2.0 * 1.15), "Symbiosis skipped green healing bonuses")
	p.abilities._physics_process(5.0)
	p.abilities.use(3)
	_check(is_equal_approx(p.overheal, 1.15 * (2.0 + p.max_health * 0.03)), "Stem Cells skipped green healing bonuses")
	run.add_chip("pacemaker")
	_check(run.count("green") == 10 and run.tier("green") == 3, "Unexpected green tier")


func _run() -> void:
	run = root.get_node("Run")
	_symbiosis()
	_stem_cells()
	_both()
	world.free()
	print("Green chips: %d checks, %d failures" % [checks, failures])
	quit(1 if failures or checks < 21 else 0)
