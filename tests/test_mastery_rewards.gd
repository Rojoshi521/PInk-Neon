extends SceneTree
var run
var m
var preview := false
const CONFIG := "res://tests/results/mastery_rewards.cfg"

func _initialize():
	call_deferred("_run")

func _snap(id: String):
	if not preview: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/mastery_"+id+".png")

func _migration():
	var old := ConfigFile.new()
	old.set_value("swarm","xp",4000)
	old.set_value("swarm","look",[10,7,9])
	old.set_value("volt","xp",28)
	old.set_value("volt","look",[37,1,2])
	old.set_value("hotwire","xp",-222)
	old.set_value("photographer","stats",{"wins":-55,"best":"invalid"})
	assert(old.save(CONFIG)==OK)
	var fresh = m.get_script().new()
	fresh.restore(CONFIG,["swarm"])
	assert(fresh.feat("swarm",2) and not fresh.owns("swarm",36) and not fresh.feat("volt",2))
	assert(fresh.rank("swarm")==10 and fresh.equipped.swarm.slice(0,3)==[10,7,9])
	assert(fresh.equipped.swarm.size()==20 and fresh.worn("swarm",3)==0)
	assert(fresh.equipped.volt.count(0)==20 and fresh.stat("photographer","best")==0)
	assert(fresh.rank("hotwire")==0 and fresh.stat("photographer","wins")==0)
	for i in 30:
		fresh.points.volt = fresh.XP[i+1]-1
		assert(fresh.rank("volt")==i)
		assert(fresh.earn("volt",1) and fresh.rank("volt")==i+1)
	assert(not fresh.owns("volt",34) and not fresh.owns("volt",35) and not fresh.owns("volt",36))
	print("Legacy profile, invalid unlocks and all rank boundaries OK")

func _goals():
	var s = m.session
	var foe := Node.new()
	var p := {"trio":{"pollen":{foe:true}}}
	for hero in m.SIGNATURE:
		run.new_run(hero)
		assert(not m.equip(hero,0,30) and not m.equip(hero,0,37))
		s.killed(foe,{"player":true},p)
		assert(m.stat(hero,"kills")==0)
		s.begin()
		s.begin()
		assert(m.stat(hero,"runs")==1)
		match hero:
			"protagonist":
				s.quick = 2.
				s.step(2.1,0)
				s.killed(foe,{"player":true},p)
				assert(m.stat(hero,"c0")==0)
				s.quick = 2.
				for i in 100: s.killed(foe,{"player":true},p)
				for i in 250: s.progress(hero,1)
				s.boss_damage({"weapon":"rifle","player":true})
				s.boss_damage({"weapon":"pistol","player":true})
				s.boss("rampage")
				assert(not m.owns(hero,33))
				s.begin()
				s.boss_damage({"weapon":"pistol","player":true})
				s.boss("rampage")
			"photographer":
				s.record(0,3)
				s.record(0,2)
				assert(m.stat(hero,"c0")==3)
				s.record(0,5)
				for i in 500: s.dealt(1.5,{"crit":true})
				assert(m.stat(hero,"crits")==500 and m.stat(hero,"damage")==750)
				s.hp_loss = true
				s.boss("prism")
				assert(not m.owns(hero,33))
				s.begin()
				s.boss("prism")
			"volt":
				for i in 100: s.progress(hero,0)
				for i in 15: s.killed(foe,{"player":true,"dash":true},p)
				s.untouched = false
				s.clear_round(false)
				assert(not m.owns(hero,32))
				run.new_run(hero)
				s.begin()
				for i in 10: s.killed(foe,{"player":true,"dash":true},p)
				assert(m.stat(hero,"c2")==15)
				run.round_num += 1
				s.begin()
				for i in 15: s.killed(foe,{"player":true,"source":"phase_dash"},p)
				s.clear_round(false)
			"swarm":
				for i in 500: s.killed(foe,{"player":true},p)
				for i in 50: s.infected(foe)
				assert(m.stat(hero,"c1")==1)
				run.round_num += 1
				s.begin()
				for i in 19:
					var target = Node.new()
					s.infected(target)
					target.free()
				assert(not m.owns(hero,32))
				s.infected(foe)
				for i in 50: s.killed(foe,{"controlled_by":"neural_hijack"},p)
			"hotwire":
				s.step(8.,10)
				s.step(.1,9)
				s.step(7.,10)
				assert(m.stat(hero,"c0")==8)
				s.step(8.,10)
				for i in 100: s.killed(foe,{"player":true,"kind":"collision"},p)
				for i in 50: s.terrain()
			"highscore":
				s.record(0,50)
				s.boss("pinch")
				assert(not m.owns(hero,32))
				run.extra_life_used = true
				s.boss("pinch")
				for i in 100: s.killed(foe,{"player":true,"ricocheted":true},p)
		assert(m.points[hero]==900)
		for i in 3:
			assert(m.owns(hero,31+i))
			m.challenge(hero,i,500)
			assert(m.points[hero]==900)
		assert(not m.owns(hero,35) and not m.legend)
		m.earn(hero,50000)
		assert(m.owns(hero,35) and not m.owns(hero,34))
		run.round_num = 50
		s.begin()
		s.clear_round(true)
		assert(m.owns(hero,34) and not m.complete(hero))
		s.begin()
		s.boss("architect")
		assert(m.owns(hero,36) and m.complete(hero))
		s.active = false
	foe.free()
	assert(m.legend)
	assert(not m.owns("swarm",38))
	for i in 8: run.training.award(i)
	assert(not m.owns("swarm",46))
	for i in 10: run.archives.awards.append(i)
	for hero in m.SIGNATURE:
		for slot in m.TRACKS.size():
			for id in m.TRACKS[slot]:
				assert(m.equip(hero,slot,id))
				assert(m.worn(hero,slot)==id)
		assert(m.equip(hero,0,30))
		assert(m.equip(hero,3,29))
		assert(m.equip(hero,13,30))
		assert(m.equip(hero,10,23))
	m.path = CONFIG
	m.save()
	var fresh = m.get_script().new()
	fresh.restore(CONFIG)
	assert(fresh.legend and fresh.equipped==m.equipped and fresh.history==m.history and fresh.points==m.points)
	m.path = ""
	print("18 challenge gates, streaks, distinct targets, prestige, Neon Legend and 20-slot saves OK")

func _lineup():
	var canvas := Node2D.new()
	root.add_child(canvas)
	var bodies := []
	var layers := []
	var font = load("res://scripts/metro_ui.gd").font()
	canvas.draw.connect(func():
		canvas.draw_rect(Rect2(0,0,1920,1080),Color("110d20"))
		canvas.draw_string(font,Vector2(0,76),"PINK NEON   /   MASTERY 30",HORIZONTAL_ALIGNMENT_CENTER,1920,42,Color("ff438e"))
		for i in 6:
			var h: String = m.SIGNATURE.keys()[i]
			var ink := Color(m.GOLD[h])
			var p := Vector2(341+(i%3)*619,460+int(i/3)*475)
			canvas.draw_rect(Rect2(p-Vector2(297,357),Vector2(594,460)),Color(ink,.042))
			for k in range(10,0,-1): canvas.draw_circle(p-Vector2(0,166),17*k,Color(ink,.012))
			canvas.draw_set_transform(p,0.,Vector2(1,.14))
			canvas.draw_circle(Vector2.ZERO,155,Color(ink,.18))
			canvas.draw_arc(Vector2.ZERO,155,0,TAU,50,ink,6.)
			canvas.draw_set_transform(Vector2.ZERO)
			canvas.draw_string(font,p+Vector2(-297,55),m.SIGNATURE[h].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,594,32,ink)
			canvas.draw_string(font,p+Vector2(-297,87),run.CHARACTERS[h].name.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,594,19,Color.WHITE))
	for i in 6:
		var hero: String = m.SIGNATURE.keys()[i]
		var body := AnimatedSprite2D.new()
		canvas.add_child(body)
		body.sprite_frames = load(run.CHARACTERS[hero].frames)
		body.material = ShaderMaterial.new()
		body.material.shader = load("res://scripts/shaders/rider.gdshader")
		body.offset = Vector2(0,-210)
		body.scale = Vector2.ONE*.66
		body.position = Vector2(341+(i%3)*619,460+int(i/3)*475)
		body.play("idle_s")
		bodies.append(body)
		var look = load("res://scripts/effects/mastery_look.gd").new()
		look.attach(body)
		layers.append(look)
	for suit in [30,36,37]:
		for i in 6:
			var h: String = m.SIGNATURE.keys()[i]
			m.style(bodies[i].material,h,suit)
			layers[i].wear(h,suit,0)
			layers[i].drive(.46,Vector2.DOWN,Vector2.ZERO,0.,false,Vector2.ZERO)
		for f in 6: await process_frame
		await _snap("ultimates" if suit==30 else "compare"+str(suit))
	var cards := Node2D.new()
	var card = load("res://scripts/effects/mastery_card.gd")
	cards.draw.connect(func():
		cards.draw_rect(Rect2(0,0,1920,1080),Color("110d20"))
		for i in 6:
			card.paint(cards,m.SIGNATURE.keys()[i],bodies[i].sprite_frames,Vector2(90+(i%2)*906,190+int(i/2)*250),819.,.2))
	canvas.add_child(cards)
	await _snap("cards")
	canvas.queue_free()
	await process_frame

func _run():
	run = root.get_node("Run")
	m = run.mastery
	assert(m.path.is_empty())
	preview = "--preview" in OS.get_cmdline_user_args()
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.player_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	_migration()
	_goals()
	if preview:
		await _lineup()
		var menu = load("res://scenes/main_menu.tscn").instantiate()
		root.add_child(menu)
		for i in 103: await process_frame
		await _snap("intro")
		for i in 89: await process_frame
		await _snap("legend")
		menu.queue_free()
		await process_frame
	for hero in m.SIGNATURE:
		var locker = load("res://scripts/run/mastery_locker.gd").new()
		locker.hero = hero
		root.add_child(locker)
		for i in range(1,31):
			locker._reward(i)
			assert(locker.slot==m.RANK_SLOT[i] and i in m.TRACKS[locker.slot])
			await process_frame
		for i in 5: await process_frame
		if hero=="swarm":
			await _snap("locker")
			for page in [4,5,2,1]:
				locker._open(page)
				for j in 22: await process_frame
				await _snap(["style","weapon","augment","identity","goals","career"][page])
		locker.queue_free()
		await process_frame
		run.new_run(hero)
		run.loadout_done = true
		var p = load("res://scenes/player.tscn").instantiate()
		root.add_child(p)
		var hud := CanvasLayer.new()
		root.add_child(hud)
		hud.add_child(load("res://scripts/player_hud.gd").new())
		p.global_position = Vector2(920,620)
		await process_frame
		assert(p.regalia.coat==30 and p.regalia.gun==29 and p.regalia.active)
		for id in m.Augments.BY_RIDER[hero]:
			p.impacts.spell(id)
			assert(p.impacts.active.back().reward>=12)
			await process_frame
		p.impacts.reset()
		p.weapon_index = 1
		p.fire(p.weapon_stats[p.weapon()])
		for i in 9: await process_frame
		if hero=="protagonist": await _snap("live")
		hud.queue_free()
		p.queue_free()
		await process_frame
		await process_frame
	print("All six live rigs, 30 rank previews per rider, all augment effects and weapon attacks OK")
	quit()
