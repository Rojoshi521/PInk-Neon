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
	var n = load("res://scenes/characters/cat.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check("cat" in difficulty.ROSTERS[1] and "cat" in difficulty.ENDLESS_POOL,"Roster")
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
	n.cooldown = 10
	for i in 100:
		await physics_frame
		if n.action == "claw":
			break
	check(n.position.x > 300 and n.action == "claw","Closes to melee")
	n.set_physics_process(false)
	n._begin("")
	for mode in ["hit","escape","wall","height","stagger"]:
		p.position = n.position+Vector2(84,0)
		p.height = 0
		p.invulnerable = 0
		var hp: float = p.health+p.shield
		n._chase(.01)
		n._chase(.21)
		check(n.action == "claw" and p.health+p.shield==hp,"Windup")
		var wall
		match mode:
			"escape": p.position.x += 180
			"height": p.height = 60
			"stagger": n.stagger(.1)
			"wall":
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(10,160)
				wall.add_child(shape)
				wall.position = n.position+Vector2(50,0)
				world.add_child(wall)
		await physics_frame
		n._chase(.21)
		check(is_equal_approx(hp-p.health-p.shield,13 if mode=="hit" else 0), "Claw "+mode)
		n._begin("")
		if wall:
			wall.free()
	for mode in ["hit","dodge","wall","height","stagger","immune"]:
		n.position = Vector2(140,330)
		p.position = Vector2(465,330)
		p.height = 0
		p.invulnerable = 1 if mode=="immune" else 0
		p.statuses.clear()
		n.root_timer = 0
		var hp: float = p.health+p.shield
		n._use_ability(1)
		n._chase(.01)
		n._chase(.5)
		check(n.action=="hairball" and n.position.x==140,"Telegraph")
		var wall
		match mode:
			"dodge": p.position.y += 160
			"height": p.height = 60
			"stagger": n.stagger(.1)
			"wall":
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(15,140)
				wall.add_child(shape)
				wall.position = Vector2(330,330)
				world.add_child(wall)
		await physics_frame
		for i in 15:
			if n.action in ["recover",""]:
				break
			n._chase(1.0/60)
			n._update_animation(1.0/60)
		var ball = get_first_node_in_group("enemy_bullet")
		check(is_instance_valid(ball)==(mode!="stagger"),"Launch "+mode)
		if ball:
			check(ball.direction.is_equal_approx(Vector2.RIGHT),"Locked straight aim")
			check(ball.global_position.distance_to(n.sprite.to_global(n.sprite.mouth))<3,"Mouth origin")
		# A missed shot must finish its full, slower flight before the next case.
		for i in ceili(n.bullet_range*Engine.physics_ticks_per_second/(n.bullet_speed*.8))+2:
			if not is_instance_valid(ball): break
			await physics_frame
		check(is_equal_approx(hp-p.health-p.shield,21 if mode=="hit" else 0),"Impact "+mode)
		check(n.position.x==140,"Stationary shot")
		if wall:
			check(not is_instance_valid(ball),"Wall stopped shot")
			wall.free()
		n._begin("")
	check(get_nodes_in_group("enemy_bullet").is_empty(),"No projectiles")
	print("Cat checks finished with %d failures" % failed)
	quit(1 if failed else 0)
