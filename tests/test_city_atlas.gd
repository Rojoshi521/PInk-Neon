extends SceneTree
const PB = preload("res://scripts/map/piece_builder.gd")
const CB = PB.CellBuilder
const Expand = preload("res://scripts/map/city_expansion.gd")
var failed := 0
var preview := "--preview" in OS.get_cmdline_user_args()


func _initialize():
	call_deferred("_run")


func check(ok: bool,message: String):
	if not ok:
		failed += 1
		push_error(message)


func capture(label: String):
	for i in 3:
		await process_frame
	if preview:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/"+label+".png")


func key(code: int):
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = true
	root.push_input(input,true)
	input.pressed = false
	root.push_input(input,true)


func _run():
	root.get_node("Run").loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0.
	d.district_chance = 0.
	d.secret_chance = 0.
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var p = d._player()
	p.invulnerable = 999
	var m = scene.get_node("HUD/Minimap")
	for enemy in d.alive:
		enemy.set_physics_process(false)
	var dirs := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP,Vector2i(1,1),Vector2i(2,0)]
	for i in dirs.size():
		var at: Vector2i = dirs[i]
		var part := Expand.make(d.layout,at,"Landmark" if i==1 else "Risk and reward",441+i)
		if not part:
			continue
		part.kind = "Landmark" if i==1 else "Standard"
		if i==0:
			part.station = "microchips"
		d._attach(part,at)
	await d._rebake_nav()
	d._banner_t = 0
	d.alive.front().is_elite = true
	d.alive.front().height = 108.
	var warning := Vector2i(3,9)
	d.terrain.put(warning,"oil",d.layout.pieces[Vector2i.DOWN].base_level*CB.Elevation.STEP)
	d.terrain.ignite(warning)
	var pickup = load("res://scripts/run/scrap_pickup.gd").new()
	pickup.position = p.global_position+Vector2(-290,0)
	scene.add_child(pickup)
	var gate = d.districts.offer(d.last_piece,"","growth")
	await capture("navigation_hud")
	check(m.visited.has(Vector2i.ZERO),"Missing initial visit")
	check(m.marks.any(func(a): return a.kind=="loot"),"Missing pickup")
	check(m.marks.any(func(a): return a.kind=="elite"),"Missing elite")
	check(m.marks.any(func(a): return a.kind=="shop"),"Missing shop")
	check(m.marks.any(func(a): return a.kind=="hazard"),"Missing active hazard")
	check(m.marks.any(func(a): return a.get("primary",false)),"No current objective")
	var off: Vector2 = m.edge(m.CENTER,Vector2.RIGHT,m.CLIP.grow(-15))
	check(is_equal_approx(off.x,m.SIZE.x-15.),"Bad indicator edge")
	d.alive.front().steam_hidden = true
	m.refresh()
	check(not m.marks.any(func(a): return a.kind=="elite"),"Steam revealed an enemy")
	d.alive.front().steam_hidden = false
	if gate:
		check(m.marks.any(func(a): return a.kind=="district"),"Missing gate")
	key(KEY_M)
	await capture("expanded_start")
	check(paused and is_instance_valid(m.expanded),"Map failed to pause")
	var atlas = m.expanded
	var cursor := Vector2(551,367)
	var anchor: Vector2 = atlas.inverse(cursor)
	atlas.magnify(1.7,cursor)
	check(anchor.distance_to(atlas.inverse(cursor))<1,"Cursor zoom")
	key(KEY_BRACKETRIGHT)
	check(atlas.floor_id==0,"Next layer")
	atlas.action("-1")
	var start_center: Vector2 = atlas.center
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = atlas.root.position+(atlas.PANEL.position+cursor)*atlas.root.scale
	press.pressed = true
	atlas._input(press)
	var drag := InputEventMouseMotion.new()
	drag.position = press.position+Vector2(88,0)
	atlas._input(drag)
	press.pressed = false
	press.position = drag.position
	atlas._input(press)
	check(atlas.center.x<start_center.x,"Mouse pan")
	atlas.reset_view()
	var target: Dictionary = d.routes.stations.back()
	var pixel: Vector2 = atlas.project(target.pos,target.lift)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = atlas.root.position+(atlas.PANEL.position+pixel)*atlas.root.scale
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	print("Target ",target.pos," h ",target.lift," reachable ",m.reachable," legs ",m.route.legs.size()," pins ",m.pins.size())
	check(m.reachable and m.route.legs.size()>0,"Route to transit station")
	check(atlas.selected==atlas.block_at(target.pos),"Inspection selected wrong block")
	await capture("city_atlas")
	var roof: Dictionary = d.routes.roofs[0]
	check(m.pin(roof,true) and m.pins.size()==2,"Multiple pins")
	atlas.action("Next")
	check(m.reachable and m.pins[0].deck==roof.deck,"Route to elevated deck")
	await capture("atlas_route")
	atlas.action("Remove")
	check(m.pins.size()==1,"Remove pin")
	key(KEY_T)
	check(not m.trail_on,"Trail toggle")
	key(KEY_ESCAPE)
	await capture("atlas_return")
	check(not paused and m.visible and not is_instance_valid(m.expanded),"Map close")
	key(KEY_T)
	key(KEY_BRACKETRIGHT)
	await capture("zoom_trail")
	check(m.factor==2 and m.trail.visible,"Minimap zoom and trail")
	d._relocate(m.pins[0].pos,m.pins[0].deck)
	await capture("atlas_arrival")
	check(m.pins.is_empty(),"Arrival did not resolve waypoint")
	var stop: Dictionary = d.routes.stations.front()
	for station in d.routes.stations:
		station.visited = true
	d._relocate(stop.pos,stop.deck)
	check(m.pin(target) and m.reachable and m.route.legs.any(func(leg): return leg.mode=="Subway"),"Subway shortcut")
	for foe in d.alive:
		foe.queue_free()
	d.alive.clear()
	root.get_node("Run").round_num = 10
	await d._enter_arena("rampage")
	await capture("arena_navigation")
	check(m.pins.is_empty() and m.marks.any(func(a): return a.kind=="boss"),"Arena isolation / boss marker")
	for foe in d.alive:
		foe.queue_free()
	d.alive.clear()
	await d._leave_arena()
	d._round_cleared()
	await capture("chest_navigation")
	check(m.pins.size()==1 and m.marks.any(func(a): return a.kind=="chest"),"Restored city waypoint / chest")
	print("City navigation failures ",failed)
	d._scenes.clear()
	scene.queue_free()
	for i in 6:
		await process_frame
	quit(int(failed>0))
