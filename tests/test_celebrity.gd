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
	var n = load("res://scenes/characters/celebrity.tscn").instantiate()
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
	p.invulnerable = 0
	var hp: float = p.health+p.shield
	for i in 98:
		await physics_frame
	n.set_physics_process(false)
	check(is_equal_approx(hp-p.health-p.shield,14),"Single blast damage")
	check(get_nodes_in_group("enemy_bullet").is_empty(),"No conventional bullets")
	hp = p.health+p.shield
	n._shoot()
	n._chase(.5)
	p.position.y += 130
	for i in 55:
		await physics_frame
	check(p.health+p.shield == hp,"Sidestepping a wave")
	p.position.y -= 130
	n._shoot()
	n._chase(.5)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(35,160)
	wall.add_child(shape)
	world.add_child(wall)
	wall.position = Vector2(300,330)
	for i in 55:
		await physics_frame
	check(p.health+p.shield == hp,"Cover blocks blast")
	wall.queue_free()
	await physics_frame
	p.height = 54
	n._shoot()
	n._chase(.5)
	for i in 55:
		await physics_frame
	check(is_equal_approx(hp-p.health-p.shield,14),"Wave reaches raised target")
	hp = p.health+p.shield
	n._shoot()
	n._chase(.5)
	p.height = 0
	for i in 55:
		await physics_frame
	check(p.health+p.shield == hp,"Change level after release")
	var a = spawn(Vector2(240,420))
	var b = spawn(Vector2(450,330))
	var far = spawn(Vector2(140,600))
	n._chase(.5)
	n._use_ability(1)
	n._chase(.01)
	check(n._move == "encore","Ability cue")
	n._chase(.5)
	check(is_equal_approx(a._speed_mult(),1.35) and is_equal_approx(b._speed_mult(),1.35),"Nearby allies")
	check(not far.buffs.has("encore") and not n.buffs.has("encore"),"Range and self")
	a._update_light_buffs(2)
	n._release()
	check(a.buffs.get("encore") == 5.0 and is_equal_approx(a._speed_mult(),1.35),"Refresh without stacking")
	a.buffs["speed"] = 7.0
	a._speed_boost = .25
	a.root_timer = 1
	check(a._speed_mult() == 0,"Root overrides Encore")
	a.root_timer = 0
	a._update_light_buffs(5.1)
	check(is_equal_approx(a._speed_mult(),1.25),"Separate light expiry")
	for i in 85:
		await physics_frame
	print("Celebrity checks finished with %d failures" % failed)
	quit(1 if failed else 0)
