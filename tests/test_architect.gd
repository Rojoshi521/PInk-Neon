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


func _near(mark):
	p.global_position = mark.global_position
	p.height = mark.lift
	secrets._process(0)
	assert(secrets.near==mark)


func _interact():
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)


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
	host.enter({"id":"zero","spent":false})
	while d.phase!=d.Phase.FIGHT: await process_frame
	var b = d.alive[0]
	assert(b.boss_id=="architect" and b.sprite.parts.size()==14)
	for part in b.sprite.parts.values():
		assert(part.texture==b.sprite.ATLAS and part.region_enabled)
		assert(Rect2(Vector2.ZERO,part.texture.get_size()).encloses(part.region_rect))
	for i in 76: await physics_frame
	assert(b.action=="arrival" and b.sprite.open>0. and b.sprite.open<1.)
	assert(host.field.overlay.get_shader_parameter("clock_extent").x>0.)
	await _snap("architect_arrival")
	d._relocate(d.arena.global_position+d.CellBuilder.tile_pos(5.7,5.7))
	d._banner_t = 0
	for i in 39: await physics_frame
	assert(b.action=="columns")
	assert(b.sprite.open==1. and b.sprite.parts.palm0.region_rect.position==b.sprite.REGIONS.fist.position*3.)
	await _snap("architect")
	for move in ["columns","zoning","fold","erase"]:
		b._cast(move)
		for i in 31: await physics_frame
		assert(not b.marks.is_empty() and not b.marks[0].fired)
		await _snap("architect_"+move)
		if move=="erase":
			for m in b.marks:
				assert(not Geometry2D.is_point_in_polygon(b._project(b.safe_tile),m.shape))
		if move=="columns":
			var before = run.hits_taken
			p.invulnerable = 0.
			for i in 27: await physics_frame
			assert(run.hits_taken==before+1)
			p.invulnerable = 999.
			assert(b.marks[0].fired)
			await _snap("architect_strike")
		while b.action==move: await physics_frame
	b.health = b.max_health*.49
	while not b.phase_two: await physics_frame
	assert(b.action=="rebuild")
	# Sample the boss clock, including when a slow effect is active.
	while b.action=="rebuild" and b.elapsed<b.LENGTH.rebuild*.45:
		await physics_frame
	print("Core reveal ",b.action," ",b.elapsed," ",b.sprite.expose)
	assert(b.sprite.split and b.sprite.expose>.9)
	assert(b.sprite.parts.core0.scale.x>1./12.)
	await _snap("architect_core")
	var start = b.health
	b.hit(200,b.global_position,Vector2.UP,{})
	await physics_frame
	await physics_frame
	assert(b.action=="stunned")
	b.hit(10,b.global_position,Vector2.UP,{})
	assert(is_equal_approx(b.health,start-220))
	b._cast("rebuild")
	start = b.health
	for i in 247: await physics_frame
	assert(is_equal_approx(b.health,start+b.max_health*.12))
	b._cast("columns")
	for i in 130: await physics_frame
	assert(b.marks.size()==4)
	b.hit(100000,b.global_position,Vector2.UP,{})
	assert(b.action=="defeat" and b.marks.is_empty())
	for i in 12: await physics_frame
	await _snap("architect_defeat")
	for i in 200:
		await process_frame
		if host.picker: host.picker.choose(0)
		if d.phase==d.Phase.CHEST: break
	assert(d.phase==d.Phase.CHEST and not d.arena and run.gold.size()==1)
	assert(p.get_node("Camera2D").secondary_focus==null)
	assert(run.skills.available(run.character)==2 and run.character in run.ghost_riders)
	level.queue_free()
	await process_frame
	await process_frame
	print("Architect attacks, rebuild, defeat and rewards passed")
	quit()
