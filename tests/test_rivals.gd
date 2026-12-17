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


func _run():
	run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	run.round_num = 8
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.secret_chance = 0
	d.district_chance = 0
	d.event_chance = 0
	d.rival_chance = 100.
	for round_number in range(1,8):
		assert(d.rivals.roll(round_number,100.)=="")
	assert(d.rivals.roll(8,100.)!="")
	assert(d.rivals.roll(10,100.)=="")
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	p = d._player()
	p.invulnerable = 9999.
	while d.phase!=d.Phase.FIGHT: await process_frame
	var r = d.rivals
	assert(is_instance_valid(r.active) and r.last_hero!="protagonist")
	for round_number in range(9,14):
		assert(r.roll(round_number,100.)=="")
	assert(r.roll(14,0.)=="")
	for i in 50: assert(r.roll(14,100.) not in ["",run.character,r.last_hero])
	for n in 20: await physics_frame
	await _snap("rival_invasion")
	for foe in d.alive.duplicate():
		if foe!=r.active:
			foe.set_physics_process(false)
	r.active._go_down()
	if is_instance_valid(r.active): r.active._go_down()
	assert(not is_instance_valid(r.active))
	d._banner_t = 0.
	for id in r.PROFILES:
		if preview:
			# The gallery reuses the same spot. Wait for deferred drops before hiding them.
			await process_frame
			await process_frame
			for item in get_nodes_in_group("loose_pickup"): item.hide()
		run.character = "volt" if id=="protagonist" else "protagonist"
		r.spawn(d,id)
		var e = r.active
		assert(is_instance_valid(e) and e.hero==id and e.is_elite and e in d.alive)
		assert(e.kit.slots.size()==2 and e.build.has(r.PROFILES[id].chip))
		assert(e.sprite.sprite_frames==load(run.CHARACTERS[id].frames))
		assert(e.build.character==id and not e.build.has("passive_1"))
		assert(e.sprite.material.get_shader_parameter("corruption")==1.)
		for key in r.PROFILES[id].skills: assert(e.build.skill(key))
		e.global_position = p.global_position+Vector2(-265,73)
		e.reset_physics_interpolation()
		assert(r.intro==r.INTRO and e.entrance and not e.sprite.visible and not e.trio.visible)
		assert(e.costume.id==r.Art.HEROES.find(id))
		var position_before: Vector2 = e.global_position
		for frame in 180:
			if r.intro<=0.: break
			assert(r.intro==e.warning and not e.nameplate.visible)
			assert(e.global_position==position_before)
			if preview and frame in [48,116]:
				await _snap(id+"_arrival_"+str(frame))
			await physics_frame
		assert(r.intro==0. and not e.entrance and e.sprite.visible and e.nameplate.visible)
		assert(e.costume.front.visible and e.costume.back.visible)
		assert(e.trio.visible==e.trio.specialized())
		await _snap(id+"_ready")
		e.health = e.max_health*.48
		for i in 72:
			await physics_frame
			if preview and i==16: await _snap(id+"_combat")
		assert(e.enraged)
		e.muzzle_dir = e.global_position.direction_to(p.global_position)
		e._shoot()
		if id=="hotwire": await _snap("rival_hotwire")
		for slot in e.kit.slots:
			e.kit.point = p.global_position
			e.kit.cast(slot.id)
			await physics_frame
		e._go_down()
		if id=="highscore":
			assert(e.continued and not run.extra_life_used)
			e._go_down()
		assert(e.dead and e not in d.alive and r.bounty==r.PROFILES[id].chip)
		print(id," rival OK")
	for foe in d.alive.duplicate(): d.on_enemy_down(foe)
	assert(d.phase==d.Phase.CHEST)
	var prize = r.reward_chip()
	var balance = run.scrap
	d.chest_opened()
	assert(d.picker.salvage==40 and d.picker.choices==[prize])
	for i in 30: await process_frame
	await _snap("rival_bounty")
	d.picker.choose(1)
	assert(run.scrap==balance+40 and not run.has(prize) and d.picker.salvage==0)
	d.picker.queue_free()
	paused = false
	r.bounty = prize
	d.chest_opened()
	d.picker.choose(0)
	assert(run.has(prize) and d.picker.salvage==0 and r.bounty=="")
	r.bounty = prize
	assert(r.reward_chip()!=prize)
	for c in run.ChipDB.CHIPS:
		if c.color=="corrupted": run.add_chip(c.id)
	assert(r.reward_chip()=="")
	d.picker.queue_free()
	paused = false
	balance = run.scrap
	d.chest_opened()
	assert(run.scrap==balance+40 and d.picker.salvage==0 and r.bounty=="")
	print("Rival eligibility, overload, skills, casts, bounty choices and regular chest OK")
	d.picker.queue_free()
	paused = false
	# Let the final death animations and reward sounds finish before shutting down.
	for n in 90: await physics_frame
	level.queue_free()
	await process_frame
	await process_frame
	quit()
