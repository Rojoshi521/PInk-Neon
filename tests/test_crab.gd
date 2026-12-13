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
	var n = load("res://scenes/characters/crab.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check("crab" in difficulty.ROSTERS[4] and "crab" in difficulty.ENDLESS_POOL,"Roster")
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
	n.root_timer = 20
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	for fps in [30,60,120]:
		n._stop_beam()
		hp = p.health+p.shield
		for i in fps*3:
			n._chase(1.0/fps)
			n._update_animation(1.0/fps)
		check(is_equal_approx(hp-p.health-p.shield,20),"Steady damage at %d" % fps)
	hp = p.health+p.shield
	p.position = n.position+Vector2(0,175)
	n._chase(.05)
	check(not n.touching,"Outrun tracking")
	for i in 60:
		n._chase(1.0/60)
	check(n.touching and p.health+p.shield<hp,"Reacquire")
	n.stagger(.1)
	check(n.charge==0,"Interrupt")
	for mode in ["wall","height","range","immune","emp"]:
		p.position = Vector2(465,330)
		p.height = 65 if mode=="height" else 0
		p.invulnerable = 2 if mode=="immune" else 0
		n.emp_timer = 1 if mode=="emp" else 0
		hp = p.health+p.shield
		var wall
		if mode=="range":
			p.position.x+=295
		if mode=="wall":
			wall = StaticBody2D.new()
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			shape.shape.size = Vector2(15,140)
			wall.add_child(shape)
			wall.position = Vector2(300,330)
			world.add_child(wall)
		await physics_frame
		for i in 80:
			n._chase(1.0/60)
		check(hp==p.health+p.shield,"Beam "+mode)
		if wall:
			wall.free()
	p.position = n.position+Vector2(98,0)
	n.emp_timer = 0
	hp = p.health+p.shield
	n._chase(.01)
	n._chase(.25)
	check(n.action=="claw" and hp==p.health+p.shield,"Claw windup")
	n._chase(.11)
	check(is_equal_approx(hp-p.health-p.shield,15),"Claw hit")
	n._chase(.49)
	check(is_equal_approx(hp-p.health-p.shield,17),"Laser during recovery")
	n._go_down()
	check(n.charge==0,"Death stops beam")
	print("Crab checks finished with %d failures" % failed)
	quit(1 if failed else 0)
