extends SceneTree

var preview := "--preview" in OS.get_cmdline_user_args()

func _initialize():
	call_deferred("_run")


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 100.
	var fx = d.events
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	var p = d._player()
	p.invulnerable = 9999.
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	assert(fx.active=="")
	for wave in [1,10,20,30]:
		assert(fx.roll(wave,100)=="")
	assert(fx.roll(2,0)=="")
	var counts := {}
	for i in 30000:
		var id = fx.roll(3,30)
		counts[id] = counts.get(id,0)+1
	for id in fx.EVENTS:
		assert(abs(counts[id]-1500)<180)
	print("Event distribution ",counts)
	var incoming: float = p._incoming_mult("bullet")
	var bonus := -1
	for id in ["blackout","lockdown","rush","storm","supply","blood",""]:
		var expected := 0
		for i in 500:
			fx.rng.seed = i
			if fx.roll(2,100.)==id:
				expected=i
				break
		fx.rng.seed = expected
		if id=="":
			d.event_chance = 0.
		for foe in d.alive.duplicate():
			d.on_enemy_down(foe)
			foe.queue_free()
		assert(fx.active=="" and not p.has_meta("blood_moon") and not fx.supply_available)
		assert(d.stations.affected.is_empty())
		if bonus>=0:
			assert(run.scrap==bonus)
			bonus=-1
		d.phase = d.Phase.PICKING
		d._on_chips_picked([],0)
		for frame in 500:
			await process_frame
			if is_instance_valid(d.picker) and d.picker.get_script()==d.PiecePicker:
				# Epic cells force a supply drop even at zero event chance.
				# Keep the event roll under test independent of the card roll.
				for site in d.picker.sites:
					var index: int = d.picker.sites[site].find_custom(func(piece): return piece.get("rarity")!="Epic")
					if index>=0:
						d.picker.select_site(site)
						d.picker.choose(index)
						break
			elif d.phase==d.Phase.FIGHT:
				break
		assert(d.phase==d.Phase.FIGHT and id==fx.active and d.history.back().event==id)
		var size: int = run.wave_roster().size()
		match id:
			"blackout":
				assert(not d.stations.affected.is_empty())
				for lamp in d.stations.affected:
					assert(lamp.is_broken())
				var fresh = d._enemy_scene(run.wave_roster()[0]).instantiate()
				assert(is_equal_approx(d.alive[0].sight_range,fresh.sight_range*.6))
				fresh.free()
			"lockdown":
				assert(d.alive.size()==size+2 and d.stations.nearest()==null)
				var old: int = run.scrap
				d.stations.open(d.last_piece)
				assert(not paused)
				assert(run.scrap==old)
				bonus=old+25
			"rush":
				assert(d.alive.size()>size and d.alive[0].has_meta("rush_hour"))
			"storm":
				d._banner_t = 0.
				fx.tick(3.)
				var remaining: float = fx.countdown
				paused = true
				for i in 5:
					await process_frame
				assert(fx.countdown==remaining)
				paused = false
				var victim = d.alive[0]
				victim.global_position = fx.point
				victim.height = fx.lift
				var hp: float = victim.health
				fx.tick(1.1)
				assert(victim.health<hp and fx.flash>0)
			"supply":
				d._banner_t = 0.
				assert(fx.supply_available and not p.test_move(p.global_transform,fx.point-p.global_position))
				assert(abs(fx.lift-p.height)<40)
			"blood":
				assert(is_equal_approx(p._incoming_mult("bullet"),incoming*1.3))
				p.health = 30.
				p.on_kill(d.alive[0],{"player":true})
				assert(is_equal_approx(p.health,30.+p.max_health*.05))
		if preview and id!="":
			if id=="supply":
				fx.time = 1.
				fx.queue_redraw()
			elif id!="storm":
				d._banner_t = 2.
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/event_"+id+".png")
		if id=="supply":
			var old: int = run.scrap
			p.global_position = fx.point
			p.health = 20.
			fx.tick(1.2)
			fx.tick(.5)
			assert(run.scrap==old+30 and p.health>20 and not fx.supply_available)
		print("Checked round ",run.round_num," / ",id)
	print("City event checks passed")
	quit()
