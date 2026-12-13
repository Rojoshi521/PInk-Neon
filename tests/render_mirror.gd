extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	root.content_scale_size = Vector2i(1400,800)
	var world := Node2D.new()
	root.add_child(world)
	var names := ["South","South-east","East","North-east","North","Run","Shattered Glass","Return to Sender","Hall of Mirrors","Shatter"]
	world.draw.connect(func():
		var font := ThemeDB.fallback_font
		world.draw_rect(Rect2(0,0,1400,800),Color("101022"))
		world.draw_string(font,Vector2(36,50),"PINK NEON    /    MIRROR",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("ff529e"))
		for i in 10:
			var pt := Vector2(160+i%5*270,356+i/5*360)
			world.draw_rect(Rect2(pt-Vector2(131,282),Vector2(262,340)),Color("23213b"))
			world.draw_string(font,pt+Vector2(-131,36),names[i],HORIZONTAL_ALIGNMENT_CENTER,262,18,Color("fbe9ff"))
	)
	for i in 10:
		var m = load("res://scenes/characters/mirror.tscn").instantiate()
		world.add_child(m)
		m.position = Vector2(160+i%5*270,356+i/5*360)
		m.process_mode = Node.PROCESS_MODE_DISABLED
		m.nameplate.hide()
		m.sprite.scale = Vector2.ONE*1.5
		m.facing = ["s","se","e","ne","n","se","se","s","s","se"][i]
		if i == 5:
			m.velocity = Vector2(200,110)
		if i == 7:
			m.reflect_left = 3.
		if i == 8:
			m.split_left = .58
			m._shatter(50)
		m._update_animation(.23)
		if i == 6:
			m.sprite.flick = 1.
			m._update_animation(0)
			for angle in [-.54,0.,.54]:
				var shard = m._new_bullet()
				shard.position = m.position+m.sprite.hand*1.5+Vector2.RIGHT.rotated(angle)*33.
				shard.direction = Vector2.RIGHT.rotated(angle)
				shard._tail = 30.
				shard.process_mode = Node.PROCESS_MODE_DISABLED
				world.add_child(shard)
		if i == 9:
			m.sprite.hide()
			m._shatter(160)
	for i in 10:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("res://tests/results/mirror.png")
	quit()
