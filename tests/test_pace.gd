extends SceneTree
## Check world-space travel, including shared projectiles that can ricochet.
var failed := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failed += 1

func _run():
	var run = root.get_node("Run")
	run.loadout_done = true
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.show_aim_cone = false
	for id in run.CHARACTERS:
		run.character = id
		check(p.walk_speed==135. and p.sprint_speed==288. and p.crouch_speed==63. and p.dash_speed==720.,id+" movement")
	Input.action_press("move_right")
	p.set_physics_process(true)
	for i in 14: await physics_frame
	check(is_equal_approx(p.velocity.x,135.*p._speed_mods(Vector2.RIGHT)),"Actual walk speed")
	Input.action_release("move_right")
	p.set_physics_process(false)
	var npc = load("res://scenes/characters/guard_h1.tscn").instantiate()
	npc.position = Vector2(0,900)
	world.add_child(npc)
	npc.set_physics_process(false)
	await physics_frame
	npc._move_to(npc.position+Vector2.RIGHT*400,200.,1./60.)
	check(is_equal_approx(npc.velocity.length(),180.),"NPC chase")
	for script in ["effects/bullet","effects/shuriken","run/net_shot"]:
		var shot = load("res://scripts/"+script+".gd").new()
		shot.speed = 1000.
		shot.max_distance = 120.
		shot.info = {"player":script=="effects/bullet"}
		shot.position = Vector2(0,-700)
		world.add_child(shot)
		shot.set_physics_process(false)
		shot._physics_process(.1)
		check(is_equal_approx(shot.position.x,80.),script+" speed")
		shot._physics_process(.1)
		check(is_equal_approx(shot.position.x,120.) and shot.is_queued_for_deletion(),script+" range")
	var grenade = load("res://scripts/effects/grenade.gd").new()
	grenade.to = Vector2.RIGHT*100
	grenade.flight_time = 1.
	grenade.fuse = .6
	world.add_child(grenade)
	grenade._process(.5)
	check(is_equal_approx(grenade.floor_position().x,40.) and grenade.fuse==.6,"Grenade flight and fuse")
	var device = load("res://scripts/effects/thrown_device.gd").new()
	world.add_child(device)
	device._process(.5)
	check(not device.is_queued_for_deletion(),"Thrown device landed early")
	device._process(.125)
	check(device.is_queued_for_deletion(),"Thrown device landed late")
	print("Travel speed checks, failures ",failed)
	quit(int(failed>0))
