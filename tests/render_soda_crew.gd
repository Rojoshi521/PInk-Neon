extends SceneTree

func _initialize():
	call_deferred("_show")

func _show():
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color("121021"))
	var actors := []
	for i in 6:
		var r = preload("res://scenes/characters/soda_can.tscn").instantiate()
		r.payload = i
		r.tint = r.FLAVORS[i]
		r.position = Vector2(224+(i%3)*416,349+(i/3)*433)
		r.scale = Vector2.ONE*3.17
		root.add_child(r)
		r.set_process(false)
		actors.append(r)
		var label := Label.new()
		label.text = load("res://scripts/run/soda_enemy.gd").NAMES[i].to_upper()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size.x = 400
		label.position = r.position+Vector2(-200,11)
		label.modulate = r.tint.lightened(.23)
		label.add_theme_font_size_override("font_size",24)
		root.add_child(label)
	for state in ["idle","vend","cast"]:
		for r in actors:
			r.play_action(state,"s")
			if state=="cast": r.cue = .7
			r._process(.69 if state=="cast" else .58)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/encore/soda_"+state+".png")
	quit()
