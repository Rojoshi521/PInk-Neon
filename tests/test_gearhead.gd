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
	var n = load("res://scenes/characters/gearhead.tscn").instantiate()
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
	check(star != null and star.get_script() == load("res://scripts/effects/wrench.gd"),"Wrench")
	if star:
		check(star.global_position.distance_to(n.sprite.to_global(n.sprite.hand)) < 24,"Palm origin")
	for i in 36:
		await physics_frame
	check(is_equal_approx(hp-p.health-p.shield,14),"Throw damage")
	n._chase(.5)
	n._use_ability(1)
	n._chase(.01)
	n._chase(.58)
	var g = n.turret
	check(is_instance_valid(g),"Deployed")
	if g:
		g.set_physics_process(false)
		p.invulnerable = 0
		hp = p.health+p.shield
		var start: Vector2 = p.position
		for mode in ["wall","dash","elevation","outside","hit"]:
			var wall
			p.position = start
			p.dash_timer = .5 if mode == "dash" else 0
			p.height = 54 if mode == "elevation" else 0
			if mode == "wall":
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(30,160)
				wall.add_child(shape)
				wall.position = Vector2(300,330)
				world.add_child(wall)
			await physics_frame
			g.elapsed = 0
			for i in 170:
				g._physics_process(1.0/60)
			check(p.health+p.shield == hp,"No early damage")
			if mode in ["hit","outside"]:
				check(p.position.distance_to(g.position)<10,"Pull")
			else:
				check(p.position == start,"Blocked "+mode)
			if mode == "outside":
				p.position = start
			elif mode != "hit":
				p.position = g.position+Vector2(110,0)
			if mode == "dash":
				p.invulnerable = .2
			else:
				p.invulnerable = 0
			g._physics_process(.18)
			p.invulnerable = 0
			g._physics_process(.02)
			check(is_equal_approx(hp-p.health-p.shield,32 if mode == "hit" else 0),"Explosion "+mode)
			if wall:
				wall.free()
		n._go_down()
		check(g.is_queued_for_deletion(),"Cleanup")
	print("Gearhead checks finished with %d failures" % failed)
	quit(1 if failed else 0)
