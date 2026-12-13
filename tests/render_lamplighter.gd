extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/lamplighter_frames"
	DirAccess.make_dir_recursive_absolute(folder)
	var stage := Node2D.new()
	root.add_child(stage)
	var world := Node2D.new()
	stage.add_child(world)
	stage.draw.connect(func():
		stage.draw_rect(Rect2(0,0,800,450),Color("121024"))
		for i in range(-12,13):
			for s in [-1,1]:
				stage.draw_line(Vector2(84*i,198),Vector2(84*i+510*s,453),Color("262342"),1.4)
		var font := ThemeDB.fallback_font
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    LAMPLIGHTER",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/lamplighter.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.nameplate.hide()
	var target := Node2D.new()
	world.add_child(target)
	m.player = target
	seed(42)
	for i in 216:
		var t := i/20.
		var zoom := smoothstep(2.6,3.6,t)
		world.position = Vector2(400,370).lerp(Vector2(210,275),zoom)
		world.scale = Vector2.ONE*lerpf(1.68,1.,zoom)
		m.facing = "s"
		if i >= 18 and i < 66:
			title = "RUN"
			m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-18)/6]
			m.velocity = Vector2(220,90)
		if i >= 66:
			m.velocity = Vector2.ZERO
			m.facing = "e"
			m.anim_action = "aim_lamp"
			title = "DOUBLE EXPOSURE"
			target.position = Vector2(310,-16)
		if i in [76,85,111,120]:
			m._burst_n = int(i in [85,120])
			m._shoot()
		if i >= 96:
			title = "FLOODLIGHTS"
			if i == 96:
				m._flood()
				m.lamps[0].force_colour("blue",6.)
				m.lamps[1].force_colour("orange",6.)
			m.flood_left = maxf(0,6.-(i-96)*.12)
		if i >= 146:
			title = "LIGHTFALL"
			m.facing = "s" if i < 164 else "se"
			m.cast_left = maxf(0,1.-(i-146)/20.)
			if i == 157:
				m._launch()
		if i >= 201:
			title = "OVERLOAD"
			if i == 201:
				m._go_down()
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/lamplighter.png")
	quit()
