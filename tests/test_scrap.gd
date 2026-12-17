extends SceneTree
## Headless regression and optional --preview of a crowded street.
var Pickup: Script
var failures := 0
var scene: Node2D
var actor: Node2D


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func drop(offset: Vector2, amount: int, lift := 0.):
	var stack = Pickup.new()
	stack.player = actor
	stack.value = amount
	stack.lift = actor.height+lift
	scene.add_child(stack)
	stack.global_position = actor.global_position+offset
	return stack


func stacks() -> Array:
	return get_nodes_in_group("scrap_stack").filter(func(s): return not s.is_queued_for_deletion())


func _run():
	Pickup = load("res://scripts/run/scrap_pickup.gd")
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0.
	d.rival_chance = 0.
	if "--preview" in OS.get_cmdline_user_args():
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	actor = d._player()
	actor.invulnerable = 999.
	while d.phase!=d.Phase.FIGHT:
		await physics_frame
	for foe in d.alive:
		foe.set_physics_process(false)
	d._banner_t = 0.
	d.terrain.set_physics_process(false)
	var before: int = run.scrap
	var buff = preload("res://scripts/buff_pickup.gd").new()
	buff.position = actor.position+Vector2(-345,185)
	scene.add_child(buff)
	for offset in [Vector2(210,212),Vector2(-335,25),Vector2(-225,-154),Vector2(-155,163)]:
		for i in 9:
			drop(offset+Vector2.from_angle(i*TAU/9.)*34.,5)
	for i in 3:
		await process_frame
	check(stacks().size()==4 and stacks().all(func(s):return s.value==45),"36 scattered drops should make four piles")
	check(run.scrap==before,"Distant piles collected early")
	var above = drop(Vector2(-335,25),15,108.)
	var high = drop(Vector2.ZERO,8,108.)
	var pulled = drop(Vector2(205,0),5)
	for i in 16:
		await process_frame
	check(is_instance_valid(high) and is_instance_valid(above) and stacks().size()==6,"Cross-floor collection or stacking")
	check(not is_instance_valid(pulled) and run.scrap==before+5,"Nearby Scrap didn't pull in")
	var markers = scene.get_node("HUD/Minimap").Art.collect(d)
	check(markers.filter(func(m):return m.get("scrap",0)==45 and m.name=="45 Scrap").size()==4,"Wrong map stack values")
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/scrap_stacks.png")
	# Simulate a same-frame pickup, clear, and second cleanup.
	var close = drop(Vector2.ZERO,2)
	close._process(.016)
	check(Pickup.bank(actor)==203 and Pickup.bank(actor)==0,"Incorrect clear payout")
	close._process(.016)
	check(run.scrap==before+210 and d.stations._gain==210,"Duplicate payout or split HUD credit")
	check(stacks().is_empty() and not buff.is_queued_for_deletion(),"Buff affected by clear")
	print("Scrap checks finished with ",failures," failures")
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failures>0))
