extends SceneTree

func _initialize():
	call_deferred("_run")


func _run():
	var Rooms = load("res://scripts/run/secret_rooms.gd")
	var stage := Node2D.new()
	root.add_child(stage)
	stage.draw.connect(func():
		stage.draw_rect(Rect2(0,0,1920,1080),Color("100e22"))
		for i in range(-20,21):
			for direction in [-1,1]:
				var start := Vector2(0,i*96)
				stage.draw_line(start,start+Vector2(1920,960*direction),Color("221e39"),2,true))
	for unlocked in [false,true]:
		for i in Rooms.Marker.IDS.size():
			var id: String = Rooms.Marker.IDS[i]
			var data: Array = Rooms.ROOMS[id]
			var door = Rooms.Marker.new()
			door.room = {"id":id,"data":data,"open":unlocked or id in ["roof","clinic"],"spent":false}
			door.position = Vector2(240+i%4*480,365+i/4*532)
			door.scale = Vector2.ONE*1.55
			stage.add_child(door)
			door._process(.4)
			door.set_process(false)
			var label := Label.new()
			label.text = data[0]
			label.position = door.position+Vector2(-240,102)
			label.size.x = 480
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size",28)
			label.modulate = data[1]
			stage.add_child(label)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/entrances%s.png" % ("_open" if unlocked else ""))
		for node in stage.get_children():
			node.queue_free()
	quit()
