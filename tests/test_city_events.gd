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
	for wave in [1,10,20,30,40,50]:
		assert(fx.roll(wave,100)=="")
	assert(fx.roll(2,0)=="")
	var counts := {}
	for i in 30000:
		var id = fx.roll(3,30)
		counts[id] = counts.get(id,0)+1
	for id in fx.EVENTS:
		assert(abs(counts[id]-900)<130)
	print("Event distribution ",counts)
	d.rival_chance = 0.
	for id in ["gridlock","convoy","gang","rain","train","flood","storm","ufo","market","supply"]:
		for foe in d.alive.duplicate():
			d.on_enemy_down(foe)
			foe.queue_free()
		for drop in get_nodes_in_group("loose_pickup"):
			drop.queue_free()
		assert(fx.active=="" and not fx.supply_available)
		if is_instance_valid(d.chest):
			d.chest.queue_free()
			d.chest = null
		await physics_frame
		run.round_num = 3
		for i in 1000:
			fx.rng.seed = i
			if fx.roll(3,100.)==id:
				fx.rng.seed = i
				break
		d._start_round()
		await physics_frame
		assert(d.phase==d.Phase.FIGHT and id==fx.active and d.history.back().event==id)
		if id=="gridlock":
			for i in 100:
				assert(fx.roll(11,100.)!="gridlock")
		d._banner_t = 0.
		print("Checking ",id)
		match id:
			"gridlock":
				var dog = fx.vehicle
				assert(dog.display_name=="Gridlock" and dog.is_elite)
				dog.global_position = p.global_position+Vector2(-340,75)
				dog.left = .03
				for i in 45: await physics_frame
				assert(dog.phase==1 and dog.marks.size()>=1)
				await _shot("red")
				for i in 62: await physics_frame
				assert(dog.phase==2)
				await _shot("amber")
				for i in 61: await physics_frame
				assert(dog.phase in [3,4])
				dog.hit(dog.health+1.,dog.global_position,Vector2.ZERO,{"player":true})
				assert(dog.dead)
				dog.queue_free()
				continue
			"convoy":
				var truck = fx.vehicle
				assert(truck.truck and d.alive.has(truck))
				truck.global_position = p.global_position+Vector2(410,126)
				truck.reset_physics_interpolation()
				for i in 8: await physics_frame
				await _shot("truck")
				truck.age = 15.
				for i in 3: await physics_frame
				assert(not is_instance_valid(truck) and d.phase==d.Phase.FIGHT)
				assert(not fx.claimed and fx.status()=="Truck escaped")
				d._spawn_wave(["convoy"])
				truck = fx.vehicle
				var before: int = run.scrap
				truck.hit(truck.health+1.,truck.global_position,Vector2.ZERO,{"player":true})
				assert(truck.dead and fx.claimed and run.scrap==before+75 and truck.bonus_scrap==0)
				fx.secure_convoy(truck)
				assert(run.scrap==before+75)
				truck.queue_free()
				await process_frame
				assert(fx.status().contains("+75 Scrap banked"))
			"gang":
				var crew = d.alive.filter(func(e):return e.has_meta("gang"))
				assert(crew.size()>=4)
				crew[1].global_position = crew[0].global_position+Vector2(90,0)
				fx.next_target = 0
				fx.tick(.1)
				assert(crew[0].player.get_meta("gang",-1)==1-crew[0].get_meta("gang"))
			"rain":
				p.abilities.cd_left[0] = 8.
				fx.tick(1.)
				assert(p.abilities.cd_left[0]<8.)
			"train","flood":
				var victim = d.alive[0]
				victim.global_position = fx.point
				victim.height = fx.lift
				var before: float = victim.health
				fx.countdown = -.77
				fx.tick(.05)
				if id=="train":
					assert(victim.health<before)
					var scrap: int = run.scrap
					fx.countdown = -1.4
					fx.tick(.05)
					var crate = get_first_node_in_group("train_cargo")
					assert(crate and crate.value==15 and crate.global_position==fx.point)
					assert("gold cargo" in fx.status())
					p.global_position = crate.global_position
					p.height = crate.lift
					crate._process(.85)
					assert(run.scrap==scrap+15 and crate.is_queued_for_deletion())
				else: assert(victim.stagger_timer>0.)
			"storm":
				fx.tick(3.)
				var remaining: float = fx.countdown
				paused = true
				for i in 5: await process_frame
				assert(fx.countdown==remaining)
				paused = false
				var victim = d.alive[0]
				victim.global_position = fx.point
				victim.height = fx.lift
				var hp: float = victim.health
				fx.tick(1.1)
				assert(victim.health<hp and fx.flash>0)
			"ufo":
				p.global_position = fx.point
				fx.tick(3.2)
				assert(fx.claimed)
				await _shot("beam")
				var target = d.alive.filter(func(f):return f.get("is_elite")!=true).front()
				target.global_position = fx.point
				target.height = fx.lift
				fx.tick(2.)
				assert(target.dead)
			"market","supply":
				assert(fx.supply_available and abs(fx.lift-p.height)<40)
				assert(fx.stock.size()==3)
				if id=="supply":
					for foe in d.alive.duplicate():
						d.on_enemy_down(foe)
						foe.queue_free()
					assert(d.phase==d.Phase.CHEST and fx.supply_available)
				fx.tick(1.3)
				await _shot(id+"_drop")
				p.global_position = fx.point
				run.scrap = 200
				assert(fx.can_collect())
				fx.collect()
				assert(paused and is_instance_valid(fx.menu))
				var offers: Array = fx.stock.duplicate(true)
				fx.menu.close()
				await process_frame
				assert(not paused and fx.can_collect() and fx.stock==offers)
				fx.collect()
				for i in 27: await process_frame
				await _shot(id+"_cards")
				var offer := 0
				if fx.stock[0][0]=="gold": offer = 1
				var cost: int = fx.stock[offer][4]
				fx.menu.select(offer)
				assert(not paused and not fx.supply_available)
				if id=="market": assert(run.scrap==200-cost)
				await process_frame
				while d.unlocks.visible: d.unlocks._advance()
		await _shot(id)
	# Exercise the odd-round exit, map placement and the next event roll.
	assert(d.phase==d.Phase.CHEST)
	d.event_chance = 0.
	d.chest_opened()
	assert(not d.picker)
	for i in 550:
		await process_frame
		if d.unlocks.visible:
			d.unlocks._advance()
		elif is_instance_valid(d.picker) and d.picker.get_script()==d.PiecePicker:
			for site in d.picker.sites:
				var index: int = d.picker.sites[site].find_custom(func(piece): return piece.get("rarity")!="Epic" and piece.get("kind")!="Sanctuary")
				if index>=0:
					d.picker.select_site(site)
					d.picker.choose(index)
					break
		elif d.phase==d.Phase.FIGHT:
			break
	print("Next wave ",run.round_num," phase ",d.phase," event ",fx.active," picker ",d.picker," paused ",paused)
	assert(d.phase==d.Phase.FIGHT and fx.active=="" and run.round_num==4)
	print("City event checks passed")
	quit()


func _shot(id: String):
	if preview:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/event_"+id+".png")
