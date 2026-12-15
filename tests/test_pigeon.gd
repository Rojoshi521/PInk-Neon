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
	var n = load("res://scenes/characters/pigeon.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check("pigeon" in difficulty.ROSTERS[2] and "pigeon" in difficulty.ENDLESS_POOL,"Roster")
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
	n.facing = "e"
	check(n._can_aim_walk() == false, "Rigged pigeon has no frame-based aim walk")
	n._shoot()
	n._chase(.34)
	check(n.facing=="w" and get_nodes_in_group("enemy_bullet").is_empty(),"Turns before shot")
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	n._chase(.13)
	var shot = get_first_node_in_group("enemy_bullet")
	check(shot!=null and shot.direction.x>.99 and n.facing=="w","Rear projectile")
	for i in 50:
		await physics_frame
	check(is_equal_approx(hp-p.health-p.shield,12),"Dropping damage")
	n._chase(.55)
	var start = n.position
	n._use_ability(1)
	n._chase(.01)
	n._chase(n.TAKEOFF+n.PASS_TIME+.05)
	n._update_animation(.01)
	check(n.lift>140 and n.position.x>p.position.x and n.collision_layer==0,"Fly over")
	var bombs = get_nodes_in_group("enemy_grenade")
	check(bombs.size()==3,"Three bombs")
	hp = p.health+p.shield
	p.invulnerable = 0
	for b in bombs:
		b.set_process(false)
		b._process(.9)
	check(hp==p.health+p.shield,"Fuse")
	for b in bombs:
		b._process(.11)
		b._process(.12)
	check(is_equal_approx(hp-p.health-p.shield,22),"Only one blast in range")
	n._chase(n.RETURN_TIME+.05)
	n._update_animation(.01)
	check(n.position==start and n.lift==0 and n.collision_layer==1 and n.action=="","Lands")
	n._use_ability(1)
	n._chase(.01)
	n._chase(.4)
	n.stagger(.1)
	check(n.position==start and n.lift==0 and n.collision_layer==1,"Interruption")
	for mode in ["escape","elevation","dodge"]:
		n._drop(p.position)
		var b = get_first_node_in_group("enemy_grenade")
		hp = p.health+p.shield
		p.invulnerable = 1 if mode=="dodge" else 0
		p.height = 65 if mode=="elevation" else 0
		if mode=="escape":
			p.position.y+=100
		b._process(b.flight_time+b.fuse+.02)
		check(hp==p.health+p.shield,"Avoid "+mode)
	print("Pigeon checks finished with %d failures" % failed)
	quit(1 if failed else 0)
