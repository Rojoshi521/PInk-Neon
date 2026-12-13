extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/chemist_frames"
	DirAccess.make_dir_recursive_absolute(folder)
	var stage := Node2D.new()
	root.add_child(stage)
	var world := Node2D.new()
	world.z_index = 2
	stage.add_child(world)
	stage.draw.connect(func():
		stage.draw_rect(Rect2(0,0,800,450),Color("121024"))
		for i in range(-12,13):
			for s in [-1,1]:
				stage.draw_line(Vector2(84*i,198),Vector2(84*i+510*s,453),Color("262342"),1.4)
		var font := ThemeDB.fallback_font
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    THE CHEMIST",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/chemist.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.nameplate.hide()
	var target := Node2D.new()
	world.add_child(target)
	m.player = target
	seed(42)
	for i in 270:
		var t := i/20.
		var zoom := smoothstep(2.6,3.6,t)
		world.position = Vector2(400,366).lerp(Vector2(235,280),zoom).lerp(Vector2(400,268),smoothstep(6.,7.,t))
		world.scale = Vector2.ONE*lerpf(1.46,1.,zoom)
		m.facing = "s"
		if i >= 18 and i < 66:
			title = "RUN"
			m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-18)/6]
			m.velocity = Vector2(170,90)
		if i >= 66:
			m.velocity = Vector2.ZERO
			m.facing = "se" if i < 103 else "s"
			title = "TOXIC REFLUX"
			target.position = Vector2(350,20)
		if i == 69:
			m._begin("reflux")
		if i >= 103:
			title = "EXPERIMENTAL COCKTAIL"
		if i == 104:
			m._begin("cocktail")
		if i >= 155:
			title = "PRESSURE RELEASE"
		if i == 155:
			m._begin("pressure")
		if i >= 185:
			title = "EXHAUSTED" if i < 225 else "RECOVERY"
		if i >= 253:
			title = "DEFEAT"
			if i == 253:
				m._go_down()
		if m.action != "":
			m._advance(.05)
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/chemist.png")
	quit()
