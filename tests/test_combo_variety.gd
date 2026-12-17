extends SceneTree
const Rules = preload("res://scripts/map/cell_bonuses.gd")
var failures := 0
var preview := "--preview" in OS.get_cmdline_user_args()


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func block(site: Vector2i, location: String) -> Dictionary:
	var part := Rules.Builder.from_cell(Rules.Builder.CellDB.get_cell("street/0000"))
	part.merge({"location":location,"site":site,"seed":17,"rarity":"Common"})
	return part


func recipes():
	for key in Rules.TRIOS:
		var names: Array = Rules.TRIOS[key][1]
		for i in 3:
			var a := block(Vector2i.ZERO,names[i])
			var b := block(Vector2i.RIGHT,names[(i+1)%3])
			var c := block(Vector2i.ONE,names[(i+2)%3])
			var grid := {a.site:a,b.site:b}
			var before := grid.duplicate(true)
			Rules.resolve(grid,c,{})
			check(c.chains.has(key) and grid==before,"Corner or mutated preview "+key)
			Rules.resolve(grid,c,{key:true})
			check(key not in c.unlocks,"Repeated "+key)
			c.site = Vector2i(2,1)
			Rules.resolve(grid,c,{})
			check(key not in c.unlocks,"Diagonal "+key)
			c.site = Vector2i(2,0)
			Rules.resolve({a.site:a,c.site:c},b,{})
			check(key in b.unlocks,"Missing middle "+key)
			c.location = a.location
			Rules.resolve(grid,c,{})
			check(key not in c.unlocks,"Duplicate type "+key)
	for key in Rules.ONCE:
		var names: Array = Rules.PAIRS[key]
		var next := block(Vector2i.RIGHT,names[1])
		Rules.resolve({Vector2i.ZERO:block(Vector2i.ZERO,names[0])},next,{key:true})
		check(key not in next.unlocks,"Repeated "+key)


func variety():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1716548671
	var map := Rules.Layout.new()
	map.place(block(Vector2i.ZERO,"Street"),Vector2i.ZERO)
	var counts := {}
	var active := {}
	for step in 26:
		var sites := map.site_offers(rng,map.pieces.keys().back())
		Rules.Expansion.offer_specials(map,sites,rng,true)
		Rules.deal(map.pieces,sites,active,counts)
		var pick := {}
		for cards in sites.values():
			check(cards.size()==1,"Multiple choices on one site")
			if not pick or (not pick.unlocks and cards[0].unlocks):
				pick = cards[0]
		if not pick:
			break
		for key in pick.unlocks:
			if key in Rules.ONCE or key in Rules.TRIOS:
				active[key] = true
			counts[key] = counts.get(key,0)+1
		for part in Rules.Expansion.blocks(pick):
			map.place(part,part.site)
	print("First-match build, distinct combos ",counts.size()," in 26 choices")
	check(counts.size()>=12,"Repeated combinations dominated")


func _run():
	recipes()
	variety()
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0
	d.event_chance = 0
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await physics_frame
	var actor = d._player()
	actor.invulnerable = 9999.
	run.round_num = 2
	d.phase = d.Phase.PICKING
	for e in d.alive:
		e.queue_free()
	d.alive.clear()
	var at := Vector2i.ZERO
	for name in ["Arcade","Casino"]:
		var p := block(at,name)
		var spots = d.layout.spots_for(p)
		at = spots.front() if at==Vector2i.ZERO else spots.filter(func(s):return s.distance_to(at)==1.).front()
		p.site = at
		Rules.resolve(d.layout.pieces,p,d.city_perks)
		d._attach(p,at)
		d._commit_combos(p)
	await d._rebake_nav()
	var club := block(Vector2i.ZERO,"Nightclub")
	var end = d.layout.spots_for(club).filter(func(s):return s.distance_to(at)==1.).front()
	club.site = end
	Rules.resolve(d.layout.pieces,club,d.city_perks)
	check("vegas" in club.unlocks and "shops" in club.unlocks and "stakes" in club.unlocks,"Neon Vegas overlap")
	d._offer_map(false)
	var picker = d.picker
	var options = picker.sites.values().filter(func(cards): return "vegas" in cards[0].unlocks)
	check(options.size()==1,"Expected one distinct Neon Vegas offer")
	if not options:
		quit(1)
		return
	club = options[0][0]
	picker.select_site(club.site)
	if preview:
		await take("neon_vegas")
		picker.inspect(0)
		await take("neon_vegas_details")
	picker.choose(0)
	for frame in 600:
		await physics_frame
		if d.phase==d.Phase.FIGHT:
			break
	check(d._vegas_chest and d.phase==d.Phase.FIGHT,"Neon Vegas placement")
	var members := 0
	for node in d._world().get_children():
		if node.has_meta("grid") and node.get_meta("grid") in club.chains.vegas:
			members += 1
			check(node.get_node("Rim").accents.has(Color(Rules.TRIOS.vegas[3])),"Missing shared border")
	check(members==3,"Missing district member")
	check(d._challenge_pay(["stakes","wholesale"])==70,"Challenge success")
	d._apply_wave_combos(actor,["wholesale","stakes"])
	d.stations._process(22.)
	check(d._challenge_pay(["wholesale"])==0,"Speed challenge did not time out without a bounty")
	run.hits_taken += 1
	check(d._challenge_pay(["stakes","wholesale"])==0,"Failed challenge paid")
	for e in d.alive.duplicate():
		d.on_enemy_down(e)
		e.queue_free()
	d.chest_opened()
	check(d.picker.gold_id!="" and not d._vegas_chest,"Guaranteed legendary option")
	var scrap: int = run.scrap
	var hp: float = actor.max_health
	d._commit_combos({"unlocks":["fair","wellness","prototype","nightmarket","relief"]})
	check(run.scrap==scrap+45 and is_equal_approx(actor.max_health,hp+12.) and run.equipment_level==2,"Placement payouts")
	check(run.chips.size()==2,"Two rare chip rewards")
	actor.health = 20.
	d.city_perks.merge({"greenbelt":true,"skyline":true,"foundry":true,"stormgrid":true})
	d._apply_wave_combos(actor,["watch","overdrive","express"])
	check(actor.overshield>=50 and actor.health>20.,"Defense bonuses")
	check(actor.buffs.gun==18. and actor.buffs.cooldown==18. and actor.buffs.speed==18. and actor.buffs.light==10.,"Opening buff duration")
	paused = false
	scene.queue_free()
	await process_frame
	await process_frame
	print("Combo variety failures ",failures)
	quit(int(failures>0))


func take(label: String):
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+label+".png")
