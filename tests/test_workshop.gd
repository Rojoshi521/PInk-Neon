extends SceneTree
## Exercise a temporary workshop file and the same database used by F5.
const DB = preload("res://scripts/map/cell_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const Pieces = preload("res://scripts/map/piece_builder.gd")
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	if not ok:
		failed += 1
		push_error(note)


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e, true)


func _reload() -> void:
	DB._cells.clear()
	DB._by_id.clear()
	DB.all_cells()


func _drag(a: Vector2, b: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = a
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = b
	motion.relative = b - a
	root.push_input(motion, true)
	var release := InputEventMouseButton.new()
	release.position = b
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release, true)


func _offered(id: String, theme: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 879
	for i in 200:
		var pick := Pieces.generate(theme, rng)
		for part in pick.get("cells", []):
			if part.id == id:
				return Pieces.problems(pick).is_empty()
	return false


func _run() -> void:
	var w = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	for i in 5:
		await process_frame
	var c = w.canvas
	print("Palette entries ", c.palette.categories.size(), "  groups ", c.palette.GROUPS.size())
	var count := DB.all_cells().size()
	for group in c.palette.GROUPS:
		var items: Array = c.palette.items(group, "")
		check(not items.is_empty(), "Empty category " + group)
		for key in items:
			var thumb: Node2D = c.palette.thumbnail(key)
			thumb.free()
	for size in w.SIZES:
		w._new_cell(size)
		check(c.built.get_node("Floor").get_child_count() == size.x * size.y, "Wrong floor size")
	var original := DB.get_cell("district/sakura_crossing")
	w._new_cell(original.size, original)
	var old_size: int = original.props.size()
	c.choose("", 0)
	c.erase()
	check(original.props.size() == old_size and c.cell.props.size() == old_size - 1, "Template changed")
	w._new_cell(DB.BIG)
	var card: Control = w.cards.get_child(2)
	_click(card.get_global_rect().get_center())
	check(c.tool == "floor:pink", "Palette clicks do not select a brush")
	_click(c.global_position + c.view.canvas_transform * CB.tile_pos(0,0))
	check(c.cell.special[Vector2i.ZERO] == "pink", "Canvas did not receive floor click")
	c.choose("floor:arrow")
	c.rotate_floor()
	c.fill_floor()
	check(c.cell.turns.size() == 36, "Rotation not recorded")
	c.history()
	check(c.cell.special[Vector2i.ZERO] == "pink", "Undo did not restore painted tile")
	c.history(true)
	check(c.cell.special[Vector2i.ZERO] == "arrow", "Redo did not restore paint")
	c.choose("city:ramen")
	c.click(Vector2(1,1))
	var a: Vector2 = c.global_position + c.view.canvas_transform * CB.tile_pos(1,1)
	var b: Vector2 = c.global_position + c.view.canvas_transform * CB.tile_pos(2,1)
	_drag(a,b)
	check(c.cell.props[0][1] == 2.0, "Dragging did not move terrain")
	c.history()
	check(c.cell.props[0][1] == 1.0, "Undo did not restore the dragged object")
	c.choose("",0)
	c.edit("flip")
	c.edit("smaller")
	c.choose("Streetlamp")
	c.click(Vector2(4,1))
	c.choose("detail:grass")
	c.click(Vector2(1.75,1.75))
	c.choose("start")
	c.click(Vector2(3,3))
	w.names.text = "Workshop check " + str(Time.get_ticks_usec())
	w.save_draft()
	var path: String = w.file_path
	var id: String = c.cell.id
	if not path.begins_with("res://cells/my_workshop_check") or not FileAccess.file_exists(path):
		push_error("Draft save failed or unexpected path " + path)
		quit(1)
		return
	_reload()
	check(DB.all_cells().size() == count, "Draft leaked into runs")
	w._new_cell(DB.S3)
	w._open_file(path)
	check(c.cell.id == id and c.cell.props.size() == 3, "Did not reload the draft")
	check(c.cell.turns.size() == 36 and c.cell.props[0][6], "Lost floor rotation or mirror")
	w._toggle_play()
	var before: Vector2 = c.player.global_position
	Input.action_press("move_right")
	for i in 10:
		await physics_frame
	Input.action_release("move_right")
	check(c.player.global_position.x > before.x, "Player could not walk")
	w._toggle_play()
	await w._publish()
	print(w.status.text)
	_reload()
	var live := DB.get_cell(id)
	check(not live.is_empty(), "Published cell missing")
	if not live.is_empty():
		var piece := {"theme":live.theme,"layout":"landmark","cells":[{"id":id,"at":Vector2i.ZERO}]}
		check(Pieces.problems(piece).is_empty(), "Generated piece has problems")
		check(_offered(id, live.theme), "Published cell was never offered")
		var playable := Pieces.build(piece, 347)
		check(playable.find_child("Ramen1",true,false) != null, "Art was randomized")
		playable.free()
		c.choose("start")
		c.click(Vector2(1,1))
		w.save_draft()
		_reload()
		check(DB.get_cell(id).spot == Vector2(3,3), "Edit changed live version")
		await w._publish()
		check(w._dialog and w._dialog.visible, "Blocked start passed validation")
		if w._dialog:
			w._dialog.hide()
		_reload()
		check(DB.get_cell(id).spot == Vector2(3,3), "Bad update overwrote live version")
		w._withdraw()
		_reload()
		check(DB.get_cell(id).is_empty() and FileAccess.file_exists(path), "Removal failed")
	for dim in [DB.S3, DB.LI, DB.LJ]:
		w._new_cell(dim)
		w.file_path = path
		c.choose("Betty")
		c.click(Vector2.ZERO)
		await w._publish()
		_reload()
		check(_offered(c.cell.id, "alley"), "Cannot join small cell " + str(dim))
	DirAccess.remove_absolute(path)
	print("Workshop checks finished with %d failures" % failed)
	quit(1 if failed else 0)
