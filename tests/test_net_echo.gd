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

	run.add_chip("passive_1")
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
		d._banner_t = 0.
		d._relocate(d.arena.global_position+d.CellBuilder.tile_pos(4.4,4.4))
		assert(d.alive.size()==3)
		var e = d.alive[0]
		assert(e.hero==hero and e.sprite.sprite_frames==p.sprite.sprite_frames and not e.sprite.has_meta("echo"))
		assert(e.kit.slots.size()==5)
		assert(e.sprite.material.shader.resource_path=="res://scripts/shaders/net_echo.gdshader")
		assert(e.sprite.material!=p.sprite.material and e.sprite.material!=d.alive[1].sprite.material)
		var phase = e.sprite.material.get_shader_parameter("phase")
		var ammo = p.ammo.duplicate()
		for f in 180:
			await physics_frame
			if f==123: await _snap("net_"+hero)
		assert(e.sprite.material.get_shader_parameter("phase")!=phase)
		assert(e.sprite.material.get_shader_parameter("phase")!=d.alive[1].sprite.material.get_shader_parameter("phase"))
		assert(p.ammo==ammo and p.abilities.charges==charges and (run.trio_kills==10 or hero=="protagonist"))
		assert(e.kit.slots.any(func(s):return s.charges<s.cap))
		if hero=="protagonist":
			assert(d.alive.any(func(n): return n.quick>0 or n.swap_cd>0))
			for echo in d.alive: echo.set_physics_process(false)
			e.global_position = p.global_position+Vector2(220,0)
			p.invulnerable = 0
			var before = p.shield+p.health
			e.launch_shot(p.global_position,30.,{"weapon":"pistol"})
			for f in 10: await physics_frame
			assert(p.shield+p.health<before)
			p.invulnerable = 9999.
			var incoming = load("res://scripts/effects/bullet.gd").new()
			incoming.info = {"player":true,"weapon":"pistol"}
			incoming.height = 100
			incoming.position = e.global_position-Vector2(60,100)
			level.add_child(incoming)
			e.kit.cast("repulsion")
			assert(incoming.is_queued_for_deletion())
			e.kit.cast("hardlight_dome")
			assert(e.kit.defend({"weapon":"rifle"}))
		if hero=="volt":
			e.dash_left = .12
			e.parried = false
			var hp = e.health
			e.hit(50,e.global_position,Vector2.LEFT,{"weapon":"rifle","player":true})
			assert(e.parried and e.health==hp)
		if hero=="swarm":
			assert(e.trio.bees()==2 and e.trio.capacity()==6 and e.trio.launch>0)
		if hero=="hotwire": assert(d.alive.any(func(n): return n.trio.heat>0))
		if hero=="highscore":
			assert(e.trio.energy<100)
			e._go_down()
			assert(not e.dead and e.continued and not run.extra_life_used)
		print(hero," OK")
	var first = d.alive[0]
	for data in p.abilities.AugDB.AUGMENTS+p.abilities.EqDB.EQUIPMENT:
		first.kit.point = p.global_position
		first.kit.cast(data.id)
		first.kit.tick(.1,true)
		await physics_frame
	for i in 65: await physics_frame
	assert(p.abilities.charges==charges)
	print("All echo kits and 48 loadout casts checked")
	level.queue_free()
	await process_frame
	await process_frame
	quit()
