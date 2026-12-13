extends SceneTree

var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, label: String):
	if not ok:
		failed += 1
		push_error(label)


func _run():
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	root.add_child(level)
	current_scene = level
	while d.phase != d.Phase.FIGHT:
		await physics_frame
	var hero = d._player()
	hero.invulnerable = 999
	var m = d._enemy_scene("lamplighter").instantiate()
	m.position = hero.position + Vector2(165,0)
	m.respawn_time = 0
	level.add_child(m)
	m.player = hero
	m._set_state(m.State.CHASE)
	m.facing = "w"
	m.set_physics_process(false)
	check(m.is_elite and m.health == 240,"Elite stats")
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.1)
		await process_frame
	for arm in 2:
		m._burst_n = arm
		m._shoot()
		check(m.sprite.kick[arm] == 1.,"Recoil")
	var shots = get_nodes_in_group("enemy_bullet")
	check(shots.size() == 14,"Double Exposure")
	for i in shots.size():
		check(shots[i].color == m.lamp_color(i/7),"Shot color")
		shots[i].queue_free()
	m._flood()
	m._update_animation(.3)
	await physics_frame
	for beam in m.lamps:
		check(beam.is_lit() and not beam.is_friendly(),"Active hostile light")
		check(beam.covers(beam.zone_center()) and not beam.covers(beam.zone_center(),90.),"Cone coverage")
		var origin: Vector2 = beam.zone_center()
		m.flood_left -= .75
		await physics_frame
		check(beam.zone_center().distance_to(origin)>30,"Sweep")
		beam.switch_off(1.)
		check(not beam.is_lit(),"Blackout")
	m.flood_left = 0
	m.cast_left = .75
	m._update_animation(.35)
	m._launch()
	var flares := []
	for node in level.get_children():
		if node.get_script() == m.Field:
			flares.append(node)
			check(not node.is_lit(),"Landing warning")
	check(flares.size() == 3,"Three flares")
	for i in 94:
		await physics_frame
	for flare in flares:
		check(flare.is_lit() and flare.is_in_group("light_fixture"),"Flare ignition")
		check(flare.covers(flare.global_position,flare.mount_lift),"Flare zone")
	flares[0].hit(30.,Vector2.ZERO,Vector2.RIGHT,{"player":true})
	check(flares[0].is_queued_for_deletion(),"Shootable flare")
	flares[1]._physics_process(10.)
	check(flares[1].is_queued_for_deletion(),"Expiry")
	m.hit(99999,m.position,Vector2.ZERO)
	await process_frame
	check(m.dead,"Elimination")
	print("Lamplighter failures ",failed)
	quit(1 if failed else 0)
