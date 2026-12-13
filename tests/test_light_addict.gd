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
	var n = load("res://scenes/characters/light_addict.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	root.add_child(world)
	current_scene = world
	var n = spawn(Vector2(130,360))
	var target = load("res://scenes/player.tscn").instantiate()
	world.add_child(target)
	target.position = Vector2(480,360)
	target.set_physics_process(false)
	n.player = target
	await physics_frame
	# Exercise the actual chase loop, including the inherited freeze and thaw.
	n._set_state(n.State.CHASE)
	n.set_physics_process(true)
	for i in 12:
		await physics_frame
	check(n._move == "attack" and n.sprite.charge > 0, "Live windup")
	n.frozen_time = .1
	var clock: float = n.sprite.clock
	for i in 4:
		await physics_frame
	check(n.sprite.clock == clock,"Pose changed while frozen")
	for i in 8:
		await physics_frame
	check(n.sprite.clock > clock,"Failed to unfreeze")
	n.set_physics_process(false)
	n._move = ""
	for direction in n.DIRECTIONS:
		n.facing = direction
		n.anim_action = "run"
		n.velocity = Vector2.RIGHT*240
		n._update_animation(.15)
		check(n.sprite.gait == 1 and n.sprite.emitter.is_finite(), "Bad run " + direction)
	n.facing = "e"
	n._start_move("attack")
	n._do_move(.69)
	n._update_animation(.69)
	check(n.sprite.charge > .7 and not n._fired,"Missing telegraph")
	n._do_move(.06)
	target.position.y += 190
	n._do_move(.21)
	n._update_animation(.21)
	check(n._fired and n._aim == Vector2.RIGHT and n.sprite.kick > .9,"Fire timing or lock")
	var beams := world.get_children().filter(func(c): return c.get_script() == n.PrismBeam)
	check(beams.size() == 1 and beams[0].source == n, "Beam attachment")
	n._do_move(1.3)
	check(n._move == "", "Recovery")
	n._start_move("ability")
	n._do_move(.99)
	n._update_animation(.99)
	check(n.sprite.summon > .95 and n.sprite.flares.is_empty(),"Charge up")
	n._do_move(.02)
	check(n.sprite.flares.size() == 1,"First buff")
	# Fixed colors for this timing test so a teleport cannot cancel the cast.
	n._pending_buffs = ["red","blue"]
	n._move = "ability"
	n._do_move(.36)
	n._do_move(.35)
	check(n.sprite.flares.size() == 3 and n.shield > 0 and n.buffs.has("gun"),"Three pulses")
	n._go_down()
	n._update_animation(.25)
	check(n.sprite.collapse > .5,"Down pose")
	world.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await preview()
	print("Light Addict checks finished with ",failed," failures")
	quit(1 if failed else 0)


func preview():
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	RenderingServer.set_default_clear_color(Color("16172b"))
	for row in 3:
		for col in 5:
			var n = spawn(Vector2(190+385*col,315+row*350))
			n.scale = Vector2.ONE*1.37
			n.facing = ["s","se","e","ne","n"][col]
			if row == 1:
				n.anim_action = "run"
				n.velocity = Vector2.RIGHT*240
			if row == 2:
				n._move = "attack" if col < 2 else "ability"
				n._move_len = 24.0/11
				n._move_t = [.82,.99,.47,.82,1.25][col]
			n._update_animation(.2)
	for i in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://tests/results/addict_poses.jpg",.98)
