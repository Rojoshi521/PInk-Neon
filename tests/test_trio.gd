extends SceneTree
## --fixed-fps 60 --script res://tests/test_trio.gd [-- --preview]
var world := Node2D.new()
var run
var p
var failed := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(note)

func wait_ticks(n: int) -> void:
	for i in n:
		await physics_frame

func foe(offset: Vector2):
	var f = load("res://scenes/characters/guard_h1.tscn").instantiate()
	f.position = p.position + offset
	f.max_health = 1000
	f.drop_chance = 0
	world.add_child(f)
	f.set_physics_process(false)
	return f

func shoot() -> void:
	p.update_shooting(.01)
	if run.character == "hotwire":
		check(is_equal_approx(p.current_spread, 40.0), "80 degree sweep")
	p.fire(p.weapon_stats.rifle)
	p.update_animation(.01)
	check(p.sprite.animation == "attack_e", "Attack pose " + run.character)

func _capture_meter() -> void:
	if "--preview" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var corner := Rect2i(image.get_size()-Vector2i(320,205),Vector2i(320,205))
		image.get_region(corner).save_png("res://tests/results/meter-" + run.character + ".png")


func _resources() -> void:
	var kit = p.trio
	run.character = "hotwire"
	p.aim_override = p.global_position + Vector2(900,-110)
	Input.action_press("fire")
	Input.action_press("reload")
	var count := 0
	for tick in 720:
		var previous = kit.swings
		kit.tick(1.0/60)
		p.update_shooting(1.0/60)
		if kit.swings != previous:
			count += 1
	Input.action_release("fire")
	Input.action_release("reload")
	check(count >= 50 and kit.heat == 10, "Sustained swings beyond rifle capacity")
	check(p.ammo.is_empty() and p.reload_timer == 0, "Clamps never reload")
	await _capture_meter()
	run.add_chips(["combat_roll","quickloader","extended_magazine"])
	p.fire(p.weapon_stats.rifle)
	var before = p.fire_timer
	p.start_dash(Vector2.RIGHT)
	check(is_equal_approx(p.fire_timer,before*.7) and kit.cooling > 2, "Clamp upgrades")
	p._end_dash()
	p.dash_timer = 0

	run.new_run()
	run.character = "swarm"
	check(kit.capacity() == 6, "Base hive")
	for i in 6:
		p.fire(p.weapon_stats.rifle)
	p.start_reload()
	check(not kit.ready_to_attack() and p.reload_timer == 0, "Full hive in flight")
	p.reset_travel_history()
	p._update_augment_effects(.1)
	kit.mark(p, 1, {"launch":kit.launch})
	kit.recover(.51)
	check(kit.flights.size() == 5 and kit.ready_to_attack(), "Hit returns early")
	kit.combat_roll(.3)
	check(kit.flights.size() == 4, "Recall one")
	await _capture_meter()
	kit.recover(1.1)
	check(kit.flights.is_empty(), "Misses return too")
	p.rewind(3)
	check(kit.flights.size() == 6, "Rewind restores bee timers")
	run.add_chips(["extended_magazine","quickloader"])
	check(kit.capacity() == 7 and kit.ready_to_attack(), "Expanded hive")
	kit.recover(1.4)
	check(kit.flights.is_empty(), "Accelerated bee return")

	run.new_run()
	run.character = "highscore"
	for i in 20:
		p.fire(p.weapon_stats.rifle)
	p.start_reload()
	check(not kit.ready_to_attack() and kit.energy == 0 and p.reload_timer == 0, "Arcade lockout")
	p.reset_travel_history()
	p._update_augment_effects(.1)
	p.storm_time = 1
	check(kit.ready_to_attack(), "Bullet Storm bypasses depletion")
	p.fire(p.weapon_stats.rifle)
	check(kit.energy == 0, "Free pixel")
	p.storm_time = 0
	kit.recover(.45)
	check(kit.energy == 0, "Arcade recharge delay")
	kit.recover(.5)
	check(kit.energy == 20 and not kit.ready_to_attack(), "Restart threshold")
	await _capture_meter()
	kit.killed(p)
	check(kit.energy == 30 and kit.ready_to_attack(), "Kill grants energy")
	p.rewind(3)
	check(kit.energy == 0 and kit.depleted, "Rewind restores arcade lockout")
	kit.combat_roll(.3)
	check(kit.energy == 30 and kit.ready_to_attack(), "Roll grants energy")
	kit.recover(5)
	check(kit.energy == 100, "Charge capped")
	run.add_chip("first_impression")
	check(kit.spend() == 1.5 and kit.spend() == 1.0, "Full charge opener")
	run.new_run()
	run.character = "volt"
	check(p.ammo.rifle == p.mag_size("rifle"), "Switch back to standard magazines")
	await wait_ticks(3)


func _run() -> void:
	run = root.get_node("Run")
	run.new_run()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	p.position = Vector2(500,600)
	p.get_node("Camera2D").enabled = false
	world.add_child(p)
	p.set_physics_process(false)
	p.facing = "e"
	p.crit_chance = 0
	p.aim_override = p.position + Vector2(900,-110)
	var picker = load("res://scripts/run/character_picker.gd").new()
	root.add_child(picker)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = picker._tab(3).get_center()
	picker._gui_input(click)
	await wait_ticks(4)
	check(picker.previews[3].visible and not picker.previews[0].visible, "Picker second page")
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/trio.png")
	picker.queue_free()
	await process_frame
	world.add_child(load("res://scripts/player_hud.gd").new())
	for id in ["swarm","hotwire","highscore"]:
		run.new_run()
		var menu = load("res://scripts/run/loadout_screen.gd").new()
		root.add_child(menu)
		await process_frame
		await process_frame
		var key := InputEventKey.new()
		key.physical_keycode = KEY_1 + run.CHARACTERS.keys().find(id)
		key.pressed = true
		root.push_input(key,true)
		key.pressed = false
		root.push_input(key,true)
		await process_frame
		check(run.character == id, "Loadout shortcut " + id)
		menu.get_child(0).choose(0)
		await process_frame
		menu.get_child(0).choose(0)
		await process_frame
		check(not paused and run.loadout_done, "Loadout complete " + id)
		check(p.weapon() == "rifle", id + " ready")
		p.velocity = Vector2.RIGHT * 200
		p.state = "walk"
		p.trio.attack_time = .1
		p.update_animation(.01)
		check(p.sprite.animation == "attack_walk_e", "Attack while moving " + id)
		p.velocity = Vector2.ZERO
		p.state = "idle"
		for d in p.DIRECTIONS:
			for a in ["idle","walk","run_rifle","dash_rifle","crouch","crouch_walk","aim_rifle","attack"]:
				check(p.sprite.sprite_frames.get_frame_count(a+"_"+d) > 1, id + a + d)
		for i in 3:
			var passive = run.CHARACTERS[id].passives[i]
			var chip = run.PASSIVE_CHIPS[i]
			check(not run.chip_details(chip,true).desc.is_empty(), passive)
			run.add_chip(chip)
			check(run.passive_value(passive) == run.PASSIVE_UPGRADES[passive][1], passive + " upgrade")
	run.new_run()
	run.character = "swarm"
	var a = foe(Vector2(310,70))
	var b = foe(Vector2(300,-140))
	var rear = foe(Vector2(-200,0))
	await wait_ticks(3)
	shoot()
	await wait_ticks(18)
	check(a.health == 984 and p.trio.pollen.has(a), "Homing stinger")
	check(is_equal_approx(p.trio.mark(a,100,{}),115), "Mark bonus")
	for i in 5:
		p.on_kill(a,{"player":true})
	check(p.trio.pollen.has(b) and p.trio.bees() == 1, "Pollination and companion")
	p.trio.tick(10.1)
	await wait_ticks(22)
	check(rear.health < 1000, "Companion auto attack")
	var before = p.shield
	p.hit(10,p.position,Vector2.RIGHT)
	check(p.shield == before and p.trio.barrier == 10, "Barrier")
	run.new_run()
	run.character = "hotwire"
	check(p.shield == p.base_shield + 50, "Hotwire shield")
	var back_hp = rear.health
	shoot()
	check(a.health == 929 and b.health == 945 and rear.health == back_hp, "Sweep arc")
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(24,300)
	wall.add_child(shape)
	wall.position = p.position + Vector2(150,0)
	world.add_child(wall)
	await wait_ticks(2)
	shoot()
	check(a.health == 929 and b.health == 945, "Wall blocks sweep")
	wall.queue_free()
	await wait_ticks(2)
	shoot()
	shoot()
	await wait_ticks(3)
	check(rear.health == back_hp-40 and p.trio.rate() == 1.2, "Pulse and overclock")
	p.trio.tick(2.1)
	check(p.trio.rate() == 1, "Overclock reset")
	p.shield = 0
	for i in 5:
		p.on_kill(a,{"player":true})
	check(p.shield == 10, "Scrap Metal")
	run.new_run()
	run.character = "highscore"
	a.position = p.position + Vector2(310,0)
	await wait_ticks(3)
	p.aiming_down = true
	p.base_spread = 0
	p.bloom = 0
	var hp_a = a.health
	var hp_b = b.health
	shoot()
	await wait_ticks(24)
	check(a.health == hp_a-22 and b.health == hp_b-11, "Pixel bounce")
	for i in 10:
		p.on_kill(a,{"player":true})
	check(p.trio.bonus() == 20 and p.trio.pickups.size() == 1, "Combo and drop")
	p.position = a.position
	p.trio.tick(.1)
	check(p.trio.duration == 6 and p.trio.pickups.is_empty(), "Pickup collected")
	p.hit(9999,p.position,Vector2.RIGHT)
	check(p.trio.combo == 0 and run.extra_life_used and p.health == p.max_health*.25 and p.invulnerable == 2, "Extra life")
	p.on_round_start()
	check(not p.trio.revive(), "Continue only once in run")
	run.new_run()
	check(not run.extra_life_used and run.trio_kills == 0, "New run reset")
	for target in [a,b,rear]:
		target.queue_free()
	await wait_ticks(2)
	await _resources()
	check(checks >= 266, "Resource scenarios completed")
	print("Trio: %d checks, %d failures" % [checks,failed])
	world.queue_free()
	await process_frame
	quit(int(failed > 0))
