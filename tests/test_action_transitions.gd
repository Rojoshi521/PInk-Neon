extends SceneTree

func _initialize():
	call_deferred("_run")


func _run():
	var run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	var dt := 1./60.
	for id in run.CHARACTERS:
		run.character = id
		p.facing = "e"
		p.weapon_index = p.weapon_slots.find("rifle")
		p.velocity = Vector2.ZERO
		p.state = "idle"
		p.update_animation(0.)
		p.state = "sprint"
		p.velocity = Vector2.RIGHT*p.sprint_speed
		p.update_animation(dt)
		var rig = p.motion
		assert(rig.action=="sprint" and rig.remaining>0 and rig.visible)
		assert(not rig.panel_run)
		for i in 5: p.update_animation(dt)
		assert(rig.panel_run)
		var before: Vector2 = rig.hip
		p.state = "dash"
		p.update_animation(dt)
		assert(rig.visible and rig.action=="dash" and rig.hip.distance_to(before)<12.)
		for i in 9:
			var previous: float = rig.dash_progress
			p.update_animation(dt)
			assert(rig.visible and not rig.planted and p.sprite.self_modulate.a==0.)
			assert(rig.dash_progress>previous)
		assert(rig.dash_progress==1. and rig.dash.lead.w==11.)
		var ghost = rig.dash_ghost()
		assert(ghost.hip==rig.hip and ghost.dash_progress==1.)
		ghost.free()
		p.state = "walk"
		p.update_animation(dt)
		assert(rig.remaining>0. and rig.visible)
		rig.fire(.18)
		p.update_animation(dt)
		assert(rig.action=="fire" and rig.kick>0. and not rig.panel_run)
		p.state = "crouch"
		p.velocity = Vector2.ZERO
		p.update_animation(dt)
		assert(rig.action=="crouch" and rig.visible)
		for i in 20: p.update_animation(dt)
		p.state = "idle"
		p.update_animation(dt)
		assert(rig.visible and rig.hip.y > -55.)
		for i in 15: p.update_animation(dt)
		assert(not rig.visible and rig.remaining==0.)
		rig.cast("rupture",Color.RED)
		p.update_animation(dt)
		assert(rig.action=="slam" and rig.remaining>0.)
		p.update_animation(.6)
		assert(not rig.visible)
		for facing in p.DIRECTIONS:
			p.facing = facing
			p.dash_direction = p.facing_vector()
			p.state = "dash"
			rig.dash_restart = true
			for tick in 10:
				p.update_animation(dt)
				assert(rig.launch_dir==p.dash_direction and rig.visible)
				assert(is_equal_approx(rig.dash_progress,0.)==(tick==0))
			assert(rig.dash_progress==1.)
		p.state = "idle"
		for tick in 12: p.update_animation(dt)
		assert(not rig.visible and rig.dash_extension==0.)
	var director = load("res://scripts/run/cell_director.gd")
	for id in ["brute","h1","h2","h3","h4"]:
		var foe = load(director.ENEMY_SCENES[id]).instantiate()
		root.add_child(foe)
		foe.set_physics_process(false)
		foe.facing = "e"
		for i in 20:
			await physics_frame
			foe.anim_action = "run" if i<9 else "idle"
			foe.velocity = Vector2.RIGHT*180 if i<9 else Vector2.ZERO
			foe._update_animation(dt)
			if i==9 or i==19:
				if id=="brute":
					var blend = foe.sprite.pose_blend
					assert((blend.transition_left>0.)==(i==9))
					var at = blend.channels.find(&"hips")
					assert((blend.current[at]!=foe.sprite.hips)==(i==9))
				else:
					assert((foe.hit_material.get_shader_parameter("transfer").z>0.)==(i==9))
		foe.queue_free()
	print("All six rider handoffs, interruptions, guard plants and enemy settling passed")
	quit()
