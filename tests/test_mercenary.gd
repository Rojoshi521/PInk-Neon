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
	var n = load("res://scenes/characters/mercenary.tscn").instantiate()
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
	var volley := {}
	var fired := false
	for i in 340:
		await physics_frame
		for b in get_nodes_in_group("enemy_bullet"):
			if b.info.attacker == n and i < 90:
				volley[b.get_instance_id()] = b.direction
			elif is_instance_valid(n.turret) and b.info.attacker == n.turret:
				fired = true
	check(volley.size() == 5,"Five pellets per volley")
	if volley.size() == 5:
		check(absf(volley.values()[0].angle_to(volley.values()[4])) > .35,"Spread")
	check(fired,"Turret fires independently")
	check(is_instance_valid(n.turret),"Deployment")
	n.set_physics_process(false)
	if is_instance_valid(n.turret):
		var gun = n.turret
		var spot = gun.position
		n._deploy_cd = 0
		n._chase(.1)
		check(n._move == "" and n.turret == gun,"One turret limit")
		gun.hit(20,spot,Vector2.LEFT,{"player":true})
		check(gun.health == 40 and gun.nameplate.health == 40,"Turret HP")
		gun.hit(50,spot,Vector2.LEFT,{"player":true})
		check(gun.dead and not n.dead,"Independent destruction")
		for i in 50:
			await physics_frame
		check(not is_instance_valid(gun),"Turret cleanup")
		n._chase(.1)
		n._chase(.6)
		check(is_instance_valid(n.turret),"Replacement")
		n.respawn_time = 0
		n.hit(500,n.position,Vector2.LEFT)
		check(not is_instance_valid(n.turret) or n.turret.dead,"Owner down")
	print("Mercenary checks finished with %d failures" % failed)
	quit(1 if failed else 0)
