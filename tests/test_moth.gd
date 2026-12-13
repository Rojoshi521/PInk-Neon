extends SceneTree
var world := Node2D.new()
class Counter extends Node:
	var total := 0
	func on_enemy_down(_enemy):
		total += 1

var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func spawn(at: Vector2):
	var n = load("res://scenes/characters/moth.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var difficulty = load("res://scripts/run/difficulty.gd")
	check("moth" in difficulty.ROSTERS[3] and "moth" in difficulty.ENDLESS_POOL,"Roster")
	var run = root.get_node("Run")
	run.loadout_done = true
	run.augments = ["spectral_pulse","blink","hardlight_dome","rupture"]
	run.equipment = "thruster_pack"
	root.add_child(world)
	current_scene = world

	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.position = Vector2(465,330)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	var hud = load("res://scripts/player_hud.gd").new()
	world.add_child(hud)
	var counter := Counter.new()
	world.add_child(counter)
	counter.add_to_group("run_director")
	p.health = 500
	for mode in ["hit","evade","height","wall","immune","kill","stagger"]:
		var n = spawn(Vector2(140,330))
		n.player = p
		n._set_state(n.State.CHASE)
		p.position = Vector2(465,330)
		p.height = 0
		p.invulnerable = 1 if mode=="immune" else 0
		var hp: float = p.health+p.shield
		var count := counter.total
		await physics_frame
		n._shoot()
		check(get_nodes_in_group("enemy_bullet").is_empty(),"Never shoots")
		n._chase(.8)
		n._chase(.72)
		n._update_animation(.01)
		check(n.diving and n.lift>80 and not n.dead and hp==p.health+p.shield,"Warning")
		var wall
		match mode:
			"evade": p.position.y += 100
			"height": p.height = 60
			"kill": n.hit(500,n.position,Vector2.LEFT,{"player":true})
			"stagger":
				n.stagger(.2)
				check(not n.diving and n.lift==0 and not n.dead,"Stagger")
				n.free()
				continue
			"wall":
				p.position.x += 120
				wall = StaticBody2D.new()
				var shape := CollisionShape2D.new()
				shape.shape = RectangleShape2D.new()
				shape.shape.size = Vector2(15,140)
				wall.add_child(shape)
				wall.position = Vector2(525,330)
				world.add_child(wall)
		await physics_frame
		for i in 65:
			n._chase(1.0/60)
			n._update_animation(1.0/60)
		check(n.dead and n.health==0 and n.respawn_time==0,"Defeat "+mode)
		check(counter.total==count+1,"Round notified once")
		check(is_equal_approx(hp-p.health-p.shield,60 if mode=="hit" else 0),"Damage "+mode)
		if mode!="kill":
			check(n.position==Vector2(465,330),"Locked impact")
		if wall:
			wall.free()
	print("Moth checks finished with %d failures" % failed)
	quit(1 if failed else 0)
