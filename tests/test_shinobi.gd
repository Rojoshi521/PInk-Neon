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
	var n = load("res://scenes/characters/shinobi.tscn").instantiate()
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
	var star
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	for i in 90:
		await physics_frame
		star = get_first_node_in_group("enemy_bullet")
		if star:
			break
	n.set_physics_process(false)
	check(star != null and star.get_script() == load("res://scripts/effects/shuriken.gd"),"Shuriken")
	if star:
		check(star.global_position.distance_to(n.sprite.to_global(n.sprite.hand)) < 24,"Palm origin")
	for i in 36:
		await physics_frame
	check(is_equal_approx(hp-p.health-p.shield,11),"Throw damage")
	n._chase(.5)
	for mode in ["hit","sidestep","wall","elevation","dash","interrupt"]:
		n.position = Vector2(140,330)
		p.position = Vector2(465,330)
		p.height = 0
		p.invulnerable = 1 if mode == "dash" else 0
		hp = p.health+p.shield
		n._use_ability(1)
		n._chase(.01)
		check(n._move == "leap","Leap triggered")
		n._chase(.4)
		check(n.position.x == 140 and n.lift == 0,"Windup")
		var wall
		if mode == "wall":
			wall = StaticBody2D.new()
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			shape.shape.size = Vector2(35,160)
			wall.add_child(shape)
			wall.position = Vector2(300,330)
			world.add_child(wall)
		if mode == "sidestep":
			p.position.y += 115
		if mode == "elevation":
			p.height = 54
		await physics_frame
		for i in 22:
			if n._move == "leap":
				n._chase(1.0/60)
		n._update_animation(.01)
		if mode != "wall":
			check(n.lift > 105 and n.sprite.draw_blade == 1 and n.get_node("Hitbox").position.y < -105,"Airborne sword pose")
		check(p.health+p.shield == hp,"No early hit")
		if mode == "interrupt":
			n.stagger(.1)
		for i in 65:
			if n._move == "leap":
				n._chase(1.0/60)
		n._update_animation(.01)
		check(is_equal_approx(hp-p.health-p.shield,28 if mode == "hit" else 0),"Sword "+mode)
		check(n._move == "" and n.lift == 0 and n.get_node("Hitbox").position.y == 0,"Recovery")
		if wall:
			check(n.position.x < 300,"Stopped at wall")
			wall.free()
	print("Shinobi checks finished with %d failures" % failed)
	quit(1 if failed else 0)
