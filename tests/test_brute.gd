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
	var n = load("res://scenes/characters/brute.tscn").instantiate()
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
	n.cooldown = 10
	for i in 100:
		await physics_frame
		if n.swing > 0:
			break
	check(n.position.x > 300 and n.swing > 0,"Closes to melee")
	n.set_physics_process(false)
	n.swing = 0
	for mode in ["hit","escape","wall","height","stagger"]:
		p.position = n.position+Vector2(99,0)
		p.height = 0
		p.invulnerable = 0
		var hp: float = p.health+p.shield
		n._chase(.21)
		check(n.swing > 0 and p.health+p.shield==hp,"Windup")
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
		check(is_equal_approx(hp-p.health-p.shield,18 if mode=="hit" else 0),"Punch "+mode)
		n.swing = 0
		if wall:
			wall.free()
	n.hit(45,n.position,Vector2.ZERO)
	n._use_ability(1)
	n._use_ability(1)
	check(n.health==225 and n.extra==70 and n.max_health==270,"No stacking")
	n.hit(30,n.position,Vector2.ZERO)
	check(n.extra==40 and n.health==195,"Temporary health first")
	n._update_animation(5.1)
	check(n.health==155 and n.max_health==200,"Remove only leftover")
	n._use_ability(1)
	n.hit(90,n.position,Vector2.ZERO)
	check(n.extra==0 and n.health==135,"Overflow")
	n._update_animation(5.1)
	check(n.health==135 and n.frenzy==0,"No double deduction")
	for boosted in [false,true]:
		if boosted:
			n._use_ability(1)
		var count := 0
		for i in 240:
			if n.swing==0:
				count += 1
			n._chase(1.0/60)
			n._update_animation(1.0/60)
		check(count==(6 if boosted else 4),"Cadence %d" % count)
		n.swing=0
	check(get_nodes_in_group("enemy_bullet").is_empty(),"Melee only")
	print("Brute checks finished with %d failures" % failed)
	quit(1 if failed else 0)
