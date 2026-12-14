extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/test_passives.gd
var world: Node2D
var p
var traits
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


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _clear_effects() -> void:
	# Let the previous scene's floating numbers and flashes finish.
	await _frames(60)


func _foe(offset: Vector2):
	var n = load("res://scenes/characters/guard_h1.tscn").instantiate()
	n.position = p.position + offset
	n.max_health = 1000
	n.drop_chance = 0
	world.add_child(n)
	n.facing = "w"
	n._update_animation(0)
	n.set_physics_process(false)
	return n


func _wheel(forward := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if forward else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	p._unhandled_input(e)
	p.update_animation(0)


func _hit(foe: Node, w: String, amount := 10.0) -> void:
	foe.hit(amount, foe.position - Vector2(0,100), Vector2.RIGHT,
			{"kind": "bullet", "weapon": w, "player": true, "crit": false})


func _snapshot(name: String) -> void:
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/passive-" + name + ".png")


func _gunslinger() -> void:
	var a = _foe(Vector2(370, 0))
	var b = _foe(Vector2(500, 0))
	_wheel()
	_check(traits.quickdraw == 0, "First draw granted Quickdraw")
	_wheel(false)
	_wheel()
	_check(traits.quickdraw == 0, "Holstering granted Quickdraw")
	_hit(a, "pistol")
	_wheel()
	_check(traits.quickdraw == 2.0, "Switch did not activate Quickdraw")
	_hit(b, "rifle")
	_check(b.health == 988, "Quickdraw should grant +20% damage")
	await _frames(2)
	_check(a.health == 990, "Two different enemies triggered Hot Swap")
	_hit(a, "rifle")
	await _frames(3)
	_check(a.health == 936 and b.health == 946, "Hot Swap missed its target or neighbor")
	var sparks := 0
	for child in world.get_children():
		if child.get_script() == load("res://scripts/effects/sparks.gd"):
			sparks += 1
			_check(child.global_position.distance_to(a.position) < 30, "Hot Swap sparks at world origin")
	_check(sparks == 4, "Missing blast sparks")
	await _snapshot("hot-swap")
	_hit(a, "pistol")
	_hit(a, "rifle")
	await _frames(2)
	_check(a.health == 912 and b.health == 946, "Hot Swap retriggered during cooldown")
	traits.tick(5.1)
	_hit(a, "rifle")
	traits.tick(3.1)
	_hit(a, "pistol")
	await _frames(2)
	_check(a.health == 892 and b.health == 946, "Expired combo or damage boost persisted")
	p.ammo.pistol = 1
	p.ammo.rifle = 2
	_hit(a, "pistol", 9999)
	_check(p.ammo.pistol == 4 and p.ammo.rifle == 2, "Encore refilled the wrong slot")
	_wheel(false)
	p.ammo.rifle = p.mag_size("rifle") - 1
	_hit(b, "pistol", 9999)
	_check(p.ammo.rifle == p.mag_size("rifle"), "Encore exceeded capacity")
	a.free()
	b.free()
	await _clear_effects()
	var target = _foe(Vector2(460,0))
	p.crit_chance = 0.0
	p._spawn_bullet(Vector2.RIGHT, p.weapon_stats.pistol, 1, p.position - Vector2(0,100), 100, 0)
	_wheel()
	await _frames(18)
	_check(traits.marks[target.get_instance_id()].weapon == "pistol", "Switching changed a shot already in flight")
	p._spawn_bullet(Vector2.RIGHT, p.weapon_stats.rifle, 1, p.position - Vector2(0,100), 100, 0)
	await _frames(18)
	_check(target.health == 904, "Live weapon hits did not trigger Hot Swap")
	target.free()
	await _clear_effects()


func _snapshot_hero() -> void:
	run.character = "photographer"
	_check(traits.quickdraw == 0 and traits.marks.is_empty(), "Gunslinger state leaked into Snapshot")
	p.current_spread = 12
	p.update_animation(0)
	p.aim_override = p.position + p.muzzle_position() + Vector2(900, 0)
	var a = _foe(Vector2(340, 0))
	var b = _foe(Vector2(530, 58))
	var c = _foe(Vector2(730, -65))
	c.is_elite = true
	var outside = _foe(Vector2(-300,0))
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(24, 360)
	wall.add_child(shape)
	wall.position = p.position + Vector2(630, 0)
	world.add_child(wall)
	await _frames(2)
	traits.frame_targets(.25)
	_check(traits.focus.size() == 2 and not traits.focus.has(c), "Snapshot framed a target through cover")
	wall.free()
	traits.reset()
	await _frames(2)
	traits.frame_targets(.49)
	_check(traits.focus.size() == 3 and a.frozen_time == 0, "Framing used the wrong direction or time")
	c.position.y -= 400
	traits.frame_targets(.25)
	_check(traits.focus.size() == 2 and not traits.focus.has(c), "Looking away did not reset focus")
	c.position.y += 400
	traits.frame_targets(.26)
	_check(a.frozen_time == 0, "A replacement target skipped the 0.5s framing requirement")
	traits.frame_targets(.25)
	_check(a.frozen_time == 1.5 and b.frozen_time == 1.5 and c.frozen_time == .5 and outside.frozen_time == 0, "Freeze Frame duration or target filtering")
	a.deathmark_timer = 1.0
	a._physics_process(.2)
	_check(not a.sprite.is_playing() and a.state_timer == 0, "Frozen guard kept moving")
	_check(is_equal_approx(a.deathmark_timer, .8), "Freeze Frame paused other augment timers")
	a.deathmark_timer = 0.0
	await _snapshot("freeze")
	traits.frame_targets(6.0)
	_check(is_equal_approx(a.frozen_time, 1.3) and traits.flash_cd == 8.0, "Freeze Frame bypassed cooldown")
	_check(traits.focus[a] == 5, "Perfect Focus did not cap at 25%")
	var shot := {"kind":"bullet", "weapon":"rifle", "player":true, "crit":false, "crit_margin":.249}
	a.hit(10, a.position, Vector2.RIGHT, shot)
	outside.hit(10, outside.position, Vector2.RIGHT, shot)
	_check(a.health == 1000 - 10 * p.crit_multiplier and outside.health == 990 and not shot.crit,
			"Focus crit was missing or leaked along a piercing shot")
	shot.crit_margin = .251
	a.hit(10, a.position, Vector2.RIGHT, shot)
	_check(a.health == 990 - 10 * p.crit_multiplier, "Exceeded +25% focus")
	a.hit(10, a.position, Vector2.RIGHT, {"player": true, "kind": "ability"})
	_hit(b,"rifle")
	_check(traits.hits == 4, "Non-weapon damage counted toward Double Exposure")
	_hit(b,"rifle", 20)
	_check(traits.hits == 0 and b.health == 970, "Fifth hit did not queue the echo")
	await _frames(6)
	await _snapshot("echo")
	await _frames(10)
	_check(b.health == 960 and traits.hits == 0, "Echo damage incorrect or counted recursively")
	a._physics_process(1.4)
	_check(a.frozen_time == 0 and a.sprite.is_playing(), "Guard stayed frozen")
	traits.tick(8.1)
	traits.frame_targets(.1)
	_check(a.frozen_time == 1.5, "Freeze Frame did not recover")
	p.weapon_index = 0
	traits.frame_targets(.1)
	_check(traits.focus.is_empty(), "Unarmed Snapshot kept her focus")
	for n in [a,b,c,outside]:
		n.free()
	# A rig draws its own limbs and has no SpriteFrames resource.
	var brute = load("res://scenes/characters/brute.tscn").instantiate()
	brute.position = p.position + Vector2(290,0)
	world.add_child(brute)
	brute.set_physics_process(false)
	brute._update_animation(0.)
	var before: float = brute.health
	traits.hits = 4
	_hit(brute, "rifle", 20)
	_check(world.get_children().any(func(n): return n.get("kind") == "exposure"), "Missing rigged exposure effect")
	await _frames(6)
	await _snapshot("rigged-echo")
	await _frames(6)
	_check(is_equal_approx(brute.health, before-30), "Double Exposure on a rigged enemy")
	# A target may despawn before the delayed echo resolves.
	traits.hits = 4
	_hit(brute, "rifle", 20)
	brute.free()
	await _frames(12)
	await _clear_effects()


func _ronin() -> void:
	run.character = "volt"
	_check(p.shield == 75 and p.max_shield() == 75,"Ronin starts with 75 shield")
	run.character = "photographer"
	_check(p.shield == 50 and p.max_shield() == 50,"Snapshot keeps 50 shield")
	run.character = "volt"
	_check(p.shield == 75,"Repeated selection must not stack shield")
	_wheel()
	traits.tick(.01)
	_check(not traits.lone and traits.flash_cd == 0, "Ronin started with a buff or a stale cooldown")
	var a = _foe(Vector2(335,0))
	var b = _foe(Vector2(660,0))
	traits.tick(.01)
	_hit(a, "rifle", 20)
	_check(traits.lone and a.health == 975, "Lone Wolf missed a duel")
	b.position = p.position + Vector2(280, 180)
	traits.tick(.01)
	_hit(a, "rifle", 20)
	_check(not traits.lone and a.health == 955, "Crowd did not cancel Lone Wolf")
	p.start_dash(Vector2.RIGHT)
	p.state = "dash"
	p.update_animation(.04)
	p.hit(5, p.position, Vector2.LEFT, {"kind":"beam"})
	_check(not traits.step_used, "Non-projectile triggered a counter")
	for i in 2:
		var bullet = load("res://scripts/effects/bullet.gd").new()
		bullet.info = {"kind":"bullet", "attacker":a}
		bullet.direction = Vector2.LEFT
		bullet.height = 95
		bullet.position = p.position + Vector2(140,-95)
		world.add_child(bullet)
	await _frames(11)
	_check(traits.step_used and p.health == p.max_health, "A real projectile failed to trigger Perfect Step")
	await _snapshot("step")
	await _frames(17)
	_check(a.health == 915 and b.health == 1000, "Counter missed, hit twice or hit outside its path")
	p.dash_timer = 0
	p._end_dash()
	p.state = "idle"
	p.update_animation(.04)
	p.hit(20, p.position, Vector2.LEFT, {"kind":"bullet"})
	await _frames(26)
	_check(a.health == 915, "Invulnerability without a dash triggered a counter")
	var light = load("res://scripts/effects/portable_light.gd").new()
	light.position = p.position
	world.add_child(light)
	p._update_run(.01, false)
	_check(not p.invisible, "Entering light granted invisibility")
	light.position.x += 400
	p._update_run(.01, false)
	_check(p.invisible and traits.shadow_cd == 8 and p.sprite.modulate.a < .5, "Leaving light did not hide Ronin")
	p._update_run(1.51, false)
	_check(not p.invisible, "Shadow Walker did not end")
	light.position.x -= 400
	p._update_run(.01, false)
	light.position.x += 400
	p._update_run(.01, false)
	_check(not p.invisible, "Shadow Walker ignored cooldown")
	run.add_chip("impact_dash")
	p.start_dash(Vector2.RIGHT)
	_check(not traits.step_used, "New dash did not refresh the counter")
	_check(p._ghosting, "Impact Dash did not allow passage through enemies")
	p._end_dash()
	_check(not p._ghosting and not p.invisible, "Dash ended with collision bypass or invisibility")
	p.on_round_start()
	_check(not traits.lone and traits.shadow_cd == 0 and run.has("impact_dash"), "Round reset lost chips or kept passive state")
	a.free()
	b.free()
	light.free()
	await _clear_effects()


func _upgrades() -> void:
	run.new_run()
	run.character = "protagonist"
	_check(p.shield == 50 and p.max_shield() == 50,"Gunslinger keeps 50 shield")
	var a = _foe(Vector2(340, 0))
	run.add_chip("passive_3")
	run.add_chip("passive_3")
	_check(run.count("pink") == 2 and run.passive_value("hot_swap") == 65 and run.passive_value("quickdraw") == 20 and run.passive_value("encore") == 25,
			"Stacking the third passive should affect only that slot")
	run.exchange_chips(["passive_3"])
	_hit(a, "pistol")
	_hit(a, "rifle")
	await _frames(3)
	_check(a.health == 930, "Hot Swap+ should deal 50 bonus damage")
	run.add_chip("passive_1")
	run.add_chip("passive_2")
	p.weapon_index = 1
	traits.reset()
	_wheel()
	_hit(a, "rifle")
	_check(a.health == 917, "Quickdraw+ should grant 30% damage")
	p.ammo.pistol = 0
	traits.elimination()
	_check(p.ammo.pistol == roundi(p.mag_size("pistol") * .4), "Encore+ should refill 40%")

	run.character = "photographer"
	p.current_spread = 12
	p.update_animation(0)
	p.aim_override = p.position + p.muzzle_position() + Vector2(900, 0)
	var b = _foe(Vector2(530, 58))
	await _frames(2)
	traits.frame_targets(.49)
	_check(a.frozen_time == 0, "Perfect Focus+ shortened Freeze Frame's hold time")
	traits.frame_targets(.51)
	_check(a.frozen_time == 1.5 and b.frozen_time == 1.5, "Freeze Frame+ should freeze two targets")
	var shot := {"weapon":"rifle", "crit_margin":.09}
	_check(traits.resolve_hit(a, 10, shot) == 10 * p.crit_multiplier and traits.focus_percent(5) == 25,
			"Perfect Focus+ should add 10% crit per second, capped at 25%")
	for i in 4:
		_hit(b, "rifle", 20)
	await _frames(16)
	_check(b.health == 905 and traits.hits == 0, "Double Exposure+ should echo 75% damage")
	a.free()
	b.free()
	await _clear_effects()

	run.character = "volt"
	a = _foe(Vector2(335, 0))
	traits.dodge(Vector2.LEFT)
	await _frames(26)
	_check(a.health == 940, "Perfect Step+ should deal 60 damage")
	traits.was_lit = true
	p.in_light = false
	traits.tick(.01)
	_hit(a, "rifle", 20)
	_check(a.health == 912, "Lone Wolf+ should grant 40% damage")
	_check(traits.shadow == 2.5 and traits.shadow_cd == 8, "Shadow Walker+ should last 2.5s")
	run.exchange_chips(["passive_2"])
	_hit(a, "rifle", 20)
	_check(a.health == 887 and run.passive_value("shadow_walker") == 2.5, "Selling a chip should revert only its passive")
	for id in ["lightborn", "photosynthesis", "photonic_charge", "darkwalker", "nightcrawler", "blackout", "passive_2"]:
		run.add_chip(id)
	_check(run.count("pink") == 9 and run.tier("pink") == 3, "Pink upgrades should count toward Major")
	run.add_chip("saturation_dampener")
	_check(run.count("pink") == 10 and run.tier("pink") == 3, "Tenth pink chip should keep Major")
	var light = load("res://scripts/effects/portable_light.gd").new()
	light.position = p.position
	world.add_child(light)
	p.exposure = 0.0
	p._update_run(1.0, false)
	_check(is_equal_approx(p.exposure, p.exposure_rate * .85), "Saturation Dampener should reduce exposure gain by 15%")
	run.exchange_chips(["saturation_dampener"])
	p.exposure = 0.0
	p._update_run(1.0, false)
	_check(is_equal_approx(p.exposure, p.exposure_rate), "Selling Saturation Dampener should restore normal exposure gain")
	light.free()
	run.new_run()
	_check(run.passive_value("shadow_walker") == 1.5 and run.count("pink") == 0, "Upgrade persisted across runs")
	a.free()


func _run() -> void:
	run = root.get_node("Run")
	run.new_run()
	run.character = "protagonist"
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	p.get_node("Camera2D").enabled = false
	p.position = Vector2(520,620)
	world.add_child(p)
	p.set_physics_process(false)
	p.facing = "e"
	p.aim_override = p.position + Vector2(900,-100)
	traits = p.passives
	world.add_child(load("res://scripts/player_hud.gd").new())
	await _gunslinger()
	await _snapshot_hero()
	await _ronin()
	_check(checks >= 49, "A passive scenario ended early")
	await _upgrades()
	_check(checks >= 65, "An upgrade scenario ended early")
	print("Character passives: %d checks, %d failures" % [checks, failures])
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
