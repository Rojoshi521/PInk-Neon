extends SceneTree
var run
var lab
var preview := false

func _initialize():
	go.call_deferred()

func ticks(n: int):
	for i in n: await physics_frame

func snap(id: String):
	if is_instance_valid(current_scene.console): current_scene.console.board.queue_redraw()
	await process_frame
	await process_frame
	if not preview: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/training_"+id+".png")

func area(id: int):
	lab.cfg.area = id
	lab.switching = true
	paused = false
	var arena := id in [2,3,4,5,7]
	change_scene_to_file("res://scenes/levels/simulation.tscn" if arena else "res://scenes/levels/training.tscn")
	await scene_changed
	for i in 500:
		if current_scene.ready_to_play: break
		await physics_frame
	assert(current_scene.ready_to_play)
	await ticks(3)
	print("AREA ",id," ready")

func go():
	preview = "--preview" in OS.get_cmdline_user_args()
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.player_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	run = root.get_node("Run")
	lab = run.training
	var skills = run.skills
	var mastery = run.mastery
	run.new_run("volt")
	run.round_num = 17
	var normal_kit = run.augments.duplicate()
	run.chips.append("quickdraw")
	var old = run.chips.duplicate()
	lab.encounter("rampage")
	lab.encounter("prism")
	lab.enter("protagonist")
	lab.encounter("sold_out")
	assert(not lab.eligible_boss("sold_out"))
	lab.cfg.dummies = 3
	lab.cfg.hp = 100
	lab.cfg.shield = 25
	lab.cfg.motion = 1
	await area(0)
	var target = current_scene.get_node("Target1")
	assert(target.health==100 and target.shield==25)
	target.hit(200.,target.position,Vector2.RIGHT,{"player":true,"kind":"bullet"})
	assert(not target.dead and current_scene.get_node("HUD/Breakdown").ttk>=0.)
	await snap("range")
	current_scene.panel()
	var ui = current_scene.console
	assert(paused)
	for i in 10:
		ui.tab(i)
		if i==4: ui.cfg.boss = "rampage"
		if i==5: ui._sample()
		if i==9: ui._save_slot(0)
		await snap("console_"+str(i))
		if i==1:
			for j in range(1,10):
				ui.sub = j
				ui.board.queue_redraw()
				await process_frame
				await process_frame
			ui._toggle_set(run.Sets.ALL[1][1])
			ui.kit.tiers.pink = 4
			ui.kit.gold = ["bullet_heaven"]
			ui.sub = 0
			ui._save_slot(1)
		if i==6:
			ui.sub = 1
			await snap("passives")
			ui.sub = 2
			ui.board.queue_redraw()
			await process_frame
	assert(1 in lab.builds)
	ui._load_slot(1)
	ui.tab(1)
	ui.launch()
	await scene_changed
	await ticks(3)
	assert(run.tier("pink")==4 and run.gold==["bullet_heaven"])
	assert(run.chips.size()==run.Sets.ALL[1][1].size())
	print("All pages, chip set, legendary, tier and build save OK")
	lab.kit = lab.starter("swarm")
	lab.kit.gear = 3
	lab.kit.prestige = run.PrestigeDB.PATHS.swarm[0]
	lab.kit.transcend = true
	lab.kit.skills = ["hive_mind"]
	await area(6)
	assert(run.character=="swarm" and run.transcendent and run.equipment_level==3)
	lab.kit = lab.starter("protagonist")
	lab.cfg = lab.DEFAULTS.duplicate(true)
	for key in lab.ASSISTS: lab.cfg[key] = true
	lab.cfg.count = 100
	lab.cfg.elite = 3
	await area(2)
	var d = current_scene.director
	assert(d.alive.size()==100 and not d.alive[0].can_process())
	assert(Engine.time_scale==.5)
	await snap("sim")
	lab.cfg = lab.DEFAULTS.duplicate(true)
	lab.cfg.course = 2
	await area(3)
	assert(Engine.time_scale==1.)
	d = current_scene.director
	await snap("course")
	print("Course legs ",d.course.legs.size())
	for route in d.course.legs:
		print("Checking ",route.kind," ",d.routes.clear(route.b))
		if not d.routes.close_to(current_scene.player,route.a):
			d._relocate(route.a.pos,route.a.deck)
		assert(d.routes.use(route))
		for k in 220:
			await physics_frame
			if not current_scene.player._vaulting: break
		if current_scene.ended: break
		await ticks(2)
	assert(current_scene.ended and lab.records.has(2) and lab.ghosts[2].size()>5)
	print("Expert course ",lab.records[2]," s")
	if preview: await snap("finish")
	lab.cfg.boss = "rampage"
	lab.cfg.second = "prism"
	lab.cfg.attack = "slam"
	lab.cfg.god = true
	await area(4)
	d = current_scene.director
	assert(d.targets.size()==2 and d.targets[0].get_meta("rehearse")=="slam")
	await ticks(95)
	await snap("boss")
	lab.cfg = lab.DEFAULTS.duplicate(true)
	lab.cfg.behavior = 0
	var tools: Array = lab.TOOLS+d.Tank.TYPES.keys()+lab.HUES
	for i in tools.size(): lab.cfg.placements[Vector2i(1+i%7,1+int(i/7.))] = tools[i]
	await area(5)
	d = current_scene.director
	assert(d.terrain.tiles.size()>=lab.TOOLS.size())
	await snap("terrain")
	lab.cfg = lab.DEFAULTS.duplicate(true)
	lab.cfg.god = true
	lab.cfg.cells = 3
	lab.cfg.mutation = "flood"
	lab.cfg.event = "rain"
	lab.cfg.light = "green"
	await area(7)
	d = current_scene.director
	assert(d.order.size()==3 and d.events.active=="rain")
	await ticks(30)
	await snap("custom")
	lab.start_trial(0)
	await area(0)
	assert(not lab.assisted())
	var shooter = current_scene.player
	shooter.aim_override = current_scene.get_node("Target1").position-Vector2(0,92)
	for i in 20:
		shooter.current_spread = 0.
		shooter.ammo.pistol = shooter.mag_size("pistol")
		shooter.fire(shooter.weapon_stats[shooter.weapon()])
		await ticks(30)
	print("Sharpshooter actual hits ",current_scene.progress," accuracy ",lab.accuracy())
	await process_frame
	assert(current_scene.ended and 0 in lab.awards)
	lab.award(0)
	assert(lab.awards.size()==1)
	await snap("award")
	lab.stop_trial()
	paused = false
	current_scene.free()
	assert(not lab.active and run.skills==skills and run.mastery==mastery and run.round_num==17 and run.character=="volt")
	assert(run.chips==old and run.augments==normal_kit and run.mastery.owns("swarm",38))
	print("All areas, assist reset, challenge award and campaign restoration passed")
	if preview:
		for i in 10: await process_frame
		OS.delay_msec(300)
	await process_frame
	quit()
