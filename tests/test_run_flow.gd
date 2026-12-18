extends SceneTree
# Exercise a real fight, reward inputs, a fatal hit, summary and scene change.
var preview := "--preview" in OS.get_cmdline_user_args()
var errors := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		errors += 1


func _key(code: Key):
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)


func shot(tag: String):
	if preview:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/flow_"+tag+".png")


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0.
	d.rival_chance = 0.
	# Keep short screenshot captures deterministic while testing the menu.
	if preview:
		for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	var p = d._player()
	p.invulnerable = 9999.
	for i in 400:
		if d.phase==d.Phase.FIGHT: break
		await process_frame
	check(d.phase==d.Phase.FIGHT,"No opening fight")
	var fx = d.events
	fx.begin(d,"supply",[])
	fx.tick(1.4)
	p.global_position = fx.point
	fx.stock = [["medical","Trauma kit","Full heal and +10 maximum health for this run.","HEALTH",0,""],
		["chip","Vampire",run.chip_details("vampire",true).desc,"RARE CHIP",0,"vampire"],
		["level","Field tools","Upgrade your equipment to level 2.","EQUIPMENT",0,""]]
	fx.collect()
	for i in 28: await process_frame
	await shot("supply")
	_key(KEY_1)
	check(not paused and run.clinic_health==10,"Number key failed to claim the selected supply")
	await process_frame
	fx.begin(d,"train",[])
	fx.countdown = -1.4
	fx.tick(.05)
	var cargo = get_first_node_in_group("train_cargo")
	check(is_instance_valid(cargo),"No cargo case")
	p.global_position += Vector2(320.,65.)
	for i in 32: await process_frame
	d._banner_t = 0.
	await shot("cargo")
	var before: int = run.scrap
	d.stations.economy = false # Isolate the train payout from ordinary enemy drops.
	for foe in d.alive.duplicate():
		d.on_enemy_down(foe)
		foe.queue_free()
	d.stations.economy = true
	check(run.scrap==before+15,"Cargo not banked exactly once on clear")
	check(d.chest.exit_only,"Missing continue")
	d.chest._near = false
	d.stations.encounter = "beacon"
	_key(KEY_E)
	check(d.phase==d.Phase.CHEST,"Bypassed active encounter")
	d.stations.encounter = ""
	d.chest.process_mode = Node.PROCESS_MODE_DISABLED
	_key(KEY_E)
	check(d.phase==d.Phase.CHEST,"Bypassed hidden district")
	d.chest.process_mode = Node.PROCESS_MODE_INHERIT
	d.chest.lift = p.height+280.
	d.chest.position += Vector2(560,0)
	d.stations.machines.clear()
	_key(KEY_E)
	check(d.phase==d.Phase.PICKING,"E could not rescue a mismatched exit")
	for i in 650:
		await process_frame
		if d.unlocks.visible: d.unlocks._advance()
		elif is_instance_valid(d.picker) and d.picker.get_script()==d.PiecePicker:
			for site in d.picker.sites:
				var card: Dictionary = d.picker.sites[site][0]
				if card.get("kind")!="Sanctuary" and card.get("rarity")!="Epic":
					d.picker.select_site(site)
					d.picker.choose(0)
					break
		elif d.phase==d.Phase.FIGHT: break
	check(run.round_num==2 and d.phase==d.Phase.FIGHT,"Failed to start round 2")
	if not d.alive: quit(1); return
	var foe = d.alive[0]
	level.get_node("LightEffects").enabled = false
	foe.shield = 0.
	var info := {"player":true,"kind":"bullet","weapon":"pistol"}
	var old_hp: float = foe.health
	foe.hit(12.,foe.global_position,Vector2.RIGHT,info)
	check(is_equal_approx(run.damage_total,old_hp-foe.health),"Wrong actual weapon damage")
	var first: float = run.damage_total
	foe.hit(1.,foe.global_position,Vector2.RIGHT,{"kind":"hazard"})
	check(run.damage_total==first,"City hazard credited as weapon")
	var hp_left: float = foe.health
	foe.hit(99999.,foe.global_position,Vector2.RIGHT,{"player":true,"kind":"ability","ability":true,"source":"kinetic_slam"})
	check(is_equal_approx(run.damage_total,first+hp_left),"Overkill was counted")
	check(run.damage_rows.has("WEAPON/pistol") and run.damage_rows.has("ABILITY/kinetic_slam"),"Wrong source")
	run.record_damage(28.,{"player":true,"kind":"turret"})
	run.record_damage(62.,{"player":true,"weapon":"rifle"})
	run.record_damage(13.,{"player":true,"kind":"melee"})
	run.record_damage(20.,{"player":true,"effect":"digital_twin"})
	run.record_damage(9.,{"player":true,"ability":true,"source":"contagion"})
	p.invulnerable = 0.
	p.restart_delay = .05
	p.hit(99999.,p.global_position,Vector2.UP,{"kind":"hazard","source_name":"Test"})
	for i in 140:
		await process_frame
		if d.has_node("RunSummary"): break
	var panel = d.get_node_or_null("RunSummary")
	check(paused and p.dead and panel!=null,"No defeat summary")
	if panel:
		check(panel.rows.size()==7,"Missing damage sources")
		var total: float = run.damage_total
		run.record_damage(10.,info)
		check(run.damage_total==total,"Post-death damage")
		await shot("defeat")
		_key(KEY_ENTER)
		for i in 50:
			await process_frame
			if current_scene and current_scene.scene_file_path=="res://scenes/main_menu.tscn": break
		check(not paused and current_scene and current_scene.scene_file_path=="res://scenes/main_menu.tscn","Did not return to menu")
		check(run.damage_rows.is_empty() and run.damage_total==0.,"Damage carried to new run")
	if current_scene:
		await process_frame
		var empty = load("res://scripts/run/run_summary.gd").new()
		current_scene.add_child(empty)
		await process_frame
		check(empty.rows.is_empty(),"Empty run should have no damage rows")
		empty.free()
		for i in 15: run.record_damage(5.+i,{"player":true,"kind":"test_%d"%i})
		var long_list = load("res://scripts/run/run_summary.gd").new()
		current_scene.add_child(long_list)
		for i in 5: await process_frame
		_key(KEY_PAGEDOWN)
		check(long_list.rows.size()==15 and long_list.scroll.scroll_vertical>0,"Cannot scroll damage table")
		paused = false
		current_scene.queue_free()
	for i in 8: await process_frame
	print("Run flow failures ",errors)
	quit(int(errors>0))
