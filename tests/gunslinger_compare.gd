extends SceneTree
## Render both versions from the same inputs. Use 30 fps at 960x540.
const Metro = preload("res://scripts/metro_ui.gd")

func _initialize():
	call_deferred("_run")

func caption(s, x, y, size, color):
	var label := Label.new()
	label.position = Vector2(x,y)
	label.size.x = 800
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = s
	label.add_theme_font_override("font",Metro.font())
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	root.add_child(label)
	return label

func _run():
	root.get_node("MenuAudio").silent_simulation = true
	root.get_node("Run").character = "protagonist"
	RenderingServer.set_default_clear_color(Color("100d20"))
	var actors := []
	var stage := Node2D.new()
	root.add_child(stage)
	stage.draw.connect(func():
		stage.draw_line(Vector2(960,140),Vector2(960,920),Color("39334b"),2)
		for x in [480,1440]:
			stage.draw_ellipse(Vector2(x,826),272,44,Color("231b38"))
			stage.draw_ellipse(Vector2(x,826),162,25,Color("090716"))
	)
	caption("PINK NEON   /   GUNSLINGER",560,38,33,Color("ff69ad"))
	var title = caption("",560,942,46,Color.WHITE)
	for j in 2:
		var x := 480+960*j
		caption("ORIGINAL" if j==0 else "NEW MOTION",x-400,132,42,Color("c6bdd7") if j==0 else Color("65ffe1"))
		var p = load("res://scenes/player.tscn").instantiate()
		root.add_child(p)
		p.get_node("Camera2D").enabled = false
		p.set_physics_process(false)
		p.show_aim_cone = false
		p.get_node("AimCone").set_process(false)
		p.position = Vector2(x,826)
		p.scale = Vector2.ONE*3.35
		p.weapon_index = p.weapon_slots.find("pistol")
		p.motion.gunslinger_motion = j==1
		actors.append(p)
	await process_frame
	for i in 270:
		title.text = "IDLE" if i<78 else ("WALK" if i<138 else ("SPRINT" if i<210 else ("BRAKE" if i<224 else "RECOVERY")))
		for p in actors:
			p.facing = "se" if i<78 else "e"
			if i==210: p.motion.brake(Vector2.ZERO,p.velocity,p.sprint_speed)
			p.state = "walk" if i in range(78,138) else ("sprint" if i in range(138,210) else "idle")
			p.velocity = Vector2.RIGHT*(p.walk_speed if p.state=="walk" else (p.sprint_speed if p.state=="sprint" else 0.))
			for tick in 2: p.update_animation(1./60.)
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		if im.save_webp("res://tests/results/gs%03d.webp"%i,true,.94)!=OK:
			quit(1)
			return
	quit()
