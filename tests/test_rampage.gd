extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var rig := preload("res://scenes/characters/rampage.tscn").instantiate()
	root.add_child(rig)
	rig.set_process(false)
	assert(rig.sheet.get_size() == Vector2(1536,1024))
	for direction in rig.VIEWS:
		for move in rig.LENGTH:
			rig.play_action(move,direction)
			for i in 65:
				rig._process(.04)
				if i in [9,16,24,30,64]:
					await process_frame
			var held: bool = move in ["idle","walk","defeat"]
			assert(rig.action == (move if held else "idle"))
			assert(rig.facing == direction)
	print("Rampage: 8 directions x 7 animations passed")
	quit()
