extends SceneTree
const DB = preload("res://scripts/map/cell_db.gd")
const PB = preload("res://scripts/map/piece_builder.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
var failures := 0
var d
var p
var r


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func idle():
	for frame in 210:
		await physics_frame
		if not p._vaulting:
			return
	check(false,"Traversal timeout")


func zip_check(preview: bool):
	var cables: Array = r.links.filter(func(item): return item.kind=="Zip line")
	check(not cables.is_empty(),"Expected a rooftop cable")
	if cables.is_empty(): return
	var rig = r.zip_line
	var docks := {}
	var line: Dictionary = cables[0]
	for item in cables:
		docks[r.point(item.a)] = true
		docks[r.point(item.b)] = true
		if item.a.pos.distance_to(item.b.pos)>line.a.pos.distance_to(line.b.pos):
			line = item
	check(docks.size()==rig.docks.size(),"Shared roof has duplicate masts")
	for pos in docks:
		check(rig.docks.has(pos) and rig.docks[pos].texture==rig.ANCHOR,"Missing mast sprite")
	var a: Vector2 = r.point(line.a)
	var b: Vector2 = r.point(line.b)
	for reverse in [false,true]:
		var start: Dictionary = line.b if reverse else line.a
		var goal: Dictionary = line.a if reverse else line.b
		d._relocate(start.pos,start.deck)
		if not preview and reverse: p.global_position.x += r.MAX_USE-2
		r.scan(p)
		r.selected = r.choices.find_custom(func(item): return item.kind=="Zip line" and item.b==goal)
		check(r.selected>=0,"Missing zip line direction")
		if r.selected<0: return
		if preview:
			for i in 25: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/zip_dock_%d.png"%int(reverse))
		check(r.use(r.choices[r.selected]),"Zip line refused")
		var sampled := false
		for i in 210:
			await process_frame
			if not p._vaulting: break
			if rig.progress<.42 or sampled: continue
			sampled = true
			rig._process(0.)
			var t: float = 1.-rig.progress if reverse else rig.progress
			check(rig.trolley.visible and rig.trolley.texture==rig.CAR,"Missing trolley sprite")
			check(rig.trolley.global_position.distance_to(rig.on_wire(a,b,t))<.1,"Trolley left cable")
			check(absf(p.global_position.x-rig.trolley.global_position.x)<.1,"Detached rider")
			check(rig.rotation_phase>0.,"Rollers stalled")
			if preview:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/results/zip_ride_%d.png"%int(reverse))
		check(sampled,"Ride skipped")
		rig._process(0.)
		check(not rig.trolley.visible and rig.arrival>0.,"Docking did not finish")
		check(p.global_position.distance_to(goal.pos)<5 and p.on_piece==goal.deck and p.collision_mask!=0,"Zip landing")


func _run():
	root.get_node("Run").loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = scene.get_node("CellDirector")
	d.map_seed = 4545
	# Resolve assets synchronously before the short screenshot run exits.
	if "--preview" in OS.get_cmdline_user_args():
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	p = d._player()
	p.invulnerable = 999.
	for n in d.alive:
		n.set_physics_process(false)
	r = d.routes
	var raised: Dictionary = DB.all_cells().filter(func(c): return c.get("levels")=="2222" and not c.has("base_level"))[0]
	for i in range(1,4):
		d._attach(PB.from_cell(raised),Vector2i(i,0))
	var arcade := PB.from_cell(DB.get_cell("landmarks/0000"))
	arcade.kind = "Landmark"
	d._attach(arcade,Vector2i(4,0))
	var factory := PB.from_cell(DB.get_cell("concrete/0000"))
	d._attach(factory,Vector2i(5,0))
	d._attach(PB.from_cell(DB.get_cell("street/0000")),Vector2i(6,0))
	await d._rebake_nav()
	if "--zip" in OS.get_cmdline_user_args():
		d._banner_t = 0.
		scene.get_node("HUD").hide()
		d._ui.hide()
		await zip_check(true)
		for i in 24: await process_frame
		scene.queue_free()
		for i in 3: await process_frame
		print("Zip line failures ",failures)
		quit(1 if failures else 0)
		return
	if "--preview" in OS.get_cmdline_user_args():
		var roof: Dictionary = r.roofs[1]
		d._relocate(roof.pos,roof.deck)
		d._banner_t = 0.
		for frame in 14:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/skyway.png")
		scene.queue_free()
		for i in 8:
			await process_frame
		quit()
		return
	await zip_check(false)
	var used := {}
	for route in r.links:
		if used.has(route.kind):
			continue
		used[route.kind] = true
		d._relocate(route.a.pos,route.a.deck)
		r.scan(p)
		check(r.choices.any(func(item): return item.kind==route.kind),route.kind+" missing prompt")
		check(r.use(route),route.kind+" refused")
		await idle()
		check(p.position.distance_to(route.b.pos)<5 and p.on_piece==route.b.deck and absf(p.height-route.b.lift)<1,route.kind+" landing")
		check(p.collision_mask!=0,route.kind+" collision recovery")
	for kind in ["Grind","Zip line","Jump pad","Wall run","Elevator","Drop"]:
		check(used.has(kind),"Not generated: "+kind)
	print("Routes ",used," stations ",r.stations.size())
	check(r.stations.size()>=2,"Missing stations")
	if r.stations.size()>=2:
		var a: Dictionary = r.stations[0]
		var b: Dictionary = r.stations[1]
		b.visited = false
		d._relocate(a.pos,a.deck)
		r.scan(p)
		check(a.visited and not r.arrive(a,b),"Discovery gate")
		d._relocate(b.pos,b.deck)
		r.scan(p)
		check(b.visited and r.subway(b),"Open subway")
		check(paused,"Subway pause")
		var key := InputEventKey.new()
		key.pressed = true
		key.physical_keycode = KEY_ENTER
		r.travel_menu._input(key)
		check(not paused and p.position.distance_to(a.pos)<1,"Subway arrival")
	var panels := get_nodes_in_group("shortcut_panel")
	check(not panels.is_empty(),"No weak panel")
	if panels:
		var panel = panels.back()
		var at: Vector2 = panel.global_position
		var probe := PhysicsPointQueryParameters2D.new()
		probe.position = at
		probe.collision_mask = 1
		var space = p.get_world_2d().direct_space_state
		check(not space.intersect_point(probe).is_empty(),"Panel had no collision")
		var nav_map: RID = p.get_world_2d().navigation_map
		var before := NavigationServer2D.map_get_iteration_id(nav_map)
		panel.hit(26.,at,Vector2.ZERO,{"player":true})
		for i in 12:
			await physics_frame
		check(space.intersect_point(probe).is_empty(),"Panel still blocks passage")
		check(NavigationServer2D.map_get_iteration_id(nav_map)>before,"Navigation not refreshed")
	var bench: Vector2 = CB.tile_pos(5*7+3,3)
	var across := CB.tile_pos(0,1).normalized()
	d._relocate(bench-across*78)
	Input.action_press("move_left",absf(across.x))
	Input.action_press("move_down",across.y)
	for frame in 35:
		await physics_frame
		if p._vaulting:
			break
	Input.action_release("move_left")
	Input.action_release("move_down")
	check(p._vaulting,"Auto step")
	await idle()
	check((p.position-bench).dot(across)>0,"Step landing")
	d._relocate(bench-across*105)
	check(p._try_vault(across),"Manual vault")
	await idle()
	var drop = r.links.filter(func(item): return item.kind=="Drop")[0]
	d._relocate(drop.a.pos,drop.a.deck)
	var foe = d.alive.front()
	foe.position = drop.b.pos+Vector2(65,0)
	foe.height = drop.b.lift
	var hp: float = foe.health
	check(r.use(drop),"Drop attack launch")
	await idle()
	check(foe.health<hp,"No landing impact")
	# Surround the feet with a pocket too narrow to move one footstep.
	var pocket := CB.tile_pos(37,2)
	var safe := CB.tile_pos(36,2)
	var trap := StaticBody2D.new()
	trap.position = pocket
	scene.add_child(trap)
	for side in [-1,1]:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var wall := CollisionShape2D.new()
			wall.shape = RectangleShape2D.new()
			wall.shape.size = Vector2(6,65) if axis.x else Vector2(125,6)
			wall.position = axis*Vector2(45,25)*side
			trap.add_child(wall)
	await physics_frame
	d._relocate(pocket)
	p._dash_clear = safe
	p._dash_deck = null
	p.dash_timer = .1
	p._check_dash_exit(pocket)
	check(p.position==safe and p.dash_timer==0,"No dash recovery")
	trap.queue_free()
	var world = d._world()
	world.rescan()
	var tall: Node2D
	for block in world.get_children():
		for child in block.get_children():
			for prop in child.get_children():
				if prop.has_meta("wall_run_size"):
					tall = prop
	if tall:
		d._relocate(tall.global_position-Vector2(0,96))
		world._process(.25)
		check(tall.modulate.a<.5,"Building did not fade")
		d._relocate(safe)
		world._process(.25)
		check(tall.modulate.a==1.,"Building did not recover")
	else:
		check(false,"No wall-run building")
	print("Traversal failures ",failures)
	quit(1 if failures else 0)
