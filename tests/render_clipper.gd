extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/clipper_frames"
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
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    CLIPPER",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/clipper.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.drop_chance = 0. # Keep the falling pose visible in the preview.
	m.nameplate.hide()
	var target := Marker.new()
	world.add_child(target)
	m.player = target
	target.position = Vector2(410,98)
	for i in 270:
		var t := i/20.
		var zoom := smoothstep(2.6,3.6,t)-smoothstep(10.6,11.8,t)
		world.position = Vector2(400,376).lerp(Vector2(240,275),zoom)
		world.scale = Vector2.ONE*lerpf(1.5,1.,zoom)
		if i < 65:
			m.facing = "s"
			if i >= 17:
				title = "WALK"
				m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-17)/6]
				m.velocity = Vector2.RIGHT*150
		elif i < 110:
			title = "SPECTRUM BARRAGE"
			if i == 65:
				m.aim = target.position.angle()
				m._begin("wind")
		elif i < 150:
			title = "CHROMATIC LOCK"
			if i == 110:
				m._begin("lock")
				m.color_index = 3
		elif i < 225:
			title = "FULL SPECTRUM OVERDRIVE"
			if i == 150:
				m.aim = 0.
				m._begin("warn")
		elif i < 252:
			title = "OVERHEATED"
			if i == 225 and m.action != "hot":
				m._begin("hot")
		else:
			title = "DEFEAT"
			if i == 252:
				m._go_down()
		if m.action != "":
			m._advance(.075 if i >= 150 and i < 225 else .05)
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/clipper.png")
	quit()


class Marker extends Node2D:
	var height := 0.
	var dead := false
	func hit(_d, _p, _dir, _info):
		pass
