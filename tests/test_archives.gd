extends SceneTree
var run
var db
var preview := false

func _initialize():
	call_deferred("_go")

func frames(n := 3):
	for i in n: await process_frame

func snap(name: String):
	await frames()
	if not preview: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/archives_"+name+".png")

func _key(code: int):
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev,true)
	ev = ev.duplicate()
	ev.pressed = false
	root.push_input(ev,true)

func click(panel,point: Vector2):
	var m := InputEventMouseButton.new()
	m.position = panel.board.get_global_transform_with_canvas()*point
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	root.push_input(m,true)
	m = m.duplicate()
	m.pressed = false
	root.push_input(m,true)
	await frames()

func _go():
	preview = "--preview" in OS.get_cmdline_user_args()
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.run_volume = 0
	settings.city_volume = 0
	settings.enemy_volume = 0
	settings.boss_volume = 0
	settings.player_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	run = root.get_node("Run")
	db = run.archives
	var folder := "res://tests/results/archive_test_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	db.restore(folder)
	assert(db.entries.is_empty())
	run.new_run("protagonist")
	run.augments = ["bullet_storm","adrenal_surge","mirror_field","repulsion"]
	run.loadout_done = true
	run.equipment = "sentry_turret"
	run.add_chips(run.Sets.ALL[1][1])
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0.
	d.event_chance = 0.
	# This test changes scenes before the background roster normally finishes loading.
	for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT: await process_frame
	var player = d._player()
	player.invulnerable = 999.
	assert(db.live and db.live.points.size()==1)
	run.scrap += 220
	run.scrap -= 70
	assert(db.live.values.scrap==220)
	var rng := RandomNumberGenerator.new()
	rng.seed = 854
	for i in range(2,13):
		run.round_num = i
		var sites: Dictionary = d.layout.site_offers(rng,d.newest)
		var key: Vector2i = sites.keys()[rng.randi_range(0,sites.size()-1)]
		var piece = sites[key][0]
		if i==3:
			piece.mutation = "flood"
			piece.site = key
		if i==5: piece.rarity = "Legendary"
		if i==8: piece.unlocks = ["solvent"]
		d._attach(piece,key,i==12)
		db.live.cleared()
		db.live.wave()
		d.history.append({"round":i,"event":"storm" if i==4 else "","spot":key})
		db.live.advance(25.)
		run.record_damage(40.*i,{"player":true,"weapon":"pistol"})
	await frames()
	var actor = d.alive.front()
	var info := {"weapon":"pistol","kind":"bullet","player":true,"crit":true}
	db.live.shot(info)
	actor.hit(15.,actor.global_position,Vector2.LEFT,info)
	db.live.contact(info)
	assert(db.live.values.connected==1)
	run.record_damage(310.,{"player":true,"kind":"ability","source":"bullet_storm","ability":true})
	run.record_damage(90.,{"player":true,"environment":true,"kind":"barrel"})
	player.flow.finish("Dash")
	player.flow.finish("Grind")
	player.invulnerable = 0.
	player.hit(10000.,player.global_position,Vector2.ZERO,{"attacker":actor,"kind":"melee"})
	assert(player.dead)
	d.finish_defeat()
	assert(not db.live and db.entries.size()==1)
	var original: Dictionary = db.fetch(1)
	assert(original.outcome=="Lost" and original.cause!="" and original.city.blocks.size()==12)
	assert(original.points.size()==12 and original.damage==run.damage_total and original.flow>=1)
	assert(original.taken>0 and original.connected==1 and original.scrap==220)
	assert(db.discovered.sets.has(1) and db.discovered.combos.has("solvent") and db.discovered.mutations.has("flood"))
	db.rename_build(1,"Street Catalyst")
	db.favorite(1)
	var fresh = db.get_script().new()
	fresh.restore(folder)
	assert(fresh.entries[0].star and fresh.entries[0].title=="Street Catalyst")
	assert(fresh.fetch(1).city.blocks.size()==12 and fresh.riders.protagonist.runs==1)
	print("Live campaign, damage, map, profile save and restore passed")
	paused = false
	current_scene.free()
	# Synthetic archive entries exercise the lifetime gates without a campaign grind.
	var sandbox = db.get_script().new()
	for i in range(1,104):
		var test: Dictionary = original.duplicate(true)
		test.outcome = "Won"
		test.hero = run.CHARACTERS.keys()[i%6]
		test.cause = ""
		test.scrap = 10000
		test.kills = 1000
		test.fastest = 1500.
		test.round = 50
		for key in db.Diff.BOSS_POOL: test.discovered.bosses[key] = true
		for key in db.Bonuses.PAIRS.keys()+db.Bonuses.TRIOS.keys(): test.discovered.combos[key] = true
		for key in db.Mutations.DATA: test.discovered.mutations[key] = true
		for key in db.Mutations.LINKS: test.discovered.links[key] = true
		for key in run.Sets.ALL: test.discovered.sets[key] = true
		sandbox.commit(test)
		if i==1: sandbox.favorite(1)
	assert(sandbox.entries.size()==101 and sandbox.entries.back().id==1)
	assert(sandbox.lifetime.runs==103 and sandbox.awards.size()==10)
	sandbox.favorite(1)
	assert(sandbox.entries.size()==100 and sandbox.fetch(1).is_empty())
	print("Retention, favorite and all ten achievements passed")
	for i in 5:
		var sample: Dictionary = original.duplicate(true)
		sample.outcome = "Won" if i==1 else "Abandoned" if i==3 else "Lost"
		sample.hero = run.CHARACTERS.keys()[i+1]
		sample.damage += 2200*i
		sample.round += i*3
		sample.kills = i*98+53
		sample.seconds += i*90
		sample.bosses = i
		sample.foes.rampage = {"group":"Boss","name":"Rampage","kills":1,"seen":1,"time":39.,"best":39.,"deaths":0,"damage":18.,"flawless":0}
		db.commit(sample)
	run.training.encounter("rampage")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await frames(59)
	await snap("menu")
	_key(KEY_H)
	await frames()
	var ui = current_scene.get_child(-1)
	assert(ui.get("db")==db)
	await click(ui,Vector2(266,759))
	assert(ui.current.id==1)
	ui._open(1)
	ui._edit()
	ui.editor.text_submitted.emit("Night shift")
	assert(ui.current.title=="Night shift")
	await frames()
	for i in 8:
		ui._open(i)
		if i==4: ui._section(4)
		await snap(str(i))
		if i==1:
			ui._section(1)
			ui.board.queue_redraw()
			await snap("sets")
			ui._section(2)
			ui.board.queue_redraw()
			await frames()
		if i==5:
			await click(ui,Vector2(365,871))
			assert(ui.at>1 and ui.at<12)
		if i==6:
			await click(ui,Vector2(556,248))
			await snap("awards")
	ui._open(1)
	await frames()
	await click(ui,Vector2(1551,238))
	if not current_scene or not current_scene.has_node("Dummy"): await scene_changed
	await frames()
	assert(run.training.active and run.chip_set(1) and not db.live)
	assert(run.character=="protagonist" and run.equipment==original.build.equipment)
	current_scene.free()
	assert(not run.training.active and db.entries.size()==6)
	print("All eight screens, timeline, and training handoff passed")
	db.awards = sandbox.awards.duplicate()
	db.last_awards.clear()
	db.save()
	var verify = db.get_script().new()
	verify.restore(folder)
	assert(verify.awards==db.awards)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene.roster.focus_seat("protagonist",true)
	current_scene._locker()
	await frames()
	var locker = current_scene.get_child(-1)
	for i in db.GOALS.size():
		var slot: int = db.GOALS[i][4]
		for panel in locker.GROUPS.size():
			if slot in locker.GROUPS[panel]: locker._open(panel)
		locker._tab(slot)
		locker._select(db.FIRST+i)
		locker._equip()
		assert(run.mastery.worn("protagonist",slot)==db.FIRST+i)
		await frames(8)
		if i in [7,9]: await snap("reward"+str(i))
	locker._close()
	run.mastery.path = folder+"/mastery.cfg"
	run.mastery.dirty = true
	run.mastery.save()
	var profile = run.mastery.get_script().new()
	profile.restore(run.mastery.path)
	assert(profile.worn("protagonist",13)==55 and profile.worn("protagonist",0)==53)
	await frames()
	current_scene.free()
	run.new_run("volt")
	run.loadout_done = true
	level = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = level.get_node("CellDirector")
	d.map_seed = 1716548671
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT: await process_frame
	await frames(3)
	_key(KEY_ESCAPE)
	await frames()
	assert(paused and current_scene.has_node("PauseMenu"))
	current_scene.get_node("PauseMenu").buttons[3].pressed.emit()
	await scene_changed
	assert(not db.live and db.entries.size()==7 and db.entries[0].outcome=="Abandoned")
	print("All rewards equipped, checked persistence and recorded abandonment")
	current_scene.free()
	await frames()
	quit()
