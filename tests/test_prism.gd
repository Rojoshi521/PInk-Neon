extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var rig := preload("res://scenes/characters/prism.tscn").instantiate()
	root.add_child(rig)
	rig.set_process(false)
	assert(rig.sheet.get_size() == Vector2(1536,1024))
	for direction in rig.VIEWS:
		for move in rig.LENGTH:
			rig.play_action(move,direction)
			if move == "mirror":
				assert(rig.copies.size() == 2)
			for i in 21:
				rig._process(maxf(1,rig.LENGTH[move])/20)
				if i in [1,7,14,20]:
					await process_frame
			var held: bool = move in ["idle","walk","defeat"]
			assert(rig.action == (move if held else "idle"))
			assert(rig.facing == direction)
			assert(rig.copies.is_empty())
			assert(rig.get_child_count() == 0)
	print("DJ Prism: 8 directions x 10 animations passed")
	quit()
