extends SceneTree
## Drive an overfull mixed wave through the regular city director.
func _initialize():
	call_deferred("_run")


func _run():
	seed(1991)
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var map = load("res://scenes/levels/cell_run.tscn").instantiate()
	var director = map.get_node("CellDirector")
	director.map_seed = 1716548671
	director.rival_chance = 0
	director.event_chance = 0
	root.add_child(map)
	current_scene = map
	var p = director._player()
	p.invulnerable = 9999.
	for tick in 800:
		await physics_frame
		if director.phase==director.Phase.FIGHT: break
	assert(director.phase==director.Phase.FIGHT)
	director.phase = director.Phase.STARTING
	for unit in director.alive: unit.queue_free()
	director.alive.clear()
	await physics_frame
	var nav = map.get_node("EnemyNavigation")
	# No leftover startup floor beneath the city.
	assert(not NavigationServer2D.region_get_bounds(nav.get_rid()).has_area())
	var ids: Array = director.Difficulty.DEBUT.keys()
	director._spawn_wave(ids)
	assert(director.alive.size()==ids.size(),"Incomplete mixed wave")
	for unit in director.alive:
		assert(Geometry2D.is_point_in_polygon(unit.global_position,director._street_outline(Vector2i.ZERO)),"Off-map spawn "+unit.kind)
	director.phase = director.Phase.FIGHT
	director.search_delay = 0.
	var casts := {}
	var summoned := false
	for tick in 800:
		await physics_frame
		if tick==410:
			for unit in director.alive.duplicate():
				if not unit.is_elite and unit.global_position.distance_to(p.global_position)<500.:
					unit.hit(50000.,unit.global_position,Vector2.ZERO)
					break
		for unit in director.alive:
			if unit.turn>0: casts[unit.kind] = true
			if is_instance_valid(unit.moves.servant): summoned = true
		if tick>450 and tick%80==0:
			# Thin out the front line so the next enemies have room to approach.
			for unit in director.alive.duplicate():
				if unit.turn>0 and not unit.is_elite:
					unit.hit(50000.,unit.global_position,Vector2.ZERO)
					break
	print("Mixed city wave ",ids.size()," spawned, ",casts.size()," attacked, summoned ",summoned)
	assert(casts.size()>=12 and summoned)
	for unit in director.alive.duplicate():
		unit.hit(50000.,unit.global_position,Vector2.ZERO)
	for tick in 8: await physics_frame
	assert(director.alive.is_empty() and director.phase!=director.Phase.FIGHT)
	for npc in get_nodes_in_group("npc"): assert(not npc.has_meta("borrowed"))
	print("Mixed wave advanced with no orphaned summons")
	map.queue_free()
	await process_frame
	await process_frame
	quit()
