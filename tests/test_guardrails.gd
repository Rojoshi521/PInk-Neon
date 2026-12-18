extends SceneTree
const CB = preload("res://scripts/map/cell_builder.gd")
var checks := 0
var failures := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run():
	var workshop = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await process_frame
	var canvas = workshop.canvas
	for kind in ["pad1","ramp3","stairs3","span2"]:
		for turn in 4:
			workshop._new_cell(CB.CellDB.BIG)
			canvas.cell.props = [["rise:"+kind,3,3,1,turn,kind=="span2"]]
			canvas.cell.spot = Vector2(3,3)
			canvas.rebuild()
			canvas.play()
			var p = canvas.player
			p.set_physics_process(false)
			var deck = canvas.built.get_node("Elevation1")
			if not deck.open_below:
				check(p.on_piece==deck,"Invalid spawn on "+kind)
			await physics_frame
			for i in 4:
				var a: Vector2 = deck.to_global(deck.outline[i-1])
				var b: Vector2 = deck.to_global(deck.outline[i])
				var rim := a.lerp(b,.5)
				if deck.edge_height(rim)<8.: continue
				var along := a.direction_to(b)
				var outward := along.orthogonal()
				if outward.dot(rim-deck.global_position)<0.: outward = -outward
				var safe := rim-outward*4.
				p.global_position = safe
				p.on_piece = deck
				p._update_height()
				var initial: float = p.height
				for tick in 90:
					p.velocity = outward*(p.dash_speed if tick<10 else p.sprint_speed)
					p._keep_off_ledges(1./60.)
					p.global_position += p.velocity/60.
					p._update_height()
				check(p.on_piece==deck and is_equal_approx(initial,p.height) and p.global_position.distance_to(safe)<.1,"Dropped or drifted at %s %d/%d"%[kind,turn,i])
				check(p._rail_time>0.,"Missing rail at "+kind)
				p.velocity = outward*145.+along*110.
				p._keep_off_ledges(1./60.)
				check(p.velocity.distance_to(along*110.)<.1,"Jammed along "+kind)
				# Simulate collision recovery shoving the player beyond the rim.
				p.global_position = rim+outward*9.
				p._update_height(safe)
				check(p.global_position==safe and p.on_piece==deck,"Recovery dropped player at "+kind)
				var query := PhysicsRayQueryParameters2D.create(safe,rim+outward*48.,1,[p.get_rid()])
				check(p.get_world_2d().direct_space_state.intersect_ray(query).is_empty(),"Rail blocks sight at "+kind)
			if kind=="pad1":
				var dir := outward_for(deck)
				p.velocity = Vector2.ZERO
				p.set_physics_process(true)
				await process_frame
				Input.action_press("move_right" if dir.x>0 else "move_left",absf(dir.x))
				Input.action_press("move_down" if dir.y>0 else "move_up",absf(dir.y))
				Input.action_press("vault")
				await physics_frame
				await physics_frame
				for key in ["move_left","move_right","move_up","move_down","vault"]:
					Input.action_release(key)
				p.set_physics_process(false)
				# CTRL starts an animated drop. Check the floor after the tween lands.
				for frame in 30:
					if not p._vaulting: break
					await physics_frame
				check(p.on_piece==null and p.height==0.,"Deliberate drop unavailable")
			canvas.stop()
			await physics_frame
	print("Guardrail checks ",checks," failures ",failures)
	quit(int(failures>0))

func outward_for(deck) -> Vector2:
	var a: Vector2 = deck.outline[2]
	var b: Vector2 = deck.outline[3]
	return a.lerp(b,.5).normalized()
