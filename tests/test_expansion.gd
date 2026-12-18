extends SceneTree

const Layout = preload("res://scripts/map/map_layout.gd")
const Pieces = preload("res://scripts/map/piece_builder.gd")
const DB = preload("res://scripts/map/cell_db.gd")
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func capture(file: String):
	if DisplayServer.get_name() != "headless":
		for i in 8:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://tests/results/" + file + ".jpg",.97)


func _run():
	root.get_node("MenuAudio").silent_simulation = true
	var layout := Layout.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 725
	layout.place(Pieces.from_cell(DB.get_cell("street/0001")),Vector2i.ZERO)
	var near := Vector2i.ZERO
	for i in 5:
		var branches := layout.site_offers(rng,near)
		if i == 0:
			check(branches.size() == 4,"All four starting locations")
		for at in branches:
			check(branches[at].size()==1,"Expected one fixed cell per open site")
			for card in branches[at]:
				check(card.site == at and layout.can_attach(card,at),"Bad branch")
		near = branches.keys()[i % branches.size()]
		layout.place(branches[near][0],near)
	var picker = load("res://scripts/run/piece_picker.gd").new()
	for at in layout.pieces:
		picker.existing[at] = Pieces.levels(layout.pieces[at])
	picker.sites = layout.site_offers(rng,near,"microchips")
	root.add_child(picker)
	for i in 6:
		await process_frame
	var site: Vector2i = picker.sites.keys().back()
	_click(picker._map_panel,picker._centers[site])
	for i in 52:
		await process_frame
	check(picker.selected == site and picker.choices[0].site == site,"Map click")
	await capture("expand")
	var chosen: Dictionary = picker.choices[0]
	picker.choose(0)
	layout.place(chosen,site)
	check(layout.all_connected(),"Disconnected expansion")
	await process_frame
	var world := Node2D.new()
	root.add_child(world)
	var piece := Pieces.build(chosen,chosen.seed)
	world.add_child(piece)
	var machines := piece.find_children("*","StaticBody2D",true,false).filter(func(n): return n.has_meta("station"))
	check(machines.size() == 1 and machines[0].get_meta("station") == "microchips","Expected one live shop")
	var original := DB.get_cell(chosen.cells[0].id)
	check(original.props[original.station_slot][0].begins_with("kit:"),"Library mutated")
	var view := root.get_visible_rect().size
	world.scale = Vector2.ONE * minf(view.x/1870,view.y/1170)
	world.position = view*.5 - Vector2(0,335)*world.scale
	for at in [Vector2(1,3),Vector2(5,4)]:
		var scrap = load("res://scripts/run/scrap_pickup.gd").new()
		scrap.position = Pieces.CellBuilder.tile_pos(at.x,at.y)
		world.add_child(scrap)
	await capture("salvage")
	world.queue_free()
	await process_frame
	await _check_site_preview()
	if DisplayServer.get_name() == "headless":
		await _test_run()
	print("Expansion checks finished with ",failed," failures")
	quit(1 if failed else 0)


func _check_site_preview():
	var rules = load("res://scripts/map/cell_bonuses.gd")
	var picker = load("res://scripts/run/piece_picker.gd").new()
	var layout := Layout.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 494
	var grid := {Vector2i.ZERO:"Market",Vector2i.UP:"Casino",Vector2i.LEFT:"Street",
		Vector2i.RIGHT:"Factory",Vector2i.DOWN:"Park",Vector2i(1,1):"Hospital"}
	for site in grid:
		var piece := Pieces.from_cell(DB.get_cell("street/0000"))
		piece.location = grid[site]
		layout.place(piece,site)
		picker.existing[site] = Pieces.levels(piece)
	picker.locations = grid
	picker.generator = load("res://scripts/map/terrain_layout.gd").new()
	picker.sites = layout.site_offers(rng,Vector2i.ZERO)
	var star := Vector2i(0,-2)
	picker.sites[star] = [rules.Expansion.make(layout,star,"Landmark",177)]
	for site in picker.sites:
		var card: Dictionary = picker.sites[site][0]
		rules.roll(layout.pieces,card,false)
		if site==Vector2i(2,0):
			card.location = "Warehouse"
		rules.resolve(layout.pieces,card,{})
	root.add_child(picker)
	await process_frame
	var built := []
	picker.picked.connect(func(i): built.append(picker.choices[i].site))
	_click(picker._map_panel,picker._centers[star])
	check(paused and built.is_empty() and picker.selected==star,"Click only previews the selected site")
	var offer: Dictionary = picker.choices[0]
	check(offer.rarity=="Legendary" and "jackpot" in offer.unlocks and "shops" in offer.unlocks,"Legendary with both combos")
	await capture("expansion_rewards")
	var panel = picker._cards[0]
	_click(panel,panel.BUILD.get_center())
	check(built==[star] and not paused,"Build confirms exactly the previewed site")
	await process_frame


func _click(control: Control, point: Vector2):
	var event := InputEventMouseButton.new()
	event.position = control.get_global_transform()*point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


# Skip combat and rewards but use the live director, picker, navigation and hub.
func _test_run():
	var run = root.get_node("Run")
	run.loadout_done = true
	run.augments = ["blink","spectral_pulse","rupture","hardlight_dome"]
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var director = scene.get_node("CellDirector")
	director.map_seed = 4545
	root.add_child(scene)
	current_scene = scene
	var actor = director._player()
	var drop = load("res://scripts/run/scrap_pickup.gd").new()
	drop.player = actor
	drop.lift = 108
	drop.position = actor.position
	scene.add_child(drop)
	var before: int = run.scrap
	drop._process(.01)
	check(run.scrap == before,"Collected through a deck")
	drop.lift = actor.height
	drop._process(.01)
	check(run.scrap == before + 5,"Missed scrap on same floor")
	var seen := []
	var last_round := 0
	var where := Vector2i.ZERO
	for round_number in range(1,10):
		for frame in 600:
			await process_frame
			if director.phase == director.Phase.FIGHT:
				break
		check(director.phase == director.Phase.FIGHT and director.newest == where, "Director placement")
		check(director.layout.all_connected() and director.stations.economy,"Map and economy")
		var built: Dictionary = director.layout.pieces[where]
		if built.has("station"):
			check(round_number - last_round in [2,3] and not seen.has(built.station),"Station cadence")
			last_round = round_number
			seen.append(built.station)
			check(director.stations.machines.back().get_meta("station") == built.station,"Live station registration")
		for npc in director.alive.duplicate():
			director.on_enemy_down(npc)
			npc.queue_free()
		director.phase = director.Phase.PICKING
		await director._on_chips_picked([],0)
		if round_number == 9:
			check(director.arena != null and director.alive[0].boss_id == director.boss_schedule[10],"Round 10 arena")
			break
		var pp = director.picker
		where = pp.sites.keys().back()
		pp.select_site(where)
		pp.choose(0)
	check(seen.size() >= 3 and last_round >= 7,"Missing random stations")
	print("10 rounds, stations ",seen)
