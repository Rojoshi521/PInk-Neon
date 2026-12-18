extends SceneTree
# Repeatable large-city workload. Run with --fixed-fps 60 and compare wall time on the same machine.
func _initialize():
	call_deferred("_run")

func _run():
	seed(4545)
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("Settings").loading = true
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
	var start := Time.get_ticks_usec()
	for i in 24:
		var sites: Dictionary = d.layout.site_offers(rng,d.newest,"microchips" if i%3==0 else "")
		var key: Vector2i = sites.keys()[rng.randi_range(0,sites.size()-1)]
		d._attach(sites[key][0],key,i==23)
	print("Build 24 additions ms ",(Time.get_ticks_usec()-start)*.001)
	await d._rebake_nav()
	d._spawn_wave(["h1","h1","h1","h1","h1","h1","h1","h1","h1","h1","h1","h1"])
	for i in 35: await process_frame
	print("Lights ",get_node_count_in_group("light_fixture")," NPC ",get_node_count_in_group("npc")," floors ",get_node_count_in_group("walkable"))
	var times := []
	for i in 180:
		start = Time.get_ticks_usec()
		await process_frame
		times.append((Time.get_ticks_usec()-start)*.001)
	times.sort()
	print("Frame ms mean %.2f median %.2f p95 %.2f max %.2f" % [times.reduce(func(a,b):return a+b)/times.size(),times[90],times[171],times.back()])
	for method in [scene.get_node("LightEffects")._physics_process,scene.get_node("World")._process,d.terrain._physics_process,d.routes._physics_process]:
		start = Time.get_ticks_usec()
		for i in 100: method.call(0.)
		print(method.get_object().get_script().resource_path.get_file()," ms ",(Time.get_ticks_usec()-start)*.00001)
	scene.queue_free()
	for i in 4: await process_frame
	quit()
