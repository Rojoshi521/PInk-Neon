extends SceneTree
var d
var secrets
var p
var run
var preview := "--preview" in OS.get_cmdline_user_args()

func _initialize():
	call_deferred("_run")


func _snap(id):
	if preview:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/secret_"+id+".png")


func _near(mark):
	p.global_position = mark.global_position
	p.height = mark.lift
	secrets._process(0)
	assert(secrets.near==mark)


func _interact():
	# Follow the prompt when the wave exit and a district door overlap.
	var e
	if d.stations._by_chest():
		e = InputEventKey.new()
		e.physical_keycode = KEY_B
	else:
		e = InputEventAction.new()
		e.action = "interact"
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)


func _run():
	run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.secret_chance = 0
	d.district_chance = 0
	d.event_chance = 0
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	p = d._player()
	p.invulnerable = 9999.
	secrets = d.secrets
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var h = d.districts
	assert(h.offer(d.last_piece,"").is_empty())
	assert(h.offer(d.last_piece,"","zero").is_empty())
	assert(h.offer(d.last_piece,"","meat").is_empty())
	for e in d.alive.duplicate():
		d.on_enemy_down(e)
		e.queue_free()
	var chest = d.chest
	var initial = p.max_health
	var dash = p.max_dash_charges()
	run.add_chip(run.PASSIVE_CHIPS[0])
	for id in ["sakura","growth","net","club","meat","zero","sky"]:
		h.visits = 0
		if id=="meat":
			d.events.active = "gang"
		if id=="zero":
			h.second_boss_down = true
			assert(h.offer(d.last_piece,"","zero").is_empty())
			for c in run.ChipDB.CHIPS.filter(func(c):return c.color=="corrupted").slice(0,3): run.add_chip(c.id)
		var g = h.offer(d.last_piece,d.events.active,id)
		if id=="sky":
			for attempt in 9:
				if not g.is_empty(): break
				var sites = d.layout.site_offers(d.rng,d.newest,"")
				var piece = sites.values()[0][0]
				d._attach(piece,piece.site)
				await d._rebake_nav()
				g = h.offer(d.last_piece,"","sky")
		assert(not g.is_empty(),id)
		var door = g.markers[0]
		assert(door.prop.texture==h.Gate.SHEET)
		assert(door.prop.region_rect==h.Gate.gate_frame(id,g.open))
		assert(door.prop.position.y==-door.lift)
		for m in g.markers.slice(1):
			_near(m)
			if id=="sakura":
				assert("Sakura tree" in secrets.hint())
				assert(m.prop.region_rect==h.Gate.gate_frame("tree",false))
			_interact()
			if id=="sakura":
				m._process(0.)
				assert(m.visible and m.prop.region_rect==h.Gate.gate_frame("tree",true))
				assert(g.open==(g.keys==3))
		if id=="sky":
			assert(door.lift>0)
			p.height = 0.
			p.global_position = door.global_position
			secrets._process(0)
			assert(secrets.near!=door)
		_near(door)
		for i in (3 if id=="net" else int(id=="meat")): _interact()
		d.events.active = ""
		assert(g.open)
		door._process(0.)
		assert(door.prop.region_rect==h.Gate.gate_frame(id,true))
		_interact()
		while d.phase==d.Phase.STARTING: await process_frame
		assert(h.active==id and d.arena and g.spent)
		if id=="net": assert(d.alive.size()==1 and d.alive[0].is_in_group("digital_echo"))
		d._banner_t = 0
		var clock_before = run.combat_seconds
		if preview:
			d._relocate(d.arena.global_position+d.CellBuilder.tile_pos(3,3))
			p.invulnerable = 999.
		for i in 25: await process_frame
		await _snap("district_"+id)
		assert(clock_before==run.combat_seconds)
		if id=="club":
			h.field.elapsed = 16.1
			h.field._process(.1)
		elif id=="sky":
			for i in 4:
				p.global_position = h.field.global_position+h.field.target()
				h.field._process(.016)
		else:
			for i in (3 if id=="meat" else 1):
				assert(not d.alive.is_empty())
				for e in d.alive.duplicate():
					if not e.dead: e._go_down()
				await process_frame
		for i in 480:
			await process_frame
			if is_instance_valid(h.picker): h.picker.choose(0)
			while d.unlocks.visible: d.unlocks.action.pressed.emit()
			if d.phase==d.Phase.CHEST: break
		assert(d.phase==d.Phase.CHEST and not paused and not d.arena and d.chest==chest and run.round_num==1)
		match id:
			"sakura": assert(run.grid_bonus==1 and run.chips.size()==4)
			"net": assert(run.chips.size()==7 and run.copies("passive_1")>=4)
			"growth": assert(p.max_health==roundf(initial*1.25))
			"club": assert(run.upgraded_augments.size()==1)
			"sky": assert(p.max_dash_charges()==dash+1 and run.sky_bonus)
			"meat": assert(run.gold.size()==1 and run.Gold.ITEMS[run.gold[0]][1]=="red")
			"zero": assert(run.gold.size()==2 and run.character in run.ghost_riders and run.skills.available(run.character)==2)
		print(id," OK")
		secrets.rooms.clear()
		await process_frame
		while d.unlocks.visible: d.unlocks.action.pressed.emit()
	h.gates.clear()
	h.visits = 1
	var missed = h.offer(d.last_piece,"","sky")
	assert(not missed.is_empty())
	_near(missed.markers[0])
	_interact()
	while d.phase==d.Phase.STARTING: await process_frame
	assert(h.visits==2 and h.active=="sky")
	run.sky_bonus = false
	h.field.elapsed = 25.
	h.field._process(.01)
	while d.phase==d.Phase.STARTING: await process_frame
	assert(not run.sky_bonus and not d.arena and d.chest==chest)
	assert(h.offer(d.last_piece,"","growth").is_empty())
	assert(run.mastery.stat(run.character,"districts")==7)
	assert(run.mastery.feat(run.character,2) and not run.mastery.owns(run.character,36))
	run.new_run()
	assert(not run.sky_bonus and not run.growth_bonus and not run.grid_bonus and run.discovered_districts.size()==7)
	level.queue_free()
	await process_frame
	await process_frame
	print("All hidden districts passed")
	quit()
