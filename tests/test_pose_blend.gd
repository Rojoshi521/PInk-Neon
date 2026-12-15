extends SceneTree
## Run at 120 FPS with rendering to exercise the frames between physics ticks.
var world := Node2D.new()
var foes := []
var actor
var checks := 0


func _initialize():
	call_deferred("_run")


func _run():
	var curve = load("res://scripts/pose_blend.gd")
	assert(is_equal_approx(curve.between(0.,1.,4.,.5),2.25))
	for k in 101:
		var f := k*.01
		assert(absf(curve.between(-100.,-1.,1.,f))<=1.)
		assert(absf(curve.between(-100.,1.,-1.,f))<=1.)
		assert(curve.between(100.,3.,3.,f)==3.)
	var run = root.get_node("Run")
	run.loadout_done = true
	root.add_child(world)
	current_scene = world
	actor = load("res://scenes/player.tscn").instantiate()
	world.add_child(actor)
	actor.set_physics_process(false)
	actor.get_node("Camera2D").enabled = false
	actor.show_aim_cone = false
	actor.position = Vector2(110,245)
	actor.weapon_index = 2
	actor.facing = "e"
	actor.velocity = Vector2.RIGHT*320
	actor.state = "sprint"
	var director = load("res://scripts/run/cell_director.gd")
	for id in director.ENEMY_SCENES.keys()+["prism","rampage","rgb01"]:
		var foe
		if id in director.ENEMY_SCENES:
			foe = load(director.ENEMY_SCENES[id]).instantiate()
		else:
			foe = director.ArenaBoss.new()
			foe.setup(id,world)
		var n := foes.size()+1
		foe.position = Vector2(110+(n%8)*239,245+(n/8)*200)
		world.add_child(foe)
		foe.set_physics_process(false)
		foe.nameplate.hide()
		foe.facing = "e"
		foe.velocity = Vector2.RIGHT*160.
		foe.anim_action = "run"
		foe.scale *= .80
		if id in ["prism","rampage","rgb01"]:
			foe.rig.play_action("walk","e")
			foe.scale *= .61
		foes.append(foe)
	for i in 25:
		await physics_frame
		actor.update_animation(1./60.)
		for foe in foes:
			foe._update_animation(1./60.)
		if i==12:
			await process_frame
			_check(actor.motion,actor.motion.blend)
			for foe in foes:
				if "pose_blend" in foe.sprite:
					_check(foe.sprite,foe.sprite.pose_blend)
			assert(checks>=32)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/pose_blend.png")
	print("Motion interpolation checked on ",checks," rigs")
	# Exercise the actual illustrated poses with a continuous physics clock.
	var db = load("res://scripts/run/prestige_db.gd")
	var models := []
	for foe in foes: foe.hide()
	actor.hide()
	for hero in db.PATHS:
		for id in db.PATHS[hero]:
			var a = load("res://scripts/run/prestige_menu.gd").Model.new()
			a.sprite = a
			a.sprite_frames = load(run.CHARACTERS[hero].frames)
			a.build = {"prestige":id,"transcendent":false}
			a.facing = "se"
			a.velocity = Vector2(210,210)
			var i := models.size()
			a.position = Vector2(160+i%6*320,305+i/6*340)
			a.scale = Vector2.ONE*.6
			world.add_child(a)
			a.rig.scale = Vector2.ONE*2
			a.add_child(a.rig)
			a.rig.configure(hero,a.sprite_frames)
			models.append(a)
	for tick in 20:
		await physics_frame
		for a in models:
			a.rig.step(a,1./60.,"sprint",a.velocity.normalized(),-1.)
			if tick>=2:
				var blend = a.rig.blend
				assert(blend.continuous and blend.has_history)
				var sampled = blend.sample(blend.channels.find(&"illustration_time"),.5)
				assert(is_equal_approx(sampled,a.rig.illustration.time-1./120.))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/prestige_motion.png")
	print("Interpolated ",models.size()," prestige animation clocks")
	quit()


func _check(rig, blend):
	assert(blend.continuous and blend.tick==Engine.get_physics_frames(),str(rig.get_script().resource_path," tick ",blend.tick," now ",Engine.get_physics_frames()))
	var before = rig.clock if "clock" in rig else rig.phase
	var field: StringName = &"clock" if "clock" in rig else &"phase"
	var channel = blend.channels.find(field)
	var midpoint = blend.sample(channel,.5)
	assert(midpoint!=before and midpoint!=blend.previous[channel])
	# Changes between the simulation and draw must survive the render pass.
	rig[field] = before+.5
	var rendered := []
	blend.paint(rig,func(): rendered.append(rig[field]))
	assert(rendered.size()==1 and rendered[0]!=rig[field] and rig[field]==before+.5)
	rig[field] = before
	checks += 1

