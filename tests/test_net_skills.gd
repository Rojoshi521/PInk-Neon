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

	var host = d.districts
	for e in d.alive.duplicate():
		d.on_enemy_down(e)
		e.queue_free()

	for hero in run.CHARACTERS:
		run.skills.earned[hero] = 27
		for branch in run.CHARACTERS[hero].passives:
			for i in run.skills.SIZE:
				assert(run.learn(hero,branch,i))
	run.add_chips(["passive_1","passive_2","passive_3"])
	host.enter({"id":"net","spent":false})
	while d.phase!=d.Phase.FIGHT: await process_frame
	var field = host.field
	var charges = p.abilities.charges.duplicate()
	for hero in run.CHARACTERS:
		if hero!="protagonist":
			for echo in d.alive: echo.queue_free()
			d.alive.clear()
			await process_frame
			run.character = hero
			run.trio_kills = 10
			host.spawn()
		assert(d.alive.size()==3)
		var e = d.alive[0]
		var b = e.build
		for echo in d.alive:
			echo.set_physics_process(false)
			assert(echo.build._skill_mods==run._skill_mods)
			assert(echo.trio.build==echo.build)
			assert(echo.build.skills.learned[hero].size()==27)
			for branch in run.CHARACTERS[hero].passives:
				assert(echo.build.passive_value(branch)==run.passive_value(branch))
				for i in run.skills.SIZE: assert(echo.build.skills.owns(hero,branch,i))
		var kills = run.trio_kills
		var before = field.get_child_count()
		e.shield = 0.
		e.global_position = p.global_position+Vector2(220,0)
		e.muzzle_dir = Vector2.LEFT
		match hero:
			"protagonist":
				e.primed = true
				e.quick = 3.
				e._shoot()
				assert(field.get_child_count()==before+3 and not e.primed)
				assert(field.get_child(-1).info.crit)
				e.connected(p,{"weapon":"pistol"},10.)
				e.connected(p,{"weapon":"rifle"},10.)
				assert(e.shield==8. and e.swap_cd==2.)
			"photographer":
				e.still = 1.
				e._shoot()
				assert(field.get_child(-1).info.crit and field.get_child(-1).pierce==1)
				e.ammo[e.gun] = 0
				e.shadow_cd = 4.
				for n in 4: e.connected(p,{"weapon":"rifle","crit":true},10.)
				assert(e.hits==0 and e.ammo[e.gun]==2 and e.shadow_cd==2.)
			"volt":
				assert(e.shadow>0 and e.dueling())
				e.dash_dir = Vector2.LEFT
				e._start_dash()
				e.hit(30.,e.global_position,Vector2.RIGHT,{"weapon":"pistol"})
				assert(e.parried and e.shield==10.)
				assert(field.get_child_count()==before+5)
			"swarm":
				assert(e.trio.bees()==3 and e.trio.block() and e.shield==12.)
				var barrier = e.trio.barrier
				e._start_dash()
				assert(e.trio.barrier==barrier-1.)
				e.trio._sting(0,p)
				assert(field.get_child(-1).pierce==1)
				e.trio.mark(p,10.,{"stinger":true,"kind":"companion"})
				assert(e.trio.pollen[p]==9. and e.shield==13.)
				e.elimination()
				assert(e.trio.barrier==barrier-1.5)
			"hotwire":
				assert(e.trio.heat==4 and e.trio.swings==2)
				e.trio.attack(Vector2.LEFT)
				assert(e.trio.heat==6 and e.trio.swings==0 and e.shield==5.)
				assert(d.alive[1].trio.heat==4)
			"highscore":
				e.trio.combo = 10
				e._shoot()
				assert(field.get_child_count()==before+3)
				e.hit(5.,e.global_position,Vector2.RIGHT,{"kind":"melee"})
				assert(e.trio.combo==5)
				e.dash_charges = 0
				e._go_down()
				assert(e.continued and not run.extra_life_used and not d.alive[1].continued)
				assert(e.invuln==4. and e.shield==30. and e.trio.combo==10)
				assert(e.trio.energy==e.trio.capacity() and e.dash_charges==e.max_dash_charges())
		assert(run.trio_kills==kills and d.alive[1].build.trio_kills==kills)
		assert(p.abilities.charges==charges)
		assert(run.reset_skills(hero)==27)
		assert(b.skills.learned[hero].size()==27 and run.skills.learned[hero].is_empty())
		for i in 30: await physics_frame
		print(hero," skill copy OK")
	print("All 162 nodes and independent echo triggers checked")
	level.queue_free()
	await process_frame
	await process_frame
	quit()
