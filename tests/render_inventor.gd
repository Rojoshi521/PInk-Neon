extends SceneTree
## Run at 20 fixed FPS, 800x450. The preview compresses the gaps between abilities.
var title := "IDLE"


func _initialize():
	call_deferred("_run")


func _run():
	root.content_scale_size = Vector2i(800,450)
	var folder := "res://tests/results/inventor_frames"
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
		stage.draw_string(font,Vector2(25,35),"PINK NEON    /    THE INVENTOR",0,-1,19,Color("ff529e"))
		stage.draw_string(font,Vector2(0,35),title,HORIZONTAL_ALIGNMENT_RIGHT,775,17,Color("87faff"))
	)
	var m = load("res://scenes/characters/inventor.tscn").instantiate()
	world.add_child(m)
	m.set_physics_process(false)
	m.drop_chance = 0. # Keep the falling pose visible in the preview.
	m.nameplate.hide()
	var target := Marker.new()
	world.add_child(target)
	m.player = target
	target.position = Vector2(520,0)
	for i in 270:
		var t := i/20.
		var zoom := smoothstep(2.5,3.4,t)-smoothstep(12.3,13.4,t)
		world.position = Vector2(400,365).lerp(Vector2(174,275),zoom)
		world.scale = Vector2.ONE*lerpf(1.56,1.,zoom)
		if i < 65:
			m.facing = "s"
			if i >= 17:
				title = "WALK"
				m.facing = ["se","e","ne","n","nw","w","sw","s"][(i-17)/6]
				m.velocity = Vector2.RIGHT*210
		elif i < 130:
			m.facing = "se"
			m.velocity = Vector2.ZERO
			if i in [65,86,107]:
				var index := (i-65)/21
				title = "POCKET FACTORY    /    "+["ZAPPER","CRAWLER","BULWARK"][index]
				m.placement = world.to_global(Vector2(140+index*135,84))
				m._begin("factory")
				m.model = index
		elif i < 166:
			title = "EXPERIMENTAL SERUM"
			if i == 130:
				m._begin("serum")
				m.placement = world.to_global(Vector2(360,-56))
				m.formula = 0
		elif i < 250:
			title = "UNSTABLE PROTOTYPE"
			if i == 166:
				m.placement = world.to_global(Vector2(200,-32))
				m._begin("reactor")
		else:
			title = "DEFEAT"
			if i == 250:
				m._go_down()
		if m.action != "":
			m._advance(.05)
		for bot in m.machines:
			if not is_instance_valid(bot) or bot.dead:
				continue
			bot.set_physics_process(false)
			bot.nameplate.hide()
			if bot.model == 1:
				bot.velocity = Vector2.RIGHT*200
				bot.facing = "e"
				bot.age += .05
				bot.kick = maxf(0.,sin(t*7))
			else:
				bot._chase(.116 if bot.model == 3 else .05)
			bot._update_animation(.05)
		m._update_animation(.05)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder+"/%03d.png"%i)
		if i == 10:
			image.save_png("res://tests/results/inventor.png")
	quit()


class Marker extends Node2D:
	var height := 0.
	var dead := false
	func hit(_d, _p, _dir, _info):
		pass
