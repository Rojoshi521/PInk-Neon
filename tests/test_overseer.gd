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
	var n = load("res://scenes/characters/overseer.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	root.add_child(world)
	current_scene = world
	var n = spawn(Vector2(140,330))
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.position = Vector2(388,330)
	p.set_physics_process(false)
	n.player = p
	await physics_frame
	n._set_state(n.State.CHASE)
	n.set_physics_process(true)
	for i in 30:
		await physics_frame
	check(n._move == "vanish" and n.sprite.phase > .4,"Sight trigger")
	n.frozen_time = .1
	var held: float = n.sprite.phase
	for i in 4:
		await physics_frame
	check(held == n.sprite.phase,"Freeze")
	for i in 37:
		await physics_frame
	check(n._move == "gone" and not n.sprite.visible and n.get_node("Hitbox/Shape").disabled,"Hidden")
	n.hit(50,n.position,Vector2.RIGHT)
	check(n.health == n.max_health,"Invulnerability")
	for i in 30:
		await physics_frame
	check(n._move == "appear" and n.sprite.visible and not n.get_node("Hitbox/Shape").disabled,"Return")
	var fired := false
	for i in 48:
		await physics_frame
		if get_first_node_in_group("enemy_bullet"):
			fired = true
			break
	check(n._move == "" and n.sprite.kick > 0 and fired,"After teleport attack")
	n.set_physics_process(false)
	n.hit(125,n.position,Vector2.RIGHT)
	n._chase(.016)
	check(n._move == "vanish" and n._half_used,"Half health")
	n._end_move()
	n.light_hit("purple",null)
	check(n._move == "vanish","Purple trigger")
	n._end_move()
	for direction in n.DIRECTIONS:
		n.facing = direction
		n.anim_action = "run"
		n.velocity = Vector2.RIGHT*250
		n._update_animation(.3)
		check(n.sprite.run == 1.0,"Run")
		n.anim_action = n.aim_walk_anim
		n._update_animation(.35)
		check(n.sprite.aim == 1 and n._can_aim_walk() and n._muzzle_offset().is_finite(),"Aim")
	n._go_down()
	n._update_animation(.3)
	check(n.sprite.fall > .5,"Down pose")
	world.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await preview()
	print("Overseer checks finished with ",failed," failures")
	quit(1 if failed else 0)


func preview():
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	RenderingServer.set_default_clear_color(Color("16172b"))
	for row in 3:
		for col in 5:
			var n = spawn(Vector2(190+385*col,315+row*350))
			n.scale = Vector2.ONE*1.29
			n.facing = ["s","se","e","ne","n"][col]
			if row == 1:
				n.anim_action = "run"
				n.velocity = Vector2.RIGHT*240
			if row == 2:
				n.anim_action = n.aim_anim
				if col > 2:
					n._move = "vanish"
					n._move_len = 1
					n._move_t = .36 if col == 3 else .67
			n._update_animation(.32)
	for i in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://tests/results/overseer_poses.jpg",.98)
