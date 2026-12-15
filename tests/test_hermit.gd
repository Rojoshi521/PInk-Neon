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
	var n = load("res://scenes/characters/hermit.tscn").instantiate()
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
	var vial
	for i in 100:
		await physics_frame
		vial = get_first_node_in_group("enemy_grenade")
		if vial:
			break
	n.set_physics_process(false)
	check(vial != null and get_nodes_in_group("enemy_bullet").is_empty(),"Vial released")
	var hp: float = p.health+p.shield
	p.invulnerable = 0
	if vial:
		vial.set_process(false)
		vial._process(1.35)
		check(p.health+p.shield == hp,"Warning period")
		vial._process(.25)
		check(is_equal_approx(hp-p.health-p.shield,8),"Impact")
		check(p.statuses.get("poison") == [3.0,5.0],"Poison duration and damage")
		p.statuses.clear()
		for mode in ["sidestep","elevation","invulnerability"]:
			n._throw_vial()
			var g = get_first_node_in_group("enemy_grenade")
			p.position.y += 100 if mode == "sidestep" else 0
			p.height = 54 if mode == "elevation" else 0
			p.invulnerable = 1 if mode == "invulnerability" else 0
			hp = p.health+p.shield
			g._process(g.flight_time+g.fuse+.1)
			check(p.health+p.shield == hp and p.statuses.is_empty(),mode)
			p.position.y = 330
			p.height = 0
			p.invulnerable = 0
	for mode in ["hit","dodge","wall","root","dash"]:
		n.position = Vector2(140,330)
		p.position = Vector2(465,330)
		n.root_timer = 0
		n._begin("")
		n._use_ability(1)
		n._chase(.01)
		check(n._move == "rage","Rage triggered")
		hp = p.health+p.shield
		n._chase(.7)
		check(n.position.x == 140 and hp == p.health+p.shield,"Charge windup")
		var wall
		if mode == "dodge":
			p.position.y += 125
		if mode == "wall":
			wall = StaticBody2D.new()
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			shape.shape.size = Vector2(40,160)
			wall.add_child(shape)
			wall.position = Vector2(300,330)
			world.add_child(wall)
		if mode == "root":
			n.root_timer = 1
		p.invulnerable = 1 if mode == "dash" else 0
		await physics_frame
		n._chase(.12)
		for i in 42:
			n._chase(1.0/60)
		check(n._move == "recover","Recovery "+mode)
		check(is_equal_approx(hp-p.health-p.shield,26 if mode == "hit" else 0),"Melee damage "+mode)
		if wall:
			check(n.position.x < 285,"Wall stops charge")
			wall.free()
		if mode == "dodge":
			check(n.position.x > 465,"Does not home")
	print("Hermit checks finished with %d failures" % failed)
	quit(1 if failed else 0)
