extends SceneTree
const PB = preload("res://scripts/map/piece_builder.gd")
const CB = PB.CellBuilder
var errors := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, msg: String):
	if ok: return
	push_error(msg)
	errors += 1


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT: await process_frame
	for n in d.alive: n.set_physics_process(false)
	var p = d._player()
	p.invulnerable = 999.
	var cross := Vector2i(2,0)
	var cell: Dictionary = CB.CellDB.all_cells().filter(func(c): return c.get("levels")=="2222" and not c.has("base_level"))[0]
	for dir in [Vector2i.LEFT,Vector2i.ZERO,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var piece := PB.from_cell(cell)
		piece.location = "Scrapyard"
		d._attach(piece,cross+dir)
	await d._rebake_nav()
	for tick in 4: await physics_frame
	var walls: Array = d.routes.links.filter(func(link): return link.kind=="Wall run")
	print("Wall runs on six blocks ",walls.size())
	check(walls.size()>=10,"Too few exposed walls")
	for dir in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
		var start: Vector2i = (cross-dir)*PB.SIZE+Vector2i(3,3)
		var end: Vector2i = (cross+dir)*PB.SIZE+Vector2i(3,3)
		var goal := CB.tile_pos(end.x,end.y)
		var direction := CB.tile_pos(dir.x,dir.y)
		d._relocate(CB.tile_pos(start.x,start.y))
		p.dash_charges = 1
		if dir==Vector2i.LEFT: p._start_debuff("slow",20.,.8)
		Input.action_press("move_right" if direction.x>0. else "move_left")
		Input.action_press("move_down" if direction.y>0. else "move_up")
		Input.action_press("sprint")
		Input.action_press("dash")
		var last: Vector2 = p.global_position
		var still := 0
		# 14 tiles at sprint speed, including a full slow-light debuff.
		for frame in 950:
			await physics_frame
			if p.global_position.distance_to(goal)<18.: break
			still = still+1 if last.distance_to(p.global_position)<.25 else 0
			last = p.global_position
			if still > 20:
				print("Stalled ",p.velocity," ",p.state," ",p.get_last_slide_collision())
				break
		for key in ["move_left","move_right","move_up","move_down","sprint","dash"]: Input.action_release(key)
		var pos := CB.tile_of(p.global_position)
		print("Run ",dir," reached ",pos," height ",p.height)
		check(p.global_position.distance_to(goal)<18. and not p.on_piece,"Blocked heading "+str(dir))
		await physics_frame
	print("Street lane failures ",errors)
	scene.queue_free()
	for i in 6: await process_frame
	quit(int(errors>0))
