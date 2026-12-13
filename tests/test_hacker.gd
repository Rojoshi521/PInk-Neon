extends SceneTree
var world := Node2D.new()
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func spawn(at: Vector2):
	var n = load("res://scenes/characters/hacker.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var run = root.get_node("Run")
	run.loadout_done = true
	run.augments = ["spectral_pulse","blink","hardlight_dome","rupture"]
	run.equipment = "thruster_pack"
	root.add_child(world)
	current_scene = world
	var n = spawn(Vector2(140,330))
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.position = Vector2(465,330)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	var hud = load("res://scripts/player_hud.gd").new()
	world.add_child(hud)
	n.player = p
	await physics_frame
	n._set_state(n.State.CHASE)
	n.set_physics_process(true)
	var shots := {}
	var g
	for i in 300:
		await physics_frame
		for bullet in get_nodes_in_group("enemy_bullet"):
			shots[bullet.get_instance_id()] = true
		g = get_first_node_in_group("enemy_grenade")
		if g:
			break
	check(shots.size() == 8,"First burst " + str(shots.size()))
	check(g != null and g.radius == 260,"Throw")
	n.set_physics_process(false)
	if g:
		var ab = p.abilities
		p.invulnerable = 0
		var spot: Vector2 = p.position
		p.position.y += 145
		g._explode()
		check(ab.hacked_time == 0, "Outside ring")
		p.position = spot
		p.height = 54
		g._explode()
		check(ab.hacked_time == 0,"Different deck")
		p.height = 0
		g._explode()
		check(ab.hacked_time == 4,"No lockout")
		var charges: Array = ab.charges.duplicate()
		for code in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_Q]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.pressed = true
			root.push_input(event)
			event = event.duplicate()
			event.pressed = false
			root.push_input(event)
		await physics_frame
		await physics_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("res://tests/results/hacker_hud.jpg",.96)
		ab.use_equipment()
		for i in 4:
			ab.use(i)
		check(ab.charges == charges and p.thrust_time == 0,"Lock bypass")
		ab.charges[0] = 0
		ab.cd_left[0] = 1
		for i in 245:
			await physics_frame
		check(ab.hacked_time == 0 and ab.charges[0] > 0,"Cooldown or recovery")
		ab.use(0)
		check(ab.charges[0] == 0,"Augment did not recover")
		ab.use_equipment()
		check(p.thrust_time > 0,"Equipment did not recover")
	world.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await preview()
	print("Hacker checks finished with ",failed," failures")
	quit(1 if failed else 0)


func preview():
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	RenderingServer.set_default_clear_color(Color("16172b"))
	for row in 3:
		for col in 5:
			var n = spawn(Vector2(190+385*col,315+row*350))
			n.scale = Vector2.ONE*1.34
			n.facing = ["s","se","e","ne","n"][col]
			if row == 1:
				n.anim_action = "run"
				n.velocity = Vector2.RIGHT*220
			if row == 2:
				n.anim_action = n.aim_anim
				if col > 2:
					n._move = "throw"
					n._move_t = .32 if col == 3 else .46
			n._update_animation(.31)
	for i in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://tests/results/hacker_poses.jpg",.98)
