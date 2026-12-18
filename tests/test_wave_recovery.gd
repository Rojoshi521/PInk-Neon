extends SceneTree
## Rebuild the street/alley join from the skipped round. Simulate two late
## navigation updates so this also covers the empty-wave recovery branch.
func _initialize():
	call_deferred("_run")

func _run():
	var run = root.get_node("Run")
	run.new_run("swarm")
	run.round_num = 11
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 253 # rooms/0011 in the revised opening pool
	d.rival_chance = 0.0
	d.event_chance = 0.0
	root.add_child(level)
	current_scene = level
	level.hide()
	d._player().invulnerable = 9999.
	for frame in 1000:
		await physics_frame
		if d.phase == d.Phase.FIGHT:
			break
	assert(not d.alive.is_empty() and d.history[0].cells[0] == "rooms/0011")
	for foe in d.alive:
		foe.queue_free()
	d.alive.clear()
	d.phase = d.Phase.STARTING
	# Three-way junctions are no longer eligible openers. Attach the
	# original street as an expansion before testing the delayed bake.
	var street = d.PieceBuilder.from_cell(d.CellDB.get_cell("street/2402"))
	var streets = d.layout.spots_for(street)
	assert(not streets.is_empty())
	d._attach(street,streets.front())
	run.round_num = 12
	var piece = d.PieceBuilder.from_cell(d.CellDB.get_cell("alley/3022"))
	var sites = d.layout.spots_for(piece).filter(func(site):return site.distance_to(d.newest)==1.)
	assert(not sites.is_empty())
	d._attach(piece,sites.front())
	await d._rebake_nav()
	# Leave the real region unavailable through the initial spawn and rebake.
	var nav = level.get_node("EnemyNavigation")
	nav.enabled = false
	for frame in 4:
		await physics_frame
	d._start_round()
	for frame in 1500:
		await physics_frame
		assert(d.phase != d.Phase.CHEST and run.round_num == 12)
		if frame == 435:
			assert(d.phase == d.Phase.STARTING and d.alive.is_empty())
			nav.enabled = true
		if d.phase == d.Phase.FIGHT:
			break
	assert(nav.enabled and d.phase == d.Phase.FIGHT and not d.alive.is_empty())
	var map = level.get_world_2d().navigation_map
	for foe in d.alive:
		assert(d._reachable(map,d._player(),foe.global_position))
	print("Round 12 recovered after delayed navigation with ", d.alive.size(), " reachable enemies")
	var player = d._player()
	var drop = d.Chest.new()
	level.add_child(drop)
	drop._drop = 0.
	drop.lift = player.height + 216.
	drop.global_position = player.global_position + Vector2(300,0)
	drop._process(5.)
	assert(not drop._near and drop.lift != player.height)
	drop.global_position = player.global_position
	drop._process(3.9)
	assert(not drop._near)
	drop._process(.2)
	assert(drop._near and drop.within_reach(player) and not drop._opened)
	print("Chest recovered across levels only after lingering within reach")
	level.queue_free()
	await process_frame
	await process_frame
	quit()
