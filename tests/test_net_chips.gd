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

	for ids in [["gunsmith","trigger_finger","extended_magazine"],["vitality","regenerator","stem_cells"],["barrier","recharge","cold_storage"],["dash","runner","impact_dash"],["overclock","amplifier","expansion"],["photosynthesis","nightcrawler","darkwalker"]]:
		for n in 4: run.add_chips(ids)
	run.add_chips(["passive_1","double_step","capacitor","glass_cannon","full_circuit","second_skin"])
	run.gold.assign(["corruption_king","bullet_heaven","copy_paste"])
	run._rebuild()
	host.enter({"id":"net","spent":false})
	while d.phase!=d.Phase.FIGHT: await process_frame
	var field = host.field
	var e = d.alive[0]
	assert(d.alive.size()==1 and e.build!=run)
	for echo in d.alive:
		echo.set_physics_process(false)
		assert(echo.build.chips==run.chips and echo.build.gold==run.gold)
		assert(echo.build.capacitor_slots==run.capacitor_slots)
		assert(echo.build._mods==run._mods and echo.build._tiers==run._tiers)
		for c in ["red","green","orange","purple","pink","blue"]:
			assert(echo.build.tier(c)==4,c)
		assert(echo.max_shield()==p.max_shield() and echo.shield==p.max_shield())
		assert(echo.max_dash_charges()==p.max_dash_charges())
		assert(echo.kit.slots[0].cap==p.abilities.max_charges(0))
		assert(echo.build.rate()>1 and echo.build.damage()>1 and echo.build.speed()>1)
	var original_ammo = p.ammo.duplicate()
	var hp = p.health
	var shield = p.shield
	var charges = p.abilities.charges.duplicate()
	var b = e.build
	e.hit(10.,e.global_position,Vector2.RIGHT,{"kind":"melee"})
	assert(b.reactive.size()==1 and e.shield<e.max_shield() and p._reactive_stacks.is_empty())
	var friendly = e.launch_shot(p.global_position,20.,{})
	var enemy = load("res://scripts/effects/bullet.gd").new()
	enemy.info = {"player":true}
	enemy.height = 100
	enemy.position = e.global_position-Vector2(0,100)
	level.add_child(enemy)
	e.restore_shield(50.)
	assert(enemy.is_queued_for_deletion() and not friendly.is_queued_for_deletion())
	b.aegis_charge = 299.
	e.hit(10.,e.global_position,Vector2.RIGHT,{"kind":"melee"})
	assert(b.timers.has("aegis") and e.shield==p.max_shield()*2)
	b.heal(e.max_health)
	assert(b.overheal>0 and b.reserve==1.)
	e.hit(9999.,e.global_position,Vector2.RIGHT,{"kind":"melee"})
	assert(not e.dead and b.timers.has("rebirth"))
	for n in 30: b.on_hit(n%3==0)
	assert(e.onslaught_time==6. and p.onslaught_time==0.)
	b.phantom = 1.
	e._start_dash()
	assert(b.timers.has("phantom") and b.images.size()==1)
	b.light("all")
	assert(b.reserves.total()>0 and p.reserves.total()==0)
	for slot in e.kit.slots:
		if not slot.equip:
			slot.charges = 0
			slot.left = 10.
			b.committed(slot)
	assert(b.timers.has("overdrive") and b.repeats.size()==5)
	assert(p.abilities._activations==0 and p.abilities.charges==charges)
	b.attacks = 4
	var before = field.get_child_count()
	e._shoot()
	assert(field.get_child_count()>=before+12)
	assert(p.health==hp and p.shield==shield and p.abilities.charges==charges)
	assert(b.attacks==5 and p.ammo==original_ammo)
	b.tick(.6)
	assert(b.repeats.is_empty())
	for echo in d.alive: echo.set_physics_process(true)
	for n in 150: await physics_frame
	assert(run.chips==b.chips and run.gold==b.gold and p.abilities.charges==charges)
	print("Deep Net stacked build, all tiers, gold and isolated triggers OK")
	level.queue_free()
	await process_frame
	await process_frame
	quit()
