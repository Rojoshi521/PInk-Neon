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
	var n = load("res://scenes/characters/ferret.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check(difficulty.ROSTERS[0].count("ferret")==1 and difficulty.ROSTERS[0].size()==3,"Opening roster")
	check("ferret" in difficulty.ENDLESS_POOL,"Endless roster")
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
		if n.action == "swipe":
			break
	check(n.position.x > 300 and n.action == "swipe","Closes to melee")
	n.set_physics_process(false)
	n._begin("")
	for mode in ["hit","escape","wall","height","stagger"]:
		p.position = n.position+Vector2(84,0)
		p.height = 0
		p.invulnerable = 0
		var hp: float = p.health+p.shield
		n._chase(.01)
		n._chase(.21)
		check(n.action == "swipe" and p.health+p.shield==hp,"Windup")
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
		check(is_equal_approx(hp-p.health-p.shield,10 if mode=="hit" else 0),"Swipe "+mode)
		n._begin("")
		if wall:
			wall.free()
	check(not p.debuffs.has("ferret_slow"),"No slow on swipe")
	for mode in ["hit","dodge","wall","height","stagger","immune"]:
		n.position = Vector2(140,330)
		p.position = Vector2(235,330)
		p.height = 0
		p.invulnerable = 1 if mode=="immune" else 0
		p.statuses.clear()
		n.root_timer = 0
		var hp: float = p.health+p.shield
		n._use_ability(1)
		n._chase(.01)
		n._chase(.5)
		check(n.action=="bite" and n.position.x==140,"Telegraph")
		var wall
		match mode:
			"dodge": p.position.y += 160
			"height": p.height = 60
			"stagger": n.stagger(.1)
			"wall":
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(15,140)
				wall.add_child(shape)
				wall.position = Vector2(190,330)
				world.add_child(wall)
		await physics_frame
		for i in 70:
			if n.action in ["recover",""]:
				break
			n._chase(1.0/60)
			n._update_animation(1.0/60)
		check(is_equal_approx(hp-p.health-p.shield,17 if mode=="hit" else 0),"Impact "+mode)
		check(p.debuffs.has("ferret_slow")== (mode=="hit"),"Slow "+mode)
		if mode=="hit":
			check(p.debuff_strength.get("ferret_slow")==.35,"Slow strength")
			p._update_buffs(2.4)
			check(p.debuffs.has("ferret_slow"),"Slow duration")
			p._update_buffs(.2)
			check(not p.debuffs.has("ferret_slow"),"Slow clears")
		if wall:
			check(n.position.x<330,"Wall blocks movement")
			wall.free()
		n._begin("")
	check(get_nodes_in_group("enemy_bullet").is_empty(),"No projectiles")
	print("Ferret checks finished with %d failures" % failed)
	quit(1 if failed else 0)
