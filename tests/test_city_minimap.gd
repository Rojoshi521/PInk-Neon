extends SceneTree
const Clock = preload("res://scripts/run/combat_clock.gd")
const PB = preload("res://scripts/map/piece_builder.gd")
var failed := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, message: String):
	if not ok:
		failed += 1
		push_error(message)

func capture(label: String):
	await process_frame
	await process_frame
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/map_"+label+".png")

func _run():
	root.get_node("MenuAudio").silent_simulation = true
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	for i in range(1, Clock.STAGES.size()):
		var row = Clock.STAGES[i]
		check(Clock.stage(row[0]-1,1) == i-1 and Clock.stage(row[0],1) == i, "Time tier")
		check(Clock.stage(0,row[1]) == i, "Round tier")
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	# This short capture exits before the normal background preload finishes.
	if "--preview" in OS.get_cmdline_user_args():
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	var actor = d._player()
	actor.invulnerable = 999
	var map = level.get_node("HUD/Minimap")
	for frame in 500:
		if d.phase == d.Phase.FIGHT:
			break
		await process_frame
	if "--preview" in OS.get_cmdline_user_args():
		for i in 60:
			await physics_frame
	d._banner_t = 0
	await capture("start")
	check(map.visible and map.blocks.size() == 1, "Initial city")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	map._unhandled_input(key)
	await process_frame
	await process_frame
	check(not map.visible, "Hide map")
	map._unhandled_input(key)
	var cells := {}
	for cell in PB.CellDB.all_cells():
		if cell.has("base_level"):
			cells[str(cell.base_level)+cell.levels] = cell
	d._attach(PB.from_cell(cells["00400"]),Vector2i(1,0))
	d._attach(PB.from_cell(cells["44444"]),Vector2i(2,0))
	var water := Vector2i(17,3)
	for x in range(16,19):
		d.terrain.put(Vector2i(x,3),"water",216.)
	run.combat_seconds = 223
	await capture("heights")
	check(map.blocks.size() == 3 and map.visible, "Expanded city")
	var origin: Vector2 = d.last_piece.global_position
	check(map.project(origin,216).y < map.project(origin).y, "Height projection")
	check(not map._surfaces(map.blocks[1]).is_empty(), "Ramp")
	var screen: Vector2 = map.project(d.terrain.center(water),216.)
	var hit: Dictionary = map.pen.details.at_pixel(screen)
	check(hit.get("name")=="Water" and hit.get("level")==4,"Minimap identifies raised water")
	check(map.pen.details.LEGEND.size()==d.PiecePicker.Inspector.Paint.COLORS.size(),"Terrain tooltip coverage")
	var motion := InputEventMouseMotion.new()
	motion.position = map.global_position+screen
	root.push_input(motion,true)
	await capture("terrain_tip")
	d.terrain.tiles[water].charge = d.terrain.clock+1.
	await capture("current_tip")
	hit = map.pen.details.at_pixel(screen)
	check("Water" in hit.get("name","") and "Live current" in hit.get("name",""),"Hazard retains surface name")
	d.terrain.tiles[water].charge = 0.
	for foe in d.alive:
		foe.queue_free()
	d.alive.clear()
	run.round_num = 10
	await d._enter_arena("rampage")
	d._banner_t = 0
	await capture("boss")
	check(map.blocks.size() == 1 and map.blocks[0] == d.arena, "Arena replaces city")
	for foe in d.alive:
		foe.queue_free()
	d.alive.clear()
	await d._leave_arena()
	d._round_cleared()
	d._banner_t = 0
	var stopped = run.combat_seconds
	await capture("return")
	check(map.blocks.size() == 3 and map.arena_id == 0, "City restored")
	check(stopped == run.combat_seconds and is_instance_valid(d.chest), "Clock stops for chest")
	d.phase = d.Phase.PICKING
	d._offer_map(false)
	var picker = d.picker
	var high := Vector2i(2,0)
	check(picker._blocks[high]==map.blocks[2],"Picker uses the live elevated city")
	check(picker._centers[high].is_equal_approx(picker.project(origin+PB.CellBuilder.tile_pos(3,3),216)),"Picker projects the raised floor")
	for tile in d.terrain.tiles.values():
		var site := Vector2i((Vector2(tile.key)/PB.SIZE).floor())
		check(tile in picker._patches[site],"Map includes live terrain")
	for site in picker.sites:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = true
		mouse.position = picker._centers[site]
		picker._map_input(mouse)
		check(picker.selected==site and paused,"Each projected offer stays clickable")
	await capture("expansion")
	var chosen: Vector2i = picker.selected
	motion = InputEventMouseMotion.new()
	motion.position = picker.project(d.terrain.center(water),216.)
	picker._map_input(motion)
	await capture("expansion_tip")
	hit = picker._pen.details.at_pixel(motion.position)
	check(hit.get("name")=="Water" and hit.get("level")==4,"Picker identifies raised water")
	check(picker.selected==chosen and paused,"Terrain hover never builds or changes site")
	paused = false
	picker.queue_free()
	print("Map and clock: %d failures" % failed)
	# Release the run's static scene cache before the renderer shuts down.
	d._scenes.clear()
	level.queue_free()
	for i in 8:
		await process_frame
	quit(int(failed > 0))
