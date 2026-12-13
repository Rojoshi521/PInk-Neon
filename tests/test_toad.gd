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
	var n = load("res://scenes/characters/toad.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check("toad" in difficulty.ROSTERS[1] and "toad" in difficulty.ENDLESS_POOL,"Roster")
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
	for attack in ["tongue","burst"]:
		for mode in ["hit","escape","wall","height","stagger","dodge"]:
			p.position = n.position+Vector2(430 if attack=="tongue" else 135,0)
			p.height = 0
			p.invulnerable = 1 if mode=="dodge" else 0
			var hp: float = p.health+p.shield
			n.cooldown = 6
			if attack=="burst":
				n._use_ability(1)
			n._chase(.01)
			n._chase(.42)
			n._update_animation(.01)
			check(n.action==attack and hp==p.health+p.shield,"Windup "+attack)
			var wall
			match mode:
				"escape": p.position.y += 120
				"height": p.height = 60
				"stagger": n.stagger(.2)
				"wall":
					wall = StaticBody2D.new()
					var shape := CollisionShape2D.new()
					shape.shape = RectangleShape2D.new()
					shape.shape.size = Vector2(15,140)
					wall.add_child(shape)
					wall.position = n.position+Vector2(80,0)
					world.add_child(wall)
			await physics_frame
			var farthest := 0.0
			for i in 85:
				if n.action=="":
					break
				n._chase(1.0/60)
				n._update_animation(1.0/60)
				farthest = maxf(farthest,n.tip)
			var expected := 17 if attack=="tongue" else 28
			check(is_equal_approx(hp-p.health-p.shield,expected if mode=="hit" else 0),attack+" "+mode)
			check(n.action=="" and n.tip==0,"Recovery")
			if attack=="tongue" and mode=="hit":
				check(is_equal_approx(farthest,430),"Tip meets target")
			if wall:
				check(farthest<80,"Blocked by wall")
				wall.free()
	print("Toad checks finished with %d failures" % failed)
	quit(1 if failed else 0)
