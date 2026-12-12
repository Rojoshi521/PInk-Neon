extends SceneTree
## Godot --headless --path . --script res://tests/test_blue_chips.gd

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
	for id in chips:
		run.add_chip(id)
		_check(run.has(id), "Missing chip " + id)
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	p.get_node("Camera2D").enabled = false
	world.add_child(p)
	p.set_physics_process(false)


func _tick(seconds: float) -> void:
	p._update_run(seconds, false)


func _hit(damage: float) -> void:
	p.hit(damage, p.position, Vector2.RIGHT, {"kind": "melee"})


func _reserves() -> void:
	_setup(["cold_storage", "afterglow"])
	_tick(4.9)
	_check(p.overshield == 0, "Storage activated early")
	_hit(5)
	p.restore_shield(5)
	_tick(0.2)
	_check(p.overshield == 0, "Storage kept progress across a hit")
	_tick(4.8)
	_tick(5)
	_check(p.overshield == 15, "Storage missing or stacked")
	var light = load("res://scripts/effects/portable_light.gd").new()
	world.add_child(light)
	_tick(0.1)
	_check(p.overshield == 15, "Entering light triggered Afterglow")
	light.position.x = 500
	_tick(0.1)
	_check(p.overshield == 30, "Leaving light should grant 15 more shield")
	p.add_overshield(10, 1)
	_hit(5)
	_check(p.overshield == 35, "Damage bypassed layered reserves")
	_tick(1)
	_check(p.overshield == 30, "Timed shield did not expire independently")
	_tick(4)
	_check(p.overshield == 15, "Afterglow expired incorrectly")
	light.position.x = 0
	_tick(0.5)
	light.position.x = 500
	_tick(0.5)
	_check(p.overshield == 15, "Afterglow ignored cooldown")
	light.position.x = 0
	_tick(1.5)
	light.position.x = 500
	_tick(0.5)
	_check(p.overshield == 30, "Afterglow did not recover")
	run.exchange_chips(["cold_storage"])
	_check(p.overshield == 15, "Selling Cold Storage removed the wrong layer")
	run.exchange_chips(["afterglow"])
	_check(p.overshield == 0, "Sold chip left shield behind")

	_setup(["cold_storage", "afterglow"])
	for i in 300:
		_tick(1.0 / 60.0)
	_check(p.overshield == 15, "Storage did not activate after 5s at 60 fps")
	p.in_light = true
	_tick(0.1)
	p.add_overshield(10, 7)
	_hit(12)
	_tick(5)
	_check(p.overshield == 25, "Damage did not spend the shorter Afterglow layer first")
	_tick(2)
	_hit(5)
	_check(p.overshield == 10 and p.shield == p.max_shield(), "Stored shield did not absorb damage")
	_tick(5)
	_check(p.overshield == 15, "Partially spent storage did not refill to the cap")


func _breaks() -> void:
	_setup(["exit_plan", "circuit_breaker"])
	p.dash_charges = 0
	p.dash_charge_timer = 1.0
	p.add_overshield(5, 4)
	_hit(5)
	_check(p.dash_charges == 0, "Overshield loss triggered Exit Plan")
	_hit(p.shield + 100)
	_check(p.health == p.max_health and p.shield == 0, "Breaker leaked damage")
	_check(p.dash_charges == 1 and p.dash_charge_timer == 0, "No dash refund")
	_hit(5)
	_check(p.health == p.max_health - 5, "Breaker protected a later hit")
	p.dash_charges = 0
	p.restore_shield(5)
	_hit(10)
	_check(p.health == p.max_health - 10 and p.dash_charges == 0, "Partial refill bypassed limits")
	p.restore_shield(p.max_shield())
	_hit(p.shield + 50)
	_check(p.health == p.max_health - 10 and p.dash_charges == 0, "Breaker and Exit Plan did not recharge independently")
	_tick(8)
	p.dash_charges = 0
	_hit(p.shield)
	_check(p.dash_charges == 1, "Exact break did not refund dash after cooldown")


func _shot(at: Vector2, friendly := false) -> Node2D:
	var b = load("res://scripts/effects/bullet.gd").new()
	b.info = {"player": friendly}
	b.height = 100.0
	b.position = at - Vector2(0, b.height)
	world.add_child(b)
	return b


func _refills() -> void:
	_setup(["jumpstart", "full_circuit"])
	var near := _shot(Vector2(100, 0))
	var far := _shot(Vector2(600, 0))
	var friendly := _shot(Vector2(80, 0), true)
	var lob = load("res://scripts/effects/grenade.gd").new()
	lob.from = Vector2(60, 0)
	lob.to = Vector2(800, 0)
	world.add_child(lob)
	_tick(1)
	_check(not near.is_queued_for_deletion(), "Spawn triggered a pulse")
	_hit(5)
	_tick(2.49)
	_check(p.shield == p.max_shield() - 5, "Jumpstart triggered early")
	_tick(0.02)
	_check(p.shield > p.max_shield() - 5 and not near.is_queued_for_deletion(), "Jumpstart or partial refill failed")
	_tick(0.25)
	_check(near.is_queued_for_deletion() and lob.is_queued_for_deletion(), "Pulse missed nearby projectiles")
	_check(not far.is_queued_for_deletion() and not friendly.is_queued_for_deletion(), "Pulse hit distant or friendly projectile")
	var next := _shot(Vector2(20, 0))
	_hit(5)
	p.restore_shield(10)
	_tick(8)
	_check(not next.is_queued_for_deletion(), "Pulse retriggered without a new refill")
	var generator = load("res://scripts/effects/zone_device.gd").new()
	generator.kind = "shield_gen"
	world.add_child(generator)
	_hit(5)
	generator._process(0.25)
	_check(next.is_queued_for_deletion(), "Generator refill did not pulse")
	_setup([])
	_hit(5)
	_tick(3.49)
	_check(p.shield == p.max_shield() - 5, "Recharge started early without Jumpstart")
	_tick(0.02)
	_check(p.shield > p.max_shield() - 5, "Normal recharge delay changed")


func _run() -> void:
	run = root.get_node("Run")
	_reserves()
	_breaks()
	_refills()
	_setup(["barrier", "recharge", "second_skin", "static_shield", "jumpstart", "cold_storage",
			"exit_plan", "full_circuit", "afterglow", "circuit_breaker"])
	_check(run.count("blue") == 10 and run.tier("blue") == 3, "Ten blue chips should reach Major")
	_check(checks == 51, "A scenario ended early")
	world.free()
	print("Blue chips: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
