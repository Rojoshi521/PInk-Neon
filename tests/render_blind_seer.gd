extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/blind_seer_frames"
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
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    BLIND SEER",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/blind_seer.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.drop_chance = 0. # Keep the falling pose visible in the preview.
	m.nameplate.hide()
	var target := Marker.new()
	world.add_child(target)
	m.player = target
	target.position = Vector2(265,0)
	for i in 270:
		var t := i/20.
		var zoom := smoothstep(2.6,3.6,t)-smoothstep(9.,10.,t)
		world.position = Vector2(400,366).lerp(Vector2(165,312),zoom)
		world.scale = Vector2.ONE*lerpf(1.53,1.,zoom)
		if i < 66:
			m.facing = "s"
			if i >= 18:
				title = "WALK"
				m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-18)/6]
				m.velocity = Vector2.RIGHT*220
		elif i < 113:
			title = "TWIN OMENS"
			m.facing = "se"
			m.velocity = Vector2.ZERO
			if i == 71 or i == 90:
				m._shoot()
		elif i < 150:
			title = "CHROMATIC REVELATION"
			m.facing = "s"
			if i == 113:
				m._begin("reveal")
				m.hue = "purple"
		elif i < 193:
			title = "PREMONITION"
			if i == 150:
				m._begin("predict")
		elif i < 221:
			title = "SIGHT LOST"
			if i in [193,199]:
				m.drones[int(i==199)].hit(45.,Vector2.ZERO,Vector2.ZERO,{"player":true})
		elif i < 250:
			title = "DRONES RESTORED"
			if i == 221:
				for eye in m.drones:
					eye.restore()
		else:
			title = "DEFEAT"
			if i == 250:
				m._go_down()
		m._advance(.05)
		if not m.dead:
			for eye in m.drones:
				eye.advance(.05)
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/blind_seer.png")
	quit()


class Marker extends Node2D:
	var velocity := Vector2(320,0)
	var height := 0.
	var dead := false
	func hit(_d, _p, _dir, _info):
		pass
