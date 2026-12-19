extends SceneTree
# Repeatable large-city workload. Run with --fixed-fps 60 and compare wall time on the same machine.
func _initialize():
	call_deferred("_run")

func _run():
	seed(4545)
	var run = root.get_node("Run")
	run.new_run("protagonist")
	if "--mastery" in OS.get_cmdline_user_args():
		assert(run.mastery.path.is_empty())
		run.mastery.earn(run.character,43000)
		for slot in run.mastery.TRACKS.size():
			for id in run.mastery.TRACKS[slot]:
				if id<=30: assert(run.mastery.equip(run.character,slot,id))
	run.loadout_done = true
	root.get_node("Settings").loading = true
	# Do not persist benchmark choices to the player's configuration.
	var quality = load("res://scripts/graphics.gd")
	var level := 0 if "--low" in OS.get_cmdline_user_args() else 2
	for key in quality.TITLES:
		quality.set_level(key,level)
	print("Graphics ",quality.LABELS[level])
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.event_chance = 0.
	d.rival_chance = 0.
	for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	d._player().invulnerable = 999.
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	var m = scene.get_node("HUD/Minimap")
	for size in [9,25,50]:
		for i in range(d.order.size()-1,size-1):
			# Prime the preceding batch without advancing gameplay. The last
			# attach then exercises the normal single-cell navigation update.
			if i==size-2:
				d.city_nav.rebuild(scene.get_node("EnemyNavigation"))
			var start := Time.get_ticks_usec()
			var sites: Dictionary = d.layout.site_offers(rng,d.newest,"microchips" if i%3==0 else "")
			var key: Vector2i = sites.keys()[rng.randi_range(0,sites.size()-1)]
			var mid := Time.get_ticks_usec()
			d._attach(sites[key][0],key,i==size-2)
			if i==size-2: print("Cells ",size," offers %.2f ms attach %.2f ms"%[(mid-start)*.001,(Time.get_ticks_usec()-mid)*.001])
		await d._rebake_nav()
		print("Added cell nav CPU ms %.2f, rebuilt %d regions, total %d" % [d.city_nav.last_usec*.001,d.city_nav.last_count,d.city_nav.regions.size()])
		if size==9: d._spawn_wave(["h1","h1","h1","h1","h1","h1","h1","h1","h1","h1","h1","h1"])
		for i in 32: await process_frame
		print("Lights ",get_node_count_in_group("light_fixture")," NPC ",get_node_count_in_group("npc")," floors ",get_node_count_in_group("walkable")," pos ",d._player().global_position," nodes ",get_node_count())
		print("Active cells ",d.life.active.size())
		await bench("play",120)
		if size==50:
			m.set_process(false)
			m.hide()
			await bench("no minimap",75)
			m.show()
			m.set_process(true)
			d.life.set_process(false)
			for b in d.life.blocks.values(): b.hide()
			await bench("no street life",75)
			d.life.set_process(true)
			for b in d.life.blocks.values(): b.show()
			await bench("play again",75)
			if "--impacts" in OS.get_cmdline_user_args():
				await impacts(d)
		paused=true
		await bench("frozen scene",45)
		paused=false
		for method in [scene.get_node("LightEffects")._physics_process,scene.get_node("World")._process,d.terrain._physics_process,d.routes._physics_process,m.refresh]:
			var start := Time.get_ticks_usec()
			for i in 40:
				if method==m.refresh: method.call()
				else: method.call(0.)
			print(method.get_object().get_script().resource_path.get_file()," ms %.3f"%((Time.get_ticks_usec()-start)/40000.))
		var nav_start := Time.get_ticks_usec()
		scene.get_node("EnemyNavigation").rebake()
		print("Full nav CPU ms %.2f"%((Time.get_ticks_usec()-nav_start)*.001))
	scene.queue_free()
	for i in 6: await process_frame
	OS.delay_msec(150)
	quit()


func bench(label,count):
	for i in 8: await process_frame
	var times := []
	for i in count:
		var start := Time.get_ticks_usec()
		await process_frame
		times.append((Time.get_ticks_usec()-start)*.001)
	times.sort()
	print(label," mean %.2f median %.2f p95 %.2f worst %.2f draws %d" % [times.reduce(func(a,b):return a+b)/times.size(),times[count/2],times[floori(count*.95)],times.back(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


# Four hits per frame across twelve fixed targets. Half the volley is out of view.
# Keep AI out of this sample to isolate the combat cost on top of the same 50 cells.
func impacts(d):
	# Keep the simulated time of a barrage equal across builds by default.
	if "--hitstop" not in OS.get_cmdline_user_args(): root.get_node("Settings").hitstop = 0
	var player = d._player()
	var targets := []
	for foe in d.alive:
		foe.set_physics_process(false)
		if targets.size()==12: continue
		var i := targets.size()
		foe.global_position = player.global_position+Vector2.from_angle(i*TAU/6.)*Vector2(1,.55)*(475. if i<6 else 6200.)
		foe.height = player.height
		foe.max_health = 100000.
		foe.health = foe.max_health
		foe.shield = 0.
		targets.append(foe)
	assert(targets.size()==12)
	var times := []
	var peak := 0
	var labels := 0
	var bursts := 0
	var before := get_node_count()
	var hit := {"player":true,"weapon":"rifle","kind":"bullet"}
	for frame in 222:
		var start := Time.get_ticks_usec()
		for j in 4:
			var i := (frame*2+j%2)%6+6*(j/2)
			var foe = targets[i]
			hit.crit = (frame+j)%7==0
			foe.hit(32. if hit.crit else 16.,foe.global_position-Vector2.DOWN*(90.+foe.height),player.global_position.direction_to(foe.global_position),hit)
			foe._update_hit_feedback(1./60.)
		await process_frame
		if frame>=42:
			times.append((Time.get_ticks_usec()-start)*.001)
			peak = maxi(peak,get_node_count()-before)
			if player.get("impacts"):
				labels = maxi(labels,player.impacts.number_count)
				bursts = maxi(bursts,player.impacts.active.size())
	times.sort()
	print("impacts mean %.2f median %.2f p95 %.2f worst %.2f draws %d peak added nodes %d" % [times.reduce(func(a,b):return a+b)/times.size(),times[90],times[171],times.back(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),peak])
	print("Peak labels ",labels,", bursts ",bursts,", hitstop ",root.get_node("Settings").get("hitstop"))
