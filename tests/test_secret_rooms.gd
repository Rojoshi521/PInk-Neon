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
	var e := InputEventAction.new()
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
	assert(secrets.rooms.is_empty())
	for id in ["den","arcade","clinic","armory","server","market","cache","roof"]:
		var room: Dictionary = secrets.place(d.last_piece,id)
		if id=="roof":
			for wave in 8:
				if not room.is_empty():
					break
				for foe in d.alive.duplicate():
					d.on_enemy_down(foe)
					foe.queue_free()
				d.phase = d.Phase.PICKING
				d._on_chips_picked([],0)
				for frame in 500:
					await process_frame
					if is_instance_valid(d.picker) and d.picker.get_script()==d.PiecePicker:
						d.picker.select_site(d.picker.sites.keys()[0])
						d.picker.choose(0)
					elif d.phase==d.Phase.FIGHT:
						break
				room = secrets.place(d.last_piece,id)
		assert(not room.is_empty(),id)
		room.bonus = id=="clinic"
		var door = room.markers[0]
		assert(door.prop.texture==secrets.Marker.ENTRANCES)
		assert(door.prop.position.y==-door.lift)
		var initial_region: Rect2 = door.prop.region_rect
		assert(initial_region.size==secrets.Marker.FRAME)
		_near(door)
		assert(door.seen)
		if preview and id=="den":
			d._banner_t=0.
			await _snap("clue")
		if id=="roof":
			assert(door.lift>0)
			p.height = 0.
			secrets._process(0)
			assert(not secrets.near)
			_near(door)
		if id=="den":
			door.hit(30.,p.global_position-Vector2(0,100),Vector2.ZERO,{"player":true})
			assert(room.open)
		if id in ["armory","cache","server","market"]:
			_interact()
			assert(not paused)
			for m in room.markers.slice(1):
				_near(m)
				_interact()
				assert(m.taken)
			if id=="server":
				for lamp in room.lamps:
					lamp.switch_off(10.)
			if id=="market":
				secrets.blackout_pulse(door.global_position,900.,1.)
				secrets._process(.2)
				assert(room.open)
				secrets._process(1.)
				assert(not room.open)
				secrets.blackout = true
			_near(door)
			assert(room.open)
		if id not in ["clinic","roof","arcade"]:
			door._process(0.)
			assert(door.prop.region_rect.position.y==initial_region.position.y+2*initial_region.size.y)
		_interact()
		assert(paused and secrets.interior,id)
		var ui = secrets.interior
		await _snap(id)
		if id=="clinic":
			ui._leave()
			assert(not paused and not room.spent)
			_near(door)
			_interact()
			ui = secrets.interior
		var hp: float = p.max_health
		var scrap: int = run.scrap
		var count: int = run.chips.size()
		var gold: int = run.gold.size()
		ui.choices[0].pressed.emit()
		for frame in 50:
			if not is_instance_valid(ui) or ui.pending<0:
				break
			await process_frame
		match id:
			"den","roof":
				var picker = ui.modal
				assert(picker.choices.size()==3)
				if id=="roof":
					assert(picker.choices.all(func(key): return run.ChipDB.get_chip(key).color=="pink"))
				picker.choose(0)
				if id=="den":
					picker.choose(0)
				if picker._asking_ability:
					picker.choose(0)
				assert(run.chips.size()==count+(2 if id=="den" else 1))
				assert(run.scrap==scrap+(25 if id=="den" else 0))
			"arcade":
				assert(ui.playing)
				await _snap("timing")
				for i in 3:
					ui.clock = PI*.5/(3.5+i*.85)
					ui._stop()
				assert(run.scrap==scrap+30 and run.chips.size()==count+1)
			"clinic","cache":
				if id=="clinic":
					assert(p.max_health==hp+25 and p.health==p.max_health)
				assert(paused and ui.modal.choices.size()==3)
				ui.modal.choose(0)
				assert(run.gold.size()==gold+1)
			"server": assert(run.upgraded_augments.size()==1)
			"armory": assert(run.equipment_level==2)
			"market":
				assert(run.scrap==scrap-8 and run.chips.size()==count+1)
				ui._leave()
		assert(not paused and room.spent and not secrets.interior,id)
		secrets._process(0)
		assert(not secrets.near)
		print(id," OK")
		await process_frame
		# Random reward chips can trigger a synergy announcement between rooms.
		while d.unlocks.visible:
			print("Acknowledging ",d.unlocks.hue," synergy")
			d.unlocks.action.pressed.emit()
	run.new_run()
	assert(run.clinic_health==0 and run.discovered_rooms.size()==8)
	var journal = load("res://scripts/run/mechanics_data.gd").journal_entries()
	assert(journal.all(func(row):return row.found))
	level.queue_free()
	await process_frame
	await process_frame
	print("All secret rooms passed")
	quit()
