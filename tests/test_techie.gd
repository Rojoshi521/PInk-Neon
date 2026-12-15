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
	var n = load("res://scenes/characters/techie.tscn").instantiate()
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
	for i in 120:
		await physics_frame
		if get_nodes_in_group("enemy_grenade").size() == 2:
			break
	n.set_physics_process(false)
	var pair := get_nodes_in_group("enemy_grenade")
	check(pair.size() == 2 and get_nodes_in_group("enemy_bullet").is_empty(),"Twin launch")
	var hp: float = (p.health + p.shield)
	if pair.size() == 2:
		for drone in pair:
			drone.set_process(false)
			drone._process(.8)
		check(pair[0].floor_position().distance_to(pair[1].floor_position()) > 80,"Drones split")
		p.invulnerable = 0
		p.position.y += 120
		pair[0]._process(1)
		check((p.health + p.shield) == hp,"Dodge after lock")
		p.position.y -= 120
		pair[1]._process(1.2)
		check(is_equal_approx(hp-(p.health + p.shield),8.0),"Drone damage")
	n._chase(1)
	n._use_ability(1)
	n._chase(.01)
	check(n._move == "aim","Pulse cue")
	n._chase(.5)
	var line = world.get_child(-1)
	var pulse = load("res://scripts/effects/techie_line.gd")
	check(line.get_script() == pulse,"Pulse spawned")
	if line.get_script() == pulse:
		p.invulnerable = 0
		hp = (p.health + p.shield)
		p.position.x += 52
		line._process(.74)
		check((p.health + p.shield) == hp,"No damage during warning")
		line._process(1)
		check(is_equal_approx(hp-(p.health + p.shield),18.0),"One hit in overlap")
		check(p.debuff_strength.get("techie_slow") == .4,"Movement slow")
		p._update_buffs(3.1)
		check(not p.debuffs.has("techie_slow"),"Slow expires")
		for mode in ["dodge","deck","dash"]:
			var wave = pulse.new()
			wave.setup(n.position,Vector2(465,330),0)
			wave.damage = 18
			world.add_child(wave)
			p.position.y = 440 if mode == "dodge" else 330
			p.height = 54 if mode == "deck" else 0
			p.invulnerable = 1 if mode == "dash" else 0
			hp = (p.health + p.shield)
			wave._process(2)
			check((p.health + p.shield) == hp and not p.debuffs.has("techie_slow"),mode)
	print("Techie checks finished with %d failures" % failed)
	quit(1 if failed else 0)
