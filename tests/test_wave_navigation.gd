extends SceneTree
## Original R3 layout. Both streets are level zero with a raised Arcade
## between them. Spawning used to put the entire wave back on the opener.
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func _run():
	seed(1234)
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0
	d.event_chance = 0
	root.add_child(scene)
	current_scene = scene
	scene.hide()
	var p = d._player()
	p.invulnerable = 9999.
	for frame in 1000:
		await physics_frame
		if d.phase==d.Phase.FIGHT:
			break
	check(d.phase==d.Phase.FIGHT and d.history[0].cells[0]=="alley/0330","Missing opener")
	d.phase = d.Phase.STARTING
	for enemy in d.alive:
		enemy.queue_free()
	d.alive.clear()
	d._relocate(Vector2(-717,593))
	var ids := ["landmarks/district3_3333","landmarks/district0_0300","district/0031","street/district2_2322"]
	for i in ids.size():
		var at := Vector2i(-1-i,0)
		d._attach(d.PieceBuilder.from_cell(d.CellDB.get_cell(ids[i])),at)
		await d._rebake_nav()
		var map = d.get_world_2d().navigation_map
		var used := []
		for j in 9:
			var spot = d._spawn_spot(p,map,used)
			check(spot!=null and d.Patrol.block(spot)==at,"Missed expansion "+str(at))
			if spot!=null:
				check(spot.distance_to(p.global_position)>=d.MIN_SPAWN_DISTANCE and d._spacing(spot,used)>=110.,"Unsafe spawn")
				used.append(spot)
		print(at," validated spawn points ",used.size())
		if i==1:
			await _cross_bridge(d,p)
		if i==3:
			d._spawn_wave(["h1","h1","h1","h1"])
			var local = d.alive.filter(func(e):return d.Patrol.block(e.global_position)==at)
			check(d.alive.size()==4 and local.size()==3,"Expected three on the distant expansion plus one closer guard")
			if local:
				_check_recovery(d,local[0])
	scene.queue_free()
	await process_frame
	await process_frame
	print("Wave navigation failures ",failures)
	quit(int(failures>0))


func _check_recovery(d,enemy):
	# Simulate a final guard pinned outside the camera.
	for other in d.alive.duplicate():
		if other!=enemy:
			d.alive.erase(other)
			other.queue_free()
	var start: Vector2 = enemy.global_position
	var hp: float = enemy.health
	d._quiet_time = 6.
	enemy.root_timer = 10.
	for tick in 8:
		d._focus_search(d.alive,true,true)
	check(enemy.global_position==start,"Moved a rooted enemy")
	enemy.root_timer = 0.
	d._focus_search(d.alive,true,true)
	var screen: Vector2 = d.get_canvas_transform()*(enemy.global_position-Vector2.DOWN*(enemy.height+90.))
	check(enemy.global_position!=start and not d.get_viewport_rect().grow(220.).has_point(screen),"Expected offscreen recovery")
	check(enemy.health==hp and d.alive==[enemy],"Recovery changed the wave")


func _cross_bridge(d,p):
	d._spawn_wave(["h1","h1","h1"])
	check(d.alive.size()==3,"Incomplete wave")
	for e in d.alive:
		check(d.Patrol.block(e.global_position)==d.newest,"Wrong spawn cell")
	p.state = "crouch"
	d._focus_search(d.alive,true,true)
	check(d.alive.all(func(e):return not e.patrol.searching),"Stealth exposed")
	p.state = "idle"
	d._focus_search(d.alive)
	check(d.alive.all(func(e):return e.patrol.search_point==p.global_position),"Last three should close immediately")
	d.phase = d.Phase.FIGHT
	d.search_delay = 0.
	var climbed := {}
	var arrived := {}
	var previous := {}
	for frame in 1050:
		await physics_frame
		for e in d.alive:
			if arrived.has(e):
				continue
			check(e.global_position.distance_to(previous.get(e,e.global_position))<60.,"Guard skipped the bridge")
			previous[e] = e.global_position
			if e.height>=161.:
				climbed[e] = true
			if e.height==0. and e.global_position.distance_to(p.global_position)<750.:
				arrived[e] = frame
		if arrived.size()==3:
			break
	print("Reached street at 60 Hz on frames ",arrived.values())
	check(climbed.size()==3 and arrived.size()==3,"Guards failed to traverse the raised Arcade")
	d.phase = d.Phase.STARTING
	for e in d.alive:
		e.queue_free()
	d.alive.clear()
