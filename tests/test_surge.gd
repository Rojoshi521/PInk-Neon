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
	var n = load("res://scenes/characters/surge.tscn").instantiate()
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
	n.keep_distance = 400
	var shots := {}
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	for i in 91:
		await physics_frame
		for b in get_nodes_in_group("enemy_bullet"):
			shots[b.get_instance_id()] = true
	n.set_physics_process(false)
	check(shots.size()==3 and is_equal_approx(hp-p.health-p.shield,21),"Three neon bolts")
	for mode in ["interrupt","hit","dodge","wall","death"]:
		p.position = Vector2(520,330)
		p.invulnerable = 0
		hp = p.health+p.shield
		n._use_ability(1)
		n._chase(.01)
		n._chase(.6)
		check(n.charge>0 and not is_instance_valid(n.rocket),"Windup")
		if mode=="interrupt":
			n.stagger(.1)
			check(n.charge==0,"Stagger cancels")
			continue
		n._chase(.2)
		n._update_animation(.01)
		check(is_instance_valid(n.rocket) and n.sprite.detached,"Arm leaves")
		var wall
		if mode=="wall":
			wall = StaticBody2D.new()
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			shape.shape.size = Vector2(20,160)
			wall.add_child(shape)
			wall.position = Vector2(360,330)
			world.add_child(wall)
		if mode=="dodge":
			p.position.y += 160
		if mode=="death":
			n._go_down()
		var returned := false
		for i in 115:
			await physics_frame
			n._update_animation(1.0/60)
			returned = returned or n.recall > 0
		check(not is_instance_valid(n.rocket) and not n.sprite.detached,"Restored "+mode)
		check(returned == (mode!="death"),"Return animation "+mode)
		check(is_equal_approx(hp-p.health-p.shield,31 if mode=="hit" else 0),"Damage "+mode)
		if wall:
			wall.free()
	print("Surge checks finished with %d failures" % failed)
	quit(1 if failed else 0)
