extends SceneTree
## Run headless for animation state checks, or with a renderer for pose sheets.

func _initialize():
	call_deferred("_run")


func _run():
	var run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Camera2D").enabled = false
	p.set_physics_process(false)
	var gallery := Node2D.new()
	root.add_child(gallery)
	p.position = Vector2(-900,-900)
	var preview := DisplayServer.get_name()!="headless"
	var y := 0
	for id in run.CHARACTERS:
		run.character = id
		p.weapon_index = p.weapon_slots.find("rifle")
		p.facing = "e"
		p.state = "sprint"
		p.velocity = Vector2.RIGHT*p.sprint_speed
		for j in 24:
			p.update_animation(1./60.)
		assert(p.motion.visible and p.motion.stride==1.)
		if preview:
			for step in [0.,.5]:
				p.motion.phase = step
				p.update_animation(0.)
				await RenderingServer.frame_post_draw
				var feet = p.motion.ankle_positions
				assert((feet[1].x-feet[0].x)*(1.-step*4.)>50.,id+" must alternate feet")
		p.motion.brake(Vector2.ZERO,p.velocity,p.sprint_speed)
		p.state = "idle"
		p.velocity = Vector2.ZERO
		p.update_animation(.016)
		assert(p.motion.skid>0 and p.motion.visible)
		p.update_animation(.31)
		assert(not p.motion.visible and p.sprite.self_modulate.a==1.)
		p.motion.fire(.18)
		p.update_animation(.03)
		assert(p.motion.kick>0 and p.motion.visible)
		p.update_animation(.4)
		if not p.trio.specialized():
			p.ammo.rifle = 1
			p.start_reload()
			p.reload_timer *= .5
			p.update_animation(.01)
			assert(is_equal_approx(p.motion.reload_phase,.5))
			p.reload_timer = 0.
		p.motion.signature()
		p.update_animation(.04)
		assert(p.motion.special>0 and p.motion.visible)
		p.update_animation(.5)
		p.motion.cast("rupture",Color.RED)
		p.update_animation(.15)
		assert(p.motion.gesture=="slam" and p.motion.visible)
		p.update_animation(.5)
		if preview:
			for j in 10:
				var rig = load("res://scripts/rider_motion.gd").new()
				gallery.add_child(rig)
				rig.configure(id,p.sprite.sprite_frames)
				rig.position = Vector2(105+188*j,162+179*y)
				rig.scale = Vector2.ONE*.72
				rig.self_modulate = Color(1.35,1.35,1.35)
				rig.material = p.hit_material
				rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				rig.set_meta("frames",p.sprite.sprite_frames)
				rig.set_meta("column",j)
		y += 1
	if preview:
		RenderingServer.set_default_clear_color(Color("39354a"))
		for page in ["stride","compass","action","walk","unarmed","special"]:
			for rig in gallery.get_children():
				var j: int = rig.get_meta("column")
				run.character = rig.hero
				p.weapon_index = p.weapon_slots.find("rifle")
				if page=="unarmed": p.weapon_index = 0
				p.facing = p.DIRECTIONS[j%8] if page in ["compass","walk","unarmed"] else "e"
				p.state = "sprint" if page in ["stride","compass","unarmed"] else "walk"
				p.velocity = p.facing_vector()*300
				rig.phase = j*.1 if page=="stride" else .16
				rig.stride = 1.
				rig.shot = 0.
				rig.cast_time = 0.
				rig.skid = 0.
				p.reload_timer = 0.
				if page=="special":
					rig.special = .38-.037*j
				if page=="action":
					rig.stride = 0.
					p.velocity = Vector2.ZERO
					if j<3:
						rig.fire(.26)
						rig.shot = rig.shot_length*[.84,.56,.24][j]
					elif j<6 and not p.trio.specialized():
						p.reload_length = 1.
						p.reload_timer = [.72,.47,.31][j-3]
					elif j==9:
						rig.skid = .17
						rig.travel = Vector2.RIGHT
					else:
						rig.cast(["rupture","hardlight_dome","deathmark"][j%3],rig.accent)
						rig.cast_time = .24
				rig.advance(p,0.)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/motion_"+page+".png")
	print("Rider motion checks passed")
	quit()
