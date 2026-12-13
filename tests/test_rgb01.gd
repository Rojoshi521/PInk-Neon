extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var rig := preload("res://scenes/characters/rgb01.tscn").instantiate()
	root.add_child(rig)
	rig.set_process(false)
	assert(rig.sheet.get_size() == Vector2(1536,1024))
	for direction in rig.VIEWS:
		for move in rig.LENGTH:
			rig.play_action(move,direction)
			for i in 21:
				rig._process(maxf(1,rig.LENGTH[move])/20)
				if i in [1,7,14,20]:
					await process_frame
			var held: bool = move in ["idle","walk","flight","defeat"]
			assert(rig.action == (move if held else "idle"))
			assert(rig.facing == direction)
			assert(rig.get_child_count() == 0)
	print("RGB-01: 8 directions x 12 animations passed")
	quit()
