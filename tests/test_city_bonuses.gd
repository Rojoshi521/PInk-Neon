extends SceneTree

const Rules = preload("res://scripts/map/cell_bonuses.gd")
const Planner = preload("res://scripts/map/terrain_layout.gd")
const Builder = Rules.Builder
var failures := 0
var preview := "--preview" in OS.get_cmdline_user_args()


func _initialize():
	call_deferred("_run")


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func block(at: Vector2i, name: String, id := "street/0000") -> Dictionary:
	var piece := Builder.from_cell(Builder.CellDB.get_cell(id))
	piece.merge({"location":name,"site":at,"seed":17,"rarity":"Common"})
	return piece


func rules():
	var subway := block(Vector2i.RIGHT,"Subway")
	Planner.new().preview(subway,4545)
	var frontage: Array = Builder.resolve_cell(subway,subway.cells[0].id).props
	check(frontage.any(func(pr): return pr[0]=="kit:transit") and not frontage.any(func(pr): return pr[0]=="city:metro"),"Duplicate subway entrance")
	check(subway.has("metro_tile"),"No station reserved in Subway preview")
	if subway.has("metro_tile"):
		var curb: Vector2i = subway.site*Builder.SIZE+subway.metro_tile
		check(not subway.terrain_plan.any(func(t): return t.key==curb),"Terrain covers subway entrance")
		var picture: SubViewport = load("res://scripts/run/piece_picker.gd")._picture(subway)
		var parts := picture.get_child(0).get_child(0).get_children()
		var entrances := parts.filter(func(n): return n.get_script()==preload("res://scripts/map/subway_entrance.gd"))
		check(entrances.size()==1 and entrances[0].position==Builder.CellBuilder.tile_pos(subway.metro_tile.x,subway.metro_tile.y),"Subway preview missing entrance")
		picture.free()
	for key in Rules.PAIRS:
		if key=="shops":
			continue
		for i in 2:
			var names: Array = Rules.PAIRS[key]
			var origin := block(Vector2i.ZERO,names[i])
			var card := block(Vector2i.RIGHT,names[1-i])
			var existing := {Vector2i.ZERO:origin}
			Rules.resolve(existing,card,{})
			check(card.unlocks==[key],"Missing "+key)
			if key in ["pink","power"]:
				var props: Array = Builder.resolve_cell(card,card.cells[0].id).props
				check(props.filter(func(p): return p.back() is Dictionary and p.back().has("hue")).size()==2,"Missing lights")
			if key in ["jackpot","salvage"]:
				Rules.resolve(existing,card,{key:true})
				check(not card.unlocks,"Duplicate permanent perk")
			card.site = Vector2i.ONE
			Rules.resolve(existing,card,{})
			check(not card.unlocks,"Diagonal bonus")
	var cards := {Vector2i.ZERO:block(Vector2i.ZERO,"Market"),Vector2i.RIGHT:block(Vector2i.RIGHT,"Nightclub")}
	var corner := block(Vector2i.ONE,"Arcade")
	Rules.resolve(cards,corner,{})
	check(corner.unlocks.has("shops") and corner.unlocks.has("pink"),"Commercial corner")
	var stations: Array = Builder.resolve_cell(corner,corner.cells[0].id).props.filter(func(p): return Builder.Stations.kind(p[0])!="")
	check(stations.size()==2,"Missing stores")
	cards[Vector2i.ONE] = corner
	var fourth := block(Vector2i.DOWN,"Casino")
	Rules.resolve(cards,fourth,{})
	check(not fourth.unlocks.has("shops") and fourth.unlocks.has("jackpot"),"Fourth store")
	var planner := Planner.new()
	var types := {}
	var tier_counts := {}
	for i in 350:
		var card := block(Vector2i.DOWN,"")
		card.seed = i
		Rules.roll({},card,false)
		Rules.resolve({},card,{})
		types[card.location] = true
		tier_counts[card.rarity] = true
		planner.preview(card,411)
		if card.rarity=="Uncommon":
			check(card.terrain_plan.any(func(t): return t.kind in ["rail","hole"]),"Uncommon traversal")
		if card.rarity=="Rare":
			check(card.terrain_plan.any(func(t): return t.kind=="flux"),"Rare interaction")
	check(types.size()==Rules.LOCATIONS.size()-1 and tier_counts.size()==4,"Standard distribution")
	check(planner.count==0 and planner.next==0,"Preview advanced terrain")


func press(key: Key):
	var input := InputEventKey.new()
	input.keycode = key
	input.physical_keycode = key
	input.pressed = true
	root.push_input(input,true)
	input = input.duplicate()
	input.pressed = false
	root.push_input(input,true)


func take(name: String):
	for i in 36:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+name+".png")


func high_tiers(d, run, p):
	var hp: float = p.max_health
	for step in ["Casino","Landmark","Factory","Risk and reward"]:
		for npc in d.alive.duplicate():
			d.on_enemy_down(npc)
			npc.queue_free()
		d.phase = d.Phase.PICKING
		await d._on_chips_picked([],0)
		var pp = d.picker
		var card := {}
		for at in pp.sites:
			if step in ["Casino","Factory"]:
				card = pp.sites[at].back().duplicate(true)
				card.erase("terrain_plan")
				card.location = step
				card.rarity = "Epic" if step=="Casino" else "Common"
			else:
				if at.distance_squared_to(d.newest)!=1:
					continue
				card = Rules.Expansion.make(d.layout,at,step,114)
				if card:
					Rules.roll(d.layout.pieces,card,false)
			if card:
				break
		check(not card.is_empty(),"No site for "+step)
		if not card:
			return
		Rules.resolve(d.layout.pieces,card,d.city_perks)
		pp.sites[card.site] = [card]
		pp.select_site(card.site)
		pp.choose(0)
		while d.phase!=d.Phase.FIGHT:
			await process_frame
		match step:
			"Casino":
				check(d.events.active=="supply" and d.events.supply_available,"Epic supply event")
			"Landmark":
				check(p.max_health==hp+30 and d.city_perks.has("jackpot"),"Legendary HP and casino pairing")
			"Risk and reward":
				check(d.city_perks.has("salvage"),"Warehouse did not unlock extra Scrap")
				var elites := 0
				for enemy in d.alive:
					if enemy.is_elite:
						elites += 1
				print("Corrupted encounter  ",elites," elites, ",d.alive.size()," total, base roster ",run.wave_roster())
				var base_elites: int = run.wave_roster().filter(func(kind): return kind in d.Difficulty.ENDLESS_ELITES).size()
				check(elites==base_elites+2,"Corrupted danger")
				var start: int = run.scrap
				var expected := 0
				for npc in d.alive.duplicate():
					expected += 8+int(npc.bonus_scrap if npc.get("bonus_scrap")!=null else 0)
					d.on_enemy_down(npc)
					npc.queue_free()
				check(run.scrap==start+expected,"Missing banked warehouse bonus")
				var before: int = run.scrap
				var probe := RandomNumberGenerator.new()
				for i in 100:
					probe.seed = i
					if probe.randf()<.25:
						d.bonus_rng.seed = i
						break
				d.chest_opened()
				check(run.scrap==before+105,"Corrupted payout and jackpot")
				d.picker.queue_free()
				paused = false


func _run():
	rules()
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0
	d.rival_chance = 0
	d.secret_chance = 0
	d.district_chance = 0
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var p = d._player()
	p.invulnerable = 9999.
	for npc in d.alive.duplicate():
		d.on_enemy_down(npc)
		npc.queue_free()
	d.phase = d.Phase.PICKING
	await d._on_chips_picked([],0)
	var pp = d.picker
	var at: Vector2i = pp.selected
	check(pp.sites.values().all(func(cards): return cards.size()==1),"One offer per site")
	check(pp.sites.values().any(func(cards): return cards[0].unlocks.size()>0),"Starting street should offer a combo")
	var plan: Array = pp.choices[0].terrain_plan.duplicate(true)
	pp.select_site(pp.sites.keys().back())
	pp.select_site(at)
	check(pp.choices[0].terrain_plan==plan,"Inspection rerolled terrain")
	if preview:
		await take("city_bonuses")
	press(KEY_I)
	check(pp.detail.visible and paused,"Inspect should pause")
	press(KEY_RIGHT)
	check(pp.detail.visible and pp.selected!=at and pp.choices.size()==1,"Compare sites in detail view")
	press(KEY_LEFT)
	check(pp.selected==at and pp.choices[0].terrain_plan==plan,"Returning to a site keeps its offer")
	press(KEY_1)
	check(pp.detail.index==0 and paused,"Number key should inspect without placing")
	if preview:
		await take("city_detail")
	press(KEY_ESCAPE)
	check(not pp.detail.visible and paused,"Back should keep the map open")
	press(KEY_I)
	press(KEY_1)
	press(KEY_ENTER)
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	for stamp in plan:
		check(d.terrain.tiles[stamp.key].kind==stamp.kind,"Preview mismatch")
	if not preview:
		await high_tiers(d,run,p)
		# A disconnected test strip isolates the service and transit endpoints.
		var names := ["Hospital","Residential","Park","Water","Subway","Subway","Rooftop","Rooftop","Market","Nightclub","Arcade"]
		for i in names.size():
			var id := "street/district2_2222" if names[i]=="Rooftop" else "street/0000"
			var part := block(Vector2i(4+i,4),names[i],id)
			Rules.resolve(d.layout.pieces,part,{})
			d._attach(part,part.site,i==names.size()-1)
		for i in 6:
			await physics_frame
		check(d.routes.subway_blocks.size()==2 and d.routes.subway_blocks.values().all(func(s): return s.visited),"Paired subway discovery")
		var roofs: Array = d.routes.rooftop_blocks.values()
		check(roofs.size()==2 and d.routes.links.any(func(l): return l.kind=="Zip line" and l.a in roofs and l.b in roofs),"Rooftop link")
		check(d.stations.machines.size()>=2,"Live shopping district")
		for key in ["clinic","garden"]:
			var tiles: Array = d.terrain.tiles.values().filter(func(t): return t.kind==key)
			check(tiles.size()==1,"Missing "+key)
			if tiles:
				d._relocate(d.terrain.center(tiles[0].key))
				p.health = 10
				for frame in 12:
					await physics_frame
				check(p.health>10 and p.health<10+p.max_health*.3,"Healing rate "+key)
	print("Cell bonus failures ",failures)
	d._scenes.clear()
	scene.queue_free()
	for i in 6:
		await process_frame
	quit(1 if failures else 0)
