extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/rusher_frames"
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
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    RUSHER",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/rusher.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.drop_chance = 0. # Keep the falling pose visible in the preview.
	m.nameplate.hide()
	var target := Marker.new()
	world.add_child(target)
	m.player = target
	target.position = Vector2(180,0)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(38,120)
	wall.add_child(shape)
	wall.draw.connect(func():
		wall.draw_rect(Rect2(-19,-105,38,164),Color("513748"))
		for j in 8:
			wall.draw_line(Vector2(-18,-100+j*20),Vector2(18,-86+j*20),Color("ff8e24"),5)
	)
	for i in 270:
		var t := i/20.
		var zoom := smoothstep(2.6,3.6,t)
		world.position = Vector2(400,366).lerp(Vector2(208,312),zoom)
		world.scale = Vector2.ONE*lerpf(1.53,1.,zoom)
		if i < 66:
			m.facing = "s"
			if i >= 18:
				title = "SPRINT"
				m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-18)/6]
				m.velocity = Vector2.RIGHT.rotated(m.DIRECTIONS.find(m.facing)*PI/4)*375
		elif i < 92:
			title = "HIT AND RUN"
			m.facing = "e"
			target.position = Vector2(390,0)
			if i == 72:
				m._begin("slide")
		elif i < 140:
			title = "NEON BLITZ"
			if i == 92:
				m.dashes_left = 3
				m._begin("windup")
			target.position = [Vector2(390,32),Vector2(226,-45),Vector2(307,14)][clampi(3-m.dashes_left,0,2)]
		elif i < 176:
			title = "WALL STUN"
			if i == 140:
				wall.position = Vector2(23,0)
				world.add_child(wall)
				target.position = Vector2(100,0)
				m.dashes_left = 3
				m._begin("windup")
		elif i < 220:
			title = "ADRENALINE DUMP"
			if i == 176:
				wall.queue_free()
				m.facing = "s"
				m._begin("inject")
			if i >= 194:
				m.facing = "se"
				m.velocity = Vector2(440,110)
				m.position += Vector2(6,1)
		elif i < 248:
			title = "EXHAUSTED"
			m.boost = 0.
			m.exhausted = 2.
			m.velocity = Vector2.ZERO
		else:
			title = "DEFEAT"
			if i == 248:
				m.velocity = Vector2(160,40)
				m._go_down()
		if m.action != "":
			m._advance(.05)
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/rusher.png")
	quit()


class Marker extends Node2D:
	var height := 0.
	var dead := false
	func hit(_d, _p, _dir, _info):
		pass
