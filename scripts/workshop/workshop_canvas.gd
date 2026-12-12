extends Control
## The canvas uses a private world at game scale. Only the view is zoomed,
## so collision polygons, the playtest and the exit survey share coordinates.
const CB = preload("res://scripts/map/cell_builder.gd")
const DB = CB.CellDB
const Grid = preload("res://tests/floor_grid.gd")
const Palette = preload("res://scripts/workshop/terrain_palette.gd")
const CYAN := Color("59eadf")
const PINK := Color("ff60b1")
const NOWHERE := Vector2(-999, -999)

signal changed
signal hint(message: String)

var palette := Palette.new()
var cell := {}
var view := SubViewport.new()
var world := Node2D.new()
var built: Node2D
var lines := Node2D.new()
var overlay := Control.new()
var player: CharacterBody2D
var boundary: StaticBody2D
var rim: Node2D
var stations: CanvasLayer
var previous_augments: Array
var busy := false
var selected := -1
var tool := ""
var snap := .25
var grid := true
var solids := false
var dirty := false
var undo_stack := []
var redo_stack := []
var _zoom := 1.0
var _pan := Vector2.ZERO
var _hover := NOWHERE
var _drag_offset := Vector2.ZERO
var _dragging := false
var _stroke := false
var _painting := false
var _ghost: Sprite2D
var _turns := 0


func _ready() -> void:
	clip_contents = true
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(container)
	container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	view.world_2d = World2D.new()
	view.transparent_bg = true
	container.add_child(view)
	world.y_sort_enabled = true
	world.set_script(preload("res://scripts/occlusion_fader.gd"))
	view.add_child(world)
	lines.z_index = -6
	view.add_child(lines)
	lines.draw.connect(_draw_grid)
	add_child(overlay)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	resized.connect(_transform_view)
	mouse_exited.connect(func(): _hover = NOWHERE; _redraw())


func open(layout: Dictionary) -> void:
	cell = layout.duplicate(true)
	undo_stack.clear()
	redo_stack.clear()
	dirty = false
	selected = -1
	tool = ""
	_dragging = false
	_painting = false
	_hover = NOWHERE
	fit()
	rebuild()


func fit() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_transform_view()


func _transform_view() -> void:
	if cell.is_empty() or size.x <= 0 or size.y <= 0:
		return
	var bounds := CB.outline(cell.size)
	var center := (bounds[0] + bounds[2]) * .5 - Vector2(0, 132)
	var scale_by := minf((size.x - 60) / (bounds[1].x - bounds[3].x + 130),
		(size.y - 44) / (bounds[2].y - bounds[0].y + 350)) * _zoom
	view.canvas_transform = Transform2D(0, Vector2.ONE * scale_by, 0, size * .5 - center * scale_by + _pan)
	_redraw()


func _redraw() -> void:
	lines.queue_redraw()
	overlay.queue_redraw()
	if _ghost:
		_ghost.visible = _inside(_hover) and not player
		_ghost.position = _pos(_point(_hover))


func rebuild() -> void:
	if built:
		built.free()
	built = CB.build(cell)
	world.add_child(built)
	world.rescan()
	_redraw()
	changed.emit()


func _remember() -> void:
	undo_stack.append(cell.duplicate(true))
	if undo_stack.size() > 80:
		undo_stack.pop_front()
	redo_stack.clear()
	dirty = true


func history(redo := false) -> void:
	var source := redo_stack if redo else undo_stack
	if source.is_empty():
		return
	var dest := undo_stack if redo else redo_stack
	dest.append(cell)
	cell = source.pop_back()
	dirty = true
	choose("")
	rebuild()


func choose(key: String, index := -1) -> void:
	tool = key
	selected = index
	_turns = 0
	_dragging = false
	_painting = false
	_stroke = false
	if _ghost:
		_ghost.free()
	if key in palette.templates:
		# A drawing only. Never register a second collision body or lamp.
		var sample := cell.duplicate()
		var pr: Array = palette.templates[key].duplicate()
		pr[1] = 1.0
		pr[2] = 1.0
		sample.props = [pr]
		sample.size = DB.S3
		var temp := CB.build(sample)
		var sprite := temp.find_child("Sprite", true, false) as Sprite2D
		if not sprite:
			sprite = temp.find_child("Detail", true, false) as Sprite2D
		if sprite:
			_ghost = sprite.duplicate(0)
			_ghost.modulate.a = .67
			_ghost.z_index = 15
			view.add_child(_ghost)
		temp.free()
	_redraw()
	changed.emit()


func _inside(t: Vector2) -> bool:
	return Rect2(Vector2(-.5,-.5), Vector2(cell.size)).has_point(t)


func _point(t: Vector2) -> Vector2:
	if snap > 0:
		t = t.snapped(Vector2.ONE * snap)
	return t.clamp(Vector2(-.5,-.5), Vector2(cell.size) - Vector2(.5,.5))


func _tile(t: Vector2) -> Vector2i:
	return Vector2i((t + Vector2(.5,.5)).floor())


func _pos(t: Vector2) -> Vector2:
	return CB.tile_pos(t.x, t.y)


func _anchor(pr: Array) -> Vector2:
	return Vector2(pr[1],pr[2])


func _target(t: Vector2) -> int:
	# Handles win over tall art in front of them. For artwork use frontmost
	# sprites first, consistent with the y-sorted scene.
	var best := -1
	var distance := 19.0 / view.canvas_transform.x.x
	for i in cell.props.size():
		var d := _pos(_anchor(cell.props[i])).distance_to(_pos(t))
		if d <= distance:
			best = i
			distance = d
	if best >= 0:
		return best
	var front := -INF
	for child in built.get_children() + built.get_node("Decals").get_children():
		if not child.has_meta("prop_index"):
			continue
		var sprite := child as Sprite2D if child is Sprite2D else child.get_node_or_null("Sprite") as Sprite2D
		if not sprite or not sprite.get_rect().has_point(sprite.to_local(_pos(t))):
			continue
		var depth: float = child.global_position.y if child.get_parent() == built else -10000
		if depth >= front:
			front = depth
			best = child.get_meta("prop_index")
	return best


func _gui_input(event: InputEvent) -> void:
	if busy or player or cell.is_empty():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan += event.relative
			_transform_view()
		_hover = CB.tile_of(view.canvas_transform.affine_inverse() * event.position)
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _dragging:
				_move_to(_point(_hover + _drag_offset))
			elif _painting and _inside(_hover):
				_paint(_tile(_hover))
		_redraw()
	if event is InputEventMouseButton:
		_hover = CB.tile_of(view.canvas_transform.affine_inverse() * event.position)
		if not event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if _dragging and _stroke:
					rebuild()
				_dragging = false
				_painting = false
				_stroke = false
			return
		if get_viewport().gui_get_focus_owner():
			get_viewport().gui_release_focus()
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = clampf(_zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15), .6, 3.5)
				_transform_view()
				_pan += event.position - view.canvas_transform * _pos(_hover)
				_transform_view()
			MOUSE_BUTTON_LEFT:
				click(_hover, event.shift_pressed)
			MOUSE_BUTTON_RIGHT:
				if tool.is_empty():
					selected = _target(_hover)
					erase()
				else:
					choose("")


func click(t: Vector2, repeat := false) -> void:
	_stroke = false
	if tool.is_empty():
		choose("", _target(t))
		if selected >= 0 and cell.props[selected][0] != "Block":
			_dragging = true
			_drag_offset = _anchor(cell.props[selected]) - t
		return
	if not _inside(t):
		hint.emit("Place the base inside the cell outline.")
		return
	if tool.begins_with("floor:"):
		_painting = true
		_paint(_tile(t))
		return
	var point := _point(t)
	_remember()
	if tool == "start":
		cell.spot = point
		choose("")
	else:
		var pr: Array = palette.templates[tool].duplicate()
		pr[1] = point.x
		pr[2] = point.y
		cell.props.append(pr)
		if not repeat:
			choose("", cell.props.size() - 1)
	rebuild()


func _move_to(point: Vector2) -> void:
	var pr: Array = cell.props[selected]
	if _anchor(pr).is_equal_approx(point):
		return
	if not _stroke:
		_remember()
		_stroke = true
	# During free dragging, move the current sprites and their shadows as
	# a unit. Rebuild clipped collision only once on mouse release.
	var delta := _pos(point) - _pos(_anchor(pr))
	for child in built.get_children() + built.get_node("Decals").get_children():
		if child.get_meta("prop_index", -1) == selected:
			child.position += delta
	pr[1] = point.x
	pr[2] = point.y


func _paint(tile: Vector2i, fill := false) -> void:
	if cell.special.get(tile) == tool.substr(6) and cell.turns.get(tile,0) == _turns:
		return
	if not _stroke:
		_remember()
		_stroke = true
	cell.special[tile] = tool.substr(6)
	if _turns:
		cell.turns[tile] = _turns
	else:
		cell.turns.erase(tile)
	if not fill:
		rebuild()


func fill_floor() -> void:
	if not tool.begins_with("floor:"):
		return
	_stroke = false
	for j in cell.size.y:
		for i in cell.size.x:
			_paint(Vector2i(i,j), true)
	_stroke = false
	rebuild()


func rotate_floor() -> void:
	_turns = (_turns + 1) % 4
	hint.emit("Floor brush rotated to %d°." % (_turns * 90))


func erase() -> void:
	if selected < 0:
		return
	_remember()
	cell.props.remove_at(selected)
	selected = -1
	_dragging = false
	rebuild()


func edit(action: String) -> void:
	if selected < 0:
		return
	var pr: Array = cell.props[selected]
	var what: String = pr[0]
	if what == "Block":
		return
	var city := what.begins_with("city:")
	var detail := what.begins_with("detail:")
	_remember()
	match action:
		"copy":
			var copy := pr.duplicate()
			var to := _point(_anchor(pr) + Vector2(.5, .5))
			copy[1] = to.x
			copy[2] = to.y
			cell.props.append(copy)
			selected = cell.props.size() - 1
		"flip":
			if city:
				if pr.size() == 6:
					pr.append(false)
				pr[6] = not pr[6]
				pr[4] = Vector2(pr[4].y, pr[4].x)
			else:
				pr[4] = not pr[4]
		"larger", "smaller":
			var factor := 1.12 if action == "larger" else 1.0/1.12
			var pixels := city or detail
			var width := clampf(pr[3] * factor, 24 if pixels else .15, 820 if pixels else 2.0)
			if city:
				pr[4] *= width / pr[3]
			pr[3] = width
	rebuild()


func play() -> void:
	choose("")
	view.get_parent().mouse_filter = MOUSE_FILTER_STOP
	var run := get_node("/root/Run")
	run.new_run()
	run.loadout_done = true
	previous_augments = run.augments
	run.augments = ["spectral_pulse"]
	if cell.props.any(func(pr): return pr[0].begins_with(Palette.Stations.PREFIX)):
		run.scrap = 100
		for id in ["lightborn", "darkwalker", "barrier"]:
			run.add_chip(id)
	if cell.size == DB.BIG:
		rim = preload("res://scripts/map/city_rim.gd").new()
		rim.z_index = -8
		rim.corners = CB.outline(cell.size)
		view.add_child(rim)
	boundary = Grid.ring_body(Vector2i.ZERO, cell.size)
	world.add_child(boundary)
	player = load("res://scenes/player.tscn").instantiate()
	player.set_meta("workshop_test", true)
	player.get_node("Camera2D").enabled = false
	player.position = _pos(cell.spot)
	world.add_child(player)
	built.set_meta("workshop_size", cell.size)
	stations = load("res://scripts/run/station_hub.gd").new()
	add_child(stations)
	stations.setup(player, built)
	fit()
	changed.emit()


func stop() -> void:
	view.get_parent().mouse_filter = MOUSE_FILTER_IGNORE
	stations.free()
	var run := get_node("/root/Run")
	run.augments = previous_augments
	run.new_run()
	if rim:
		rim.free()
	player.free()
	boundary.free()
	for child in world.get_children():
		if child != built:
			child.free()
	rebuild()


func _draw_grid() -> void:
	if cell.is_empty() or player:
		return
	var sz: Vector2i = cell.size
	var line := Color(.69, .78, 1, .24)
	if grid:
		for i in range(1, sz.x):
			lines.draw_line(CB.tile_pos(i-.5,-.5), CB.tile_pos(i-.5,sz.y-.5), line, 1.9, true)
		for j in range(1, sz.y):
			lines.draw_line(CB.tile_pos(-.5,j-.5), CB.tile_pos(sz.x-.5,j-.5), line, 1.9, true)
	var border := CB.outline(sz)
	border.append(border[0])
	lines.draw_polyline(border, Color(.8,.32,.87,.18), 13, true)
	lines.draw_polyline(border, Color("e28cfc"), 3, true)


func _draw_overlay() -> void:
	if cell.is_empty() or player or not is_instance_valid(built):
		return
	var tr := view.canvas_transform
	if _inside(_hover) and not tool.is_empty():
		var point := Vector2(_tile(_hover)) if tool.begins_with("floor:") else _point(_hover)
		var diamond := Transform2D(0,_pos(point)) * CB.outline(Vector2i.ONE)
		overlay.draw_colored_polygon(tr * diamond, Color(.2,.96,1,.20))
		diamond.append(diamond[0])
		overlay.draw_polyline(tr * diamond, CYAN, 2, true)
	if solids or selected >= 0:
		for child in built.get_children():
			var index: int = child.get_meta("prop_index",-1)
			if index < 0 or (not solids and selected != index):
				continue
			for cp in child.find_children("Footprint*", "CollisionPolygon2D", true, false):
				var poly: PackedVector2Array = tr * cp.global_transform * cp.polygon
				if poly.size() < 3:
					continue
				var c := CYAN if index == selected else PINK
				overlay.draw_colored_polygon(poly, Color(c, .24))
				poly.append(poly[0])
				overlay.draw_polyline(poly, c, 2.0, true)
	for k in cell.props.size():
		var p: Vector2 = tr * _pos(_anchor(cell.props[k]))
		if grid or k == selected:
			overlay.draw_circle(p, 9 if k == selected else 6, Color("101221"))
			overlay.draw_circle(p, 6 if k == selected else 3, CYAN if k == selected else Color("f5c6ea"))
	var at: Vector2 = tr * _pos(cell.spot)
	overlay.draw_circle(at, 15, Color("113645"))
	overlay.draw_arc(at, 14, 0, TAU, 32, CYAN, 2, true)
	overlay.draw_colored_polygon(PackedVector2Array([at+Vector2(-4,-7), at+Vector2(7,0), at+Vector2(-4,7)]), CYAN)
