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
	var n = load("res://scenes/characters/ruffian.tscn").instantiate()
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
	var orb
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	for i in 90:
		await physics_frame
		orb = get_first_node_in_group("enemy_bullet")
		if orb:
			break
	n.set_physics_process(false)
	check(orb != null and orb.get_script() == load("res://scripts/effects/neon_orb.gd"),"Neon bolt")
	if orb:
		check(orb.global_position.distance_to(n.beam_origin()) < 24,"Palm origin")
	for i in 36:
		await physics_frame
	check(is_equal_approx(hp-p.health-p.shield,12),"Bolt damage")
	n._chase(.5)
	for mode in ["hit","sidestep","wall","elevation","dash"]:
		p.position = Vector2(465,330)
		p.height = 0
		p.invulnerable = 1 if mode == "dash" else 0
		hp = p.health+p.shield
		n._use_ability(1)
		n._chase(.01)
		check(n._move == "beam","Beam triggered")
		n._chase(.7)
		n._update_animation(.01)
		check(n.sprite.sip > .95 and n.sprite.draw_flask > .95,"Sip")
		n._chase(.5)
		n._update_animation(.01)
		check(n.sprite.power > .7 and hp == p.health+p.shield,"Telegraph")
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
		n._chase(.6)
		n._chase(.4)
		check(is_equal_approx(hp-p.health-p.shield,32 if mode == "hit" else 0),"Beam "+mode)
		n._chase(.6)
		n._update_animation(.01)
		check(n._move == "" and n.sprite.power == 0 and n.sprite.draw_flask == 0,"Recovery")
		if wall:
			wall.free()
	print("Ruffian checks finished with %d failures" % failed)
	quit(1 if failed else 0)
