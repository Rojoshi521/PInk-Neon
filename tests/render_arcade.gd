extends SceneTree
func _initialize():
	call_deferred("_run")

func _run():
	root.content_scale_size = Vector2i.ZERO
	var world := Node2D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(world)
	var back := ColorRect.new()
	back.color = Color("131124")
	back.size = Vector2(960,440)
	world.add_child(back)
	for i in 2:
		var rig = load("res://scenes/characters/"+["pinch","madame_static"][i]+".tscn").instantiate()
		world.add_child(rig)
		rig.position = Vector2(240+i*480,350)
		rig.scale = Vector2.ONE*1.05
		rig.set_process(false)
		rig.name = "Rig"+str(i)
		var label := Label.new()
		label.text = ["PINCH    /    THE PRIZE PIT","MADAME STATIC    /    CHANNEL ZERO"][i]
		label.position = Vector2(480*i,391)
		label.size.x = 480
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.modulate = [Color("ffbc58"),Color("76f5ff")][i]
		world.add_child(label)
	for frame in (120 if "--reel" in OS.get_cmdline_user_args() else 1):
		for i in 2:
			var r = world.get_node("Rig"+str(i))
			if frame%20==0:
				r.play_action([["drop","grab","snap","rush","spill","jackpot"],["scan","whip","channel","dead_air","pattern","signal"]][i][frame/20],"se" if i==0 else "sw")
				r.cue = .95
				r.reach = Vector2(40,35)
			r._process(.085)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/arcade/frame%03d.png"%frame)
	quit()
