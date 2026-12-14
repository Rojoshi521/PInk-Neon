extends SceneTree

const CB = preload("res://scripts/map/cell_builder.gd")
var failed := 0
var trips := 0


func _initialize():
	call_deferred("_run")


func _run():
	var workshop = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await process_frame
	var canvas = workshop.canvas
	for turn in 4:
		var axis: Vector2 = CB.Elevation.AXES[turn]
		var center := Vector2(3,3)
		var deck := center + axis * 1.5
		for kind in ["ramp2","stairs2"]:
			workshop._new_cell(CB.CellDB.BIG)
			canvas.cell.props = [["rise:"+kind,3,3,1,turn],["rise:tower2",deck.x,deck.y,1,turn]]
			canvas.rebuild()
			for side in [-1,1]:
				for sign_dir in [-1,1]:
					var travel := axis * float(sign_dir)
					var offset := travel.orthogonal() * float(side)
					canvas.cell.spot = center - travel * 1.42 + offset * .62
					canvas.play()
					await physics_frame
					var actor = canvas.player
					if sign_dir < 0:
						actor.on_piece = canvas.built.get_node("Elevation2")
						actor._update_height()
					var ramp = canvas.built.get_node("Elevation1")
					var across := CB.tile_pos(offset.x,offset.y).normalized()
					var near_end := center - travel * 1.2
					var at := CB.tile_pos(near_end.x,near_end.y)
					if ramp._approach(at,across,actor.height) > 0. or ramp._approach(at,-across,actor.height) > 0.:
						failed += 1
						push_error("Caught a player passing the entrance")
					# Single-key input aimed diagonally across the entrance in tile space.
					var input := travel - offset
					var dir := CB.tile_pos(input.x,input.y).normalized()
					var key := ("move_right" if dir.x > 0 else "move_left") if dir.x else ("move_down" if dir.y > 0 else "move_up")
					Input.action_press(key)
					var crossed := false
					for frame in 230:
						await physics_frame
						var progress := (CB.tile_of(actor.position) - center).dot(travel)
						if progress > 1.01 and is_equal_approx(actor.height,108. if sign_dir > 0 else 0.):
							crossed = true
							break
					Input.action_release(key)
					trips += 1
					if not crossed:
						failed += 1
						push_error("Missed %s turn %d side %d travel %d at %s" % [kind,turn,side,sign_dir,CB.tile_of(actor.position)])
					canvas.stop()
					await physics_frame
	print("Angled approaches ",trips," failures ",failed)
	quit(int(failed > 0))
