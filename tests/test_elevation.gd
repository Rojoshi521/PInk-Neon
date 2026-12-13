extends SceneTree

const CB = preload("res://scripts/map/cell_builder.gd")
const Elevation = CB.Elevation
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		push_error(note)
		failures += 1


func _run() -> void:
	var workshop = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await process_frame
	var canvas = workshop.canvas
	workshop._new_cell(CB.CellDB.BIG)
	for key in Elevation.catalog():
		canvas.choose(key)
		for turn in 4:
			canvas.click(Vector2(2.5, 2.5), true)
			var surface = canvas.built.get_node("Elevation1")
			_check(surface.get_node("Sprite").top == canvas._ghost.top, "Preview mismatch " + key)
			_check(surface.get_node("GroundBlock").get_child_count() > 0, "Missing collision " + key)
			_check(surface.height_at(surface.to_global(surface.high_point * .999)) > surface.height - 1, "Wrong height " + key)
			canvas.cell.props.clear()
			canvas.rotate_terrain()
	for turn in 4:
		var axis: Vector2 = Elevation.AXES[turn]
		var origin := Vector2(2.5,2.5) - axis * 2.5
		for tier in range(1, 5):
			workshop._new_cell(CB.CellDB.BIG)
			canvas.cell.spot = origin
			var at := origin + axis * ((tier + 1) * .5)
			var end := origin + axis * (tier + 1)
			canvas.cell.props = [["rise:ramp%d" % tier, at.x, at.y, 1, turn],
				["rise:kiosk%d" % tier, end.x, end.y, 1, turn]]
			canvas.rebuild()
			await _traverse(canvas, end, tier)
		workshop._new_cell(CB.CellDB.BIG)
		canvas.cell.spot = origin
		for i in 5:
			var at := origin + axis * (i + 1)
			var key: String = ["stairs1","link2","flight3","join4","pad4"][i]
			canvas.cell.props.append(["rise:" + key, at.x, at.y, 1, turn])
		canvas.rebuild()
		await _traverse(canvas, origin + axis * 5, 4)
	print("Elevation checks finished with %d failures" % failures)
	quit(1 if failures else 0)


func _traverse(canvas, end: Vector2, tier: int) -> void:
	canvas.play()
	await physics_frame
	var player = canvas.player
	var last = canvas.built.get_node("Elevation%d" % canvas.cell.props.size())
	_check(last.route_to(null).size() == canvas.cell.props.size(), "Missing route to ground")
	var start: Vector2 = player.position
	var goal := CB.tile_pos(end.x, end.y)
	for destination in [goal, start]:
		for frame in 420:
			var delta: Vector2 = destination - player.position
			if delta.length() < 10:
				break
			var dir := delta.normalized()
			Input.action_press("move_right", maxf(dir.x, 0))
			Input.action_press("move_left", maxf(-dir.x, 0))
			Input.action_press("move_down", maxf(dir.y, 0))
			Input.action_press("move_up", maxf(-dir.y, 0))
			await physics_frame
		for action in ["move_left","move_right","move_down","move_up"]:
			Input.action_release(action)
		var height := tier * Elevation.STEP if destination == goal else 0.0
		_check(player.position.distance_to(destination) < 10 and is_equal_approx(player.height, height),
			"Route %s missed %s at %s, height %s" % [canvas.cell.props[0],destination,player.position,player.height])
	if tier == 4:
		var horizontal := "move_right" if goal.x > start.x else "move_left"
		var vertical := "move_down" if goal.y > start.y else "move_up"
		Input.action_press(horizontal)
		Input.action_press(vertical)
		for frame in 480:
			if player.on_piece == last:
				break
			await physics_frame
		Input.action_release(horizontal)
		Input.action_release(vertical)
		_check(player.on_piece == last, "Keyboard climb failed %s at %s" % [canvas.cell.props[0],player.position])
	canvas.stop()
