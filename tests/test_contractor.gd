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
	var n = load("res://scenes/characters/contractor.tscn").instantiate()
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
	for i in 110:
		await physics_frame
		for b in get_nodes_in_group("enemy_bullet"):
			shots[b.get_instance_id()] = true
	n.set_physics_process(false)
	check(shots.size()==1 and is_equal_approx(hp-p.health-p.shield,23),"Rifle shot")
	for mode in ["destroy","escape","elevation","wall","explode","cleanup"]:
		p.position = Vector2(540,330)
		p.height = 0
		p.invulnerable = 0
		hp = p.health+p.shield
		n._deploy_cd = 0
		n._chase(.01)
		n._chase(.59)
		n._chase(.5)
		var dog = n.unit
		check(is_instance_valid(dog),"Deploy "+mode)
		if not is_instance_valid(dog):
			break
		n._deploy_cd = 0
		n._chase(.01)
		check(n._move == "" and n.unit == dog,"One hound")
		var start = dog.position
		for i in 140:
			await physics_frame
			if dog.armed:
				break
		check(dog.armed and start.distance_to(dog.position)>120,"Chase and arm")
		check(hp==p.health+p.shield,"No early damage")
		var wall
		match mode:
			"destroy":
				dog.hit(20,dog.position,Vector2.LEFT,{"player":true})
				check(dog.health==25 and dog.nameplate.health==25,"Health bar")
				dog.hit(50,dog.position,Vector2.LEFT,{"player":true})
				check(dog.dead and not n.dead,"Disarm")
			"escape":
				p.position += Vector2(220,0)
			"elevation":
				p.height = 70
			"wall":
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(10,175)
				wall.add_child(shape)
				wall.position = dog.position.lerp(p.position,.5)
				world.add_child(wall)
			"cleanup":
				n._go_down()
		for i in 62:
			await physics_frame
		check(not is_instance_valid(dog),"Removed "+mode)
		check(is_equal_approx(hp-p.health-p.shield,34 if mode=="explode" else 0),"Damage "+mode)
		if wall:
			wall.free()
	print("Contractor checks finished with %d failures" % failed)
	quit(1 if failed else 0)
