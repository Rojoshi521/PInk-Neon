extends SceneTree
## Move both the camera and the player through a long street. Check that
## incremental bakes join, survive an arena and preserve remote destruction.
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0.
	d.event_chance = 0.
	root.add_child(scene)
	current_scene = scene
	while d.phase != d.Phase.FIGHT:
		await physics_frame
	var p = d._player()
	var life = d.life
	var nav = d.city_nav
	var map: RID = scene.get_world_2d().navigation_map
	d.phase = d.Phase.STARTING
	p.invulnerable = 999.
	p.set_physics_process(false)
	for enemy in d.alive:
		enemy.queue_free()
	d.alive.clear()
	var first: Vector2 = p.global_position
	var start_view := Rect2(first-Vector2(960,540), Vector2(1920,1080))
	for i in range(1,13):
		d._attach(d.PieceBuilder.from_cell(d.CellDB.get_cell("street/0000")),Vector2i(i,0))
		await d._rebake_nav()
		if i > 6:
			check(nav.last_count < nav.regions.size(), "Expansion rebuilt the whole street")
	var far = life.blocks[d.newest]
	var end: Vector2 = far.global_position + d.CellBuilder.tile_pos(3,3)
	var path := NavigationServer2D.map_get_path(map,first,end,true)
	check(not path.is_empty() and path[-1].distance_to(end)<200., "Navigation seam blocked a long chase")
	print("Path length in points ", path.size(), " across ",nav.regions.size()," regions")
	life.update_active(p,start_view)
	check(not far.get_parent().visible and not life.active.has(d.newest), "Distant street still active")
	life.update_active(p,Rect2(end-start_view.size*.5,start_view.size))
	check(far.get_parent().visible and life.active.has(Vector2i.ZERO),"Detached camera dropped a visible street or the player")
	life.update_active(p,start_view)
	var lamp = null
	for grid in life.blocks:
		if life.active.has(grid):
			continue
		for candidate in life.blocks[grid].lamps:
			if candidate.has_node("Footprint"):
				lamp = candidate
				break
		if lamp: break
	check(lamp != null, "No remote destructible lamp")
	if lamp:
		lamp.switch_off(.04)
		for i in 6: await process_frame
		check(lamp._off_time<=0.,"Remote lamp timer froze")
		lamp.hit(999.,lamp.global_position,Vector2.RIGHT)
		for i in 12: await physics_frame
		check(lamp.destroyed and not lamp.has_node("Footprint"),"Missing offscreen destruction")
		check(nav.dirty.is_empty() and nav.last_count>0 and nav.last_count<nav.regions.size(),"Remote destruction did not rebuild locally")
		d._relocate(lamp.global_position)
		check(lamp.get_parent().is_visible_in_tree() and not lamp.visible, "Returning revived a broken lamp")
	d._relocate(end)
	life.update_active(p,Rect2(end-start_view.size*.5,start_view.size))
	check(not life.active.has(Vector2i.ZERO) and life.active.has(d.newest),"Teleport did not change active cells")
	var snapshots := {}
	for index in nav.regions:
		snapshots[index] = nav.regions[index].navigation_polygon
	await d._load_arena(d.CellDB.BossCells.make("rampage"))
	check(life.active.is_empty() and nav.in_arena,"City remained active in arena")
	await d._leave_arena()
	check(not nav.in_arena and nav.last_count==0, "Arena exit rebaked city geometry")
	for index in snapshots:
		check(nav.regions[index].enabled and nav.regions[index].navigation_polygon==snapshots[index],"Arena replaced cached city mesh")
	check(life.active.has(d.newest),"Return location stayed dormant")
	scene.queue_free()
	for i in 5: await process_frame
	print("City streaming failures ",failures)
	quit(int(failures>0))
