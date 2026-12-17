extends SceneTree
func _initialize():
	call_deferred("_run")

func _run():
	var districts = load("res://scripts/run/districts.gd")
	var stage := Node2D.new()
	root.add_child(stage)
	stage.draw.connect(func():
		stage.draw_rect(Rect2(0,0,1920,1080),Color("151328"))
		for i in range(-20,21):
			for direction in [-1,1]:
				var start := Vector2(0,i*96)
				stage.draw_line(start,start+Vector2(1920,960*direction),Color("24213c"),2,true))
	for lit in [false,true]:
		for i in 8:
			var id: String = districts.Gate.GATES[i]
			var data: Array = districts.DATA["sakura" if id=="tree" else id]
			var door = districts.Gate.new()
			door.role = "lamp" if id=="tree" else "door"
			door.taken = lit and id=="tree"
			door.room = {"district":true,"id":id,"data":data,"open":lit or id in ["sky","growth","zero"],"spent":false}
			door.position = Vector2(240+i%4*480,375+i/4*522)
			door.scale = Vector2.ONE*1.32
			stage.add_child(door)
			door._process(.4)
			door.set_process(false)
			var label := Label.new()
			label.text = ("Sakura tree in bloom" if lit else "Sakura tree") if id=="tree" else data[0]
			label.position = door.position+Vector2(-240,81)
			label.size.x = 480
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size",32)
			label.modulate = data[1]
			stage.add_child(label)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/district_gates%s.png" % ("_open" if lit else ""))
		for child in stage.get_children():
			child.queue_free()
	quit()
