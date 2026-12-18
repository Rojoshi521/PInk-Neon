extends SceneTree
## Exercise real route generation and wall-to-pad handoffs in every boss arena.
const DB = preload("res://scripts/map/cell_db.gd")
const PB = preload("res://scripts/map/piece_builder.gd")
var failed := 0
var preview := false
var d
var p
var routes


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		failed += 1
		push_error(message)


func capture(label: String):
	if not preview: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/neon_flow_"+label+".png")


func ride(path: Dictionary, expected: int):
	var before: int = p.flow.points
	var midpoint := false
	check(routes.use(path),"Board "+path.kind)
	for i in 200:
		await physics_frame
		if not p._vaulting: break
		check(p.light_immune(),"Light immunity in transit")
		if preview and p.flow.drive>0. and p.motion.action=="wall" and i>34 and not midpoint:
			midpoint = true
			await capture("wall")
	check(not p._vaulting and p.global_position.distance_to(path.b.pos)<4.,"Exit "+path.kind)
	check(p.flow.points==before+expected,"Score "+path.kind+" from "+str(before)+" to "+str(p.flow.points))
	await physics_frame


func _run():
	preview = "--preview" in OS.get_cmdline_user_args()
	root.get_node("Run").loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.rival_chance = 0.
	d.event_chance = 0.
	if preview:
		for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT: await process_frame
	p = d._player()
	p.invulnerable = 999.
	d._banner_t = 0.
	for enemy in d.alive: enemy.set_physics_process(false)
	routes = d.routes
	if preview:
		p.flow.finish("Dash")
		await capture("start")
		p.flow.reset()
	for i in range(1,5):
		d._attach(PB.from_cell(DB.get_cell("street/0000")),Vector2i(i,0))
	await d._rebake_nav()
	await physics_frame
	var grinds: Array = routes.links.filter(func(path): return path.kind=="Grind")
	print("Street grinds ",grinds.size())
	check(grinds.size()>=2,"Connected street-level grinds")
	if grinds.size()>=2:
		var line: Dictionary = grinds.back()
		d._relocate(line.a.pos,line.a.deck)
		await ride(line,2)
		await ride({"kind":"Grind","a":line.b,"b":line.a},0)
	var original: int = routes.transit.pads.size()
	for id in DB.BossCells.SPECS:
		if preview and id!="prism": continue
		await d._load_arena(DB.BossCells.make(id))
		d.phase = d.Phase.FIGHT
		p.on_round_start()
		await physics_frame
		var pads: Array = routes.arena_links.filter(func(link): return link.kind=="Jump pad")
		print(id," launches ",pads.size())
		check(pads.size()==2,id+" missing arena loop")
		if pads.size()==2:
			var pad: Dictionary = pads[0]
			var walls: Array = routes.arena_links.filter(func(link): return link.kind=="Wall run" and link.b.pos==pad.a.pos)
			if walls:
				var wall: Dictionary = walls.front()
				d._relocate(wall.a.pos,wall.a.deck)
				await ride(wall,2)
				check(routes.choices[routes.selected].kind=="Jump pad",id+" default onward prompt")
				await ride(pad,2)
				check(routes.choices.any(func(l): return l.kind=="Wall run"),id+" launch to wall")
				if id=="prism":
					for k in 25: await process_frame
					await capture("chain")
					# Ride the default prompts for the full chain without
					# teleporting, selecting alternate routes or seeding points.
					for step in 6:
						if routes.choices.is_empty():
							check(false,"Broken arena connection")
							break
						var next: Dictionary = routes.choices[routes.selected]
						check(next.kind==("Wall run" if step%2==0 else "Jump pad"),"Unexpected handoff")
						await ride(next,1 if step==5 else 2)
					check(p.flow.rank==6 and p.flow.drive>7.8,"Full arena loop reaches Overdrive")
					for k in 8: await process_frame
					await capture("drive")
					if routes.choices: await ride(routes.choices[routes.selected],0)
			else: check(false,id+" no inbound wall")
		await d._leave_arena()
		await physics_frame
		check(routes.arena_links.is_empty() and routes.transit.pads.size()==original,id+" arena cleanup")
	level.queue_free()
	for i in 4: await process_frame
	print("Flow route failures ",failed)
	quit(1 if failed else 0)
