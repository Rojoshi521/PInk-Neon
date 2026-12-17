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
var _ghost: Node2D
var _turns := 0
var _wall_from := NOWHERE
var _preview_shapes := []
var repeat_placement := false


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
	if _ghost:
		_ghost.free()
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
	var arena := cell.has("boss")
	var center := (bounds[0] + bounds[2]) * .5 - Vector2(0, 166 if arena else 132)
	var scale_by := minf((size.x - 60) / (bounds[1].x - bounds[3].x + (182 if arena else 130)),
		(size.y - 44) / (bounds[2].y - bounds[0].y + (628 if arena else 350))) * _zoom
	view.canvas_transform = Transform2D(0, Vector2.ONE * scale_by, 0, size * .5 - center * scale_by + _pan)
	_redraw()


func _redraw() -> void:
	lines.queue_redraw()
	overlay.queue_redraw()
	if _ghost:
		var tier := _pick_level(tool,_hover)
		_ghost.visible = (_inside(_hover) or tier > 0) and not player
		_ghost.position = _pos(Vector2(_tile(_hover)) if tool.begins_with("floor:") else _point(_hover)) - Vector2.DOWN * tier * CB.Elevation.STEP


func set_base_level(level: int) -> void:
	if player or cell.size != DB.BIG or level == cell.get("base_level",0):
		return
	for pr in cell.props:
		if pr[0].begins_with(CB.Elevation.PREFIX) and level + int(pr[0].right(1)) > CB.Elevation.MAX_LEVEL:
			hint.emit("Lower the terrain first. The highest surface must be L6 or below.")
			changed.emit()
			return
	_remember()
	cell.base_level = level
	rebuild()
	hint.emit("Editing relative to L%d. Playtest to see the raised floor." % level)


func rebuild(raised := false) -> void:
	if built:
		built.free()
	# Edit in floor-local coordinates so pointer placement, grid and undo
	# use the same plane. Playtest builds the real district at world height.
	var preview := cell.duplicate()
	if not raised:
		preview.erase("base_level")
	built = CB.build(preview)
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
	_wall_from = NOWHERE
	tool = key
	selected = index
	_turns = 0
	_dragging = false
	_painting = false
	_stroke = false
	_preview()
	changed.emit()


static func modular(key: String) -> bool:
	return key.begins_with(CB.Kit.PREFIX) or key.begins_with(CB.Elevation.PREFIX)


static func footprint(key: String, turns: int) -> Vector2:
	return CB.Kit.footprint(key, turns) if key.begins_with(CB.Kit.PREFIX) else CB.Elevation.footprint(key, turns)


func _brush_prop() -> Array:
	var pr: Array = palette.templates[tool].duplicate()
	if modular(tool):
		pr[4] = _turns
	elif _turns:
		_turn_prop(pr)
	return pr


func _preview() -> void:
	_preview_shapes.clear()
	if _ghost:
		_ghost.free()
	if tool.begins_with("floor:"):
		_ghost = CB.Ground.tile(tool.substr(6), Vector2.ZERO, _turns)
	elif modular(tool):
		_ghost = CB.Kit.new() if tool.begins_with(CB.Kit.PREFIX) else CB.Elevation.new()
		_ghost.setup(tool, _turns)
	elif tool in palette.templates:
		# A drawing only. Never register a second collision body or lamp.
		var sample := cell.duplicate()
		var pr := _brush_prop()
		pr[1] = 3.0
		pr[2] = 3.0
		sample.props = [pr]
		sample.size = DB.BIG
		var temp := CB.build(sample)
		_ghost = Node2D.new()
		for sprite in temp.find_children("Sprite*", "Sprite2D", true, false) + temp.find_children("Detail", "Sprite2D", true, false):
			var copy := sprite.duplicate(0) as Sprite2D
			copy.position = sprite.global_position - CB.tile_pos(3, 3)
			_ghost.add_child(copy)
		# Working lights mirror their slices in _ready, after this preview is built.
		if pr[0] in CB.LIGHT_PROPS + ["LampOff"] and pr[4]:
			_ghost.scale.x = -1
		for cp in temp.find_children("*","CollisionPolygon2D",true,false):
			var body := cp.get_parent() as StaticBody2D
			if body and body.collision_layer & (1 | CB.WalkableScript.GROUND_BLOCK_LAYER):
				var polygon: PackedVector2Array = cp.global_transform * cp.polygon
				_preview_shapes.append(Transform2D(0,-CB.tile_pos(3,3)) * polygon)
		temp.free()
	if _ghost:
		_ghost.modulate.a = .67
		_ghost.z_index = 15
		view.add_child(_ghost)
	_redraw()


func _inside(t: Vector2) -> bool:
	return Rect2(Vector2(-.5,-.5), Vector2(cell.size)).has_point(t)


func _pick_level(key: String, t: Vector2) -> int:
	if key not in CB.LIGHT_PROPS or Input.is_key_pressed(KEY_ALT):
		return 0
	return CB.Elevation.deck_at(cell.props,t,true)


func _handle(pr: Array) -> Vector2:
	return _pos(_anchor(pr)) - Vector2.DOWN * CB.light_level({"props":cell.props},pr) * CB.Elevation.STEP


func _point(t: Vector2) -> Vector2:
	var key: String = cell.props[selected][0] if selected >= 0 else tool
	var tier := _pick_level(key,t)
	if tier > 0:
		var base := t + Vector2.ONE * (tier * CB.Elevation.STEP / CB.TILE_W)
		var snapped := base.snapped(Vector2.ONE * snap) if snap > 0 else base
		return snapped if CB.Elevation.deck_at(cell.props,snapped) == tier else base
	if modular(key):
		var turns: int = cell.props[selected][4] if selected >= 0 else _turns
		return _deck_point(t, key, turns)
	if snap > 0:
		t = t.snapped(Vector2.ONE * snap)
	# Keep the visible base and the unclipped collision together at the rim.
	if key.begins_with("city:"):
		var pr: Array = cell.props[selected] if selected >= 0 else _brush_prop()
		var half := CB.city_span(pr) * .5
		return t.clamp(half-Vector2(.5,.5), Vector2(cell.size)-Vector2(.5,.5)-half)
	return t.clamp(Vector2(-.5,-.5), Vector2(cell.size) - Vector2(.5,.5))


func _deck_point(t: Vector2, key: String, turns: int) -> Vector2:
	var span := footprint(key, turns)
	var margin := (span - Vector2.ONE) * .5
	# Snap the edges, so odd and even widths meet on the same grid.
	if snap > 0 and key.begins_with(CB.Kit.PREFIX):
		t = t.snapped(Vector2.ONE * snap)
	elif snap > 0:
		t = (t - margin).snapped(Vector2.ONE * snap) + margin
	return t.clamp(margin, Vector2(cell.size) - Vector2.ONE - margin)


func _tile(t: Vector2) -> Vector2i:
	return Vector2i((t + Vector2(.5,.5)).floor())


func _pos(t: Vector2) -> Vector2:
	return CB.tile_pos(t.x, t.y)


func _anchor(pr: Array) -> Vector2:
	if pr[0] == "Block":
		return Vector2(pr[1]+pr[3],pr[2]+pr[4])*.5
	return Vector2(pr[1],pr[2])


func _target(t: Vector2) -> int:
	# Handles win over tall art in front of them. For artwork use frontmost
	# sprites first, consistent with the y-sorted scene.
	var best := -1
	var distance := 19.0 / view.canvas_transform.x.x
	for i in cell.props.size():
		var d := _handle(cell.props[i]).distance_to(_pos(t))
		if d <= distance:
			best = i
			distance = d
	if best >= 0:
		return best
	for i in range(cell.props.size()-1,-1,-1):
		var pr: Array = cell.props[i]
		if pr[0] == "Block" and Rect2(pr[1],pr[2],pr[3]-pr[1],pr[4]-pr[2]).has_point(t):
			return i
	var front := -INF
	for child in built.get_children() + built.get_node("Decals").get_children():
		if not child.has_meta("prop_index"):
			continue
		var sprite = child if child is Sprite2D else child.get_node_or_null("Sprite")
		if not sprite:
			continue
		var local: Vector2 = sprite.to_local(_pos(t))
		if sprite is CB.Elevation or sprite is CB.Kit:
			if not sprite.contains_point(local):
				continue
		elif not sprite.get_rect().has_point(local):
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
				if _wall_from != NOWHERE:
					_finish_wall()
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
				if event.shift_pressed and can_rotate():
					rotate_terrain(-1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1)
					return
				_zoom = clampf(_zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15), .6, 3.5)
				_transform_view()
				_pan += event.position - view.canvas_transform * _pos(_hover)
				_transform_view()
			MOUSE_BUTTON_LEFT:
				click(_hover, event.shift_pressed or (repeat_placement and tool != "start"))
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
		if selected >= 0:
			_dragging = true
			_drag_offset = CB.tile_of(_handle(cell.props[selected])) - t
		return
	if not _inside(t) and _pick_level(tool,t) == 0:
		hint.emit("Place the base inside the cell outline.")
		return
	if tool == "wall":
		_wall_from = _point(t)
		_redraw()
		return
	if tool.begins_with("floor:"):
		_painting = true
		_paint(_tile(t))
		return
	if modular(tool) and not _fits(tool, _turns):
		return
	var point := _point(t)
	_remember()
	if tool == "start":
		if repeat and cell.has("boss"):
			cell.boss_spot = point
		else:
			cell.spot = point
		choose("")
	else:
		var pr := _brush_prop()
		pr[1] = point.x
		pr[2] = point.y
		if tool in CB.LIGHT_PROPS:
			pr.append(_pick_level(tool,t))
		cell.props.append(pr)
		if not repeat:
			choose("", cell.props.size() - 1)
	rebuild()


func _wall_rect() -> Rect2:
	var end := _point(_hover)
	var a := _wall_from.min(end)
	var b := _wall_from.max(end)
	var thick := maxf(.125,snap)
	if a == b:
		a = (a - Vector2(.5,.125)).clamp(Vector2(-.5,-.5),Vector2(cell.size)-Vector2(1.5,.75))
		b = a + Vector2(1,.25)
	else:
		for axis in 2:
			if b[axis]-a[axis] < thick:
				a[axis] = clampf(a[axis] - thick*.5,-.5,cell.size[axis]-.5-thick)
				b[axis] = a[axis]+thick
	return Rect2(a,b-a)


func _finish_wall() -> void:
	var rect := _wall_rect()
	_remember()
	cell.props.append(["Block",rect.position.x,rect.position.y,rect.end.x,rect.end.y])
	choose("", cell.props.size()-1)
	rebuild()


func _move_to(point: Vector2) -> void:
	var pr: Array = cell.props[selected]
	if pr[0] == "Block":
		var half := Vector2(pr[3]-pr[1],pr[4]-pr[2])*.5
		point = point.clamp(half-Vector2(.5,.5),Vector2(cell.size)-Vector2(.5,.5)-half)
	var tier := _pick_level(pr[0],_hover + _drag_offset)
	var old := CB.light_level({"props":cell.props},pr)
	if _anchor(pr).is_equal_approx(point) and old == tier:
		return
	if not _stroke:
		_remember()
		_stroke = true
	# During free dragging, move the current sprites and their shadows as
	# a unit. Rebuild clipped collision only once on mouse release.
	var delta := _pos(point) - _pos(_anchor(pr))
	if pr[0] in CB.LIGHT_PROPS:
		delta.y += (old - tier) * CB.Elevation.STEP
		if pr.size() == 5:
			pr.append(tier)
		else:
			pr[5] = tier
	for child in built.get_children() + built.get_node("Decals").get_children():
		if child.get_meta("prop_index", -1) == selected:
			child.position += delta
	if pr[0] == "Block":
		var d := point - _anchor(pr)
		pr[1] += d.x
		pr[2] += d.y
		pr[3] += d.x
		pr[4] += d.y
	else:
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


func rotate_floor(direction := 1) -> void:
	_turns = posmod(_turns + direction, 4)
	_preview()
	hint.emit("Floor brush rotated to %d°." % (_turns * 90))


func can_rotate() -> bool:
	return tool.begins_with("floor:") or tool in palette.templates or selected >= 0


func _fits(key: String, turns: int) -> bool:
	if key.begins_with(CB.Elevation.PREFIX) and cell.get("base_level",0) + int(key.right(1)) > CB.Elevation.MAX_LEVEL:
		hint.emit("This piece would rise above L6. Choose a shorter piece or lower the base floor.")
		return false
	var span := footprint(key, turns)
	if span.x > cell.size.x or span.y > cell.size.y:
		hint.emit("This piece needs more space. Rotate it or choose a larger cell.")
		return false
	return true


func rotate_terrain(direction := 1) -> void:
	if player or busy or not can_rotate():
		return
	if tool.begins_with("floor:"):
		rotate_floor(direction)
	elif tool in palette.templates:
		_turns = posmod(_turns + direction, 4) if modular(tool) else 1 - _turns
		_preview()
		hint.emit("Facing changed. Press R to turn again.")
	else:
		edit("flip", direction)


static func _turn_prop(pr: Array, direction := 1) -> void:
	if modular(pr[0]):
		pr[4] = posmod(pr[4] + direction,4)
	elif pr[0].begins_with("city:"):
		if pr.size() == 6:
			pr.append(false)
		pr[6] = not pr[6]
		pr[4] = Vector2(pr[4].y, pr[4].x)
	else:
		pr[4] = not pr[4]


func erase() -> void:
	if selected < 0:
		return
	_remember()
	cell.props.remove_at(selected)
	selected = -1
	_dragging = false
	rebuild()


func edit(action: String, direction := 1) -> void:
	if selected < 0:
		return
	var pr: Array = cell.props[selected]
	var what: String = pr[0]
	if what == "Block":
		if action == "flip":
			var ext := Vector2(pr[4]-pr[2],pr[3]-pr[1])*.5
			if ext.x*2 > cell.size.x or ext.y*2 > cell.size.y:
				hint.emit("This collision box is too long to rotate here.")
				return
			_remember()
			var center := _anchor(pr).clamp(ext-Vector2(.5,.5),Vector2(cell.size)-ext-Vector2(.5,.5))
			cell.props[selected] = ["Block",center.x-ext.x,center.y-ext.y,center.x+ext.x,center.y+ext.y]
			rebuild()
		return
	if action == "collision":
		if not CB.can_toggle(what):
			return
		_remember()
		if CB.scenery_only(pr):
			pr.pop_back()
		else:
			if what.begins_with("city:") and pr.size() == 6:
				pr.append(false)
			pr.append({"scenery":true})
		rebuild()
		return
	var city := what.begins_with("city:")
	var detail := what.begins_with("detail:")
	if modular(what):
		if action in ["smaller", "larger"]:
			return
		if action == "flip" and not _fits(what, (pr[4] + 1) % 4):
			return
	_remember()
	match action:
		"underpass":
			if pr.size() == 5:
				pr.append(true)
			else:
				pr[5] = not pr[5]
		"copy":
			var copy := pr.duplicate()
			var to := _point(_anchor(pr) + Vector2(.5, .5))
			copy[1] = to.x
			copy[2] = to.y
			cell.props.append(copy)
			selected = cell.props.size() - 1
		"flip":
			_turn_prop(pr, direction)
			if modular(what) or city:
				var point := _point(_anchor(pr))
				pr[1] = point.x
				pr[2] = point.y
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
	if cell.get("base_level",0) > 0:
		rebuild(true)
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
	if cell.has("boss"):
		DB.BossCells.preview(cell,built)
		rim = built.get_node("Rim")
	elif cell.size == DB.BIG:
		rim = preload("res://scripts/map/city_rim.gd").new()
		rim.z_index = -8
		rim.corners = CB.outline(cell.size)
		rim.style = rim.Border.style(cell)
		rim.position.y = -cell.get("base_level",0)*CB.Elevation.STEP
		view.add_child(rim)
	boundary = Grid.ring_body(Vector2i.ZERO, cell.size)
	world.add_child(boundary)
	player = load("res://scenes/player.tscn").instantiate()
	player.set_meta("workshop_test", true)
	player.get_node("Camera2D").enabled = false
	player.position = _pos(cell.spot)
	world.add_child(player)
	# Spawn on solid decks before the first physics tick can push the
	# player out of their ground blockers. Suspended spans allow a street start.
	var highest := -1.
	for piece in built.get_children():
		if not piece.is_in_group("walkable") or piece.open_below: continue
		var rise: float = piece.height_at(player.global_position)
		if rise>highest:
			highest = rise
			player.on_piece = piece
	player._update_height()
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
	if grid and sz == DB.BIG:
		for i in 4:
			var center := DB.Network.midpoint(i)
			var half: Vector2 = DB.Network.AXES[i].orthogonal() * .5
			lines.draw_line(_pos(center - half), _pos(center + half), CYAN, 9, true)


func _draw_overlay() -> void:
	if cell.is_empty() or player or not is_instance_valid(built):
		return
	var tr := view.canvas_transform
	if _wall_from != NOWHERE:
		var rect := _wall_rect()
		var border := PackedVector2Array()
		for corner in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),rect.position]:
			border.append(tr * _pos(corner))
		overlay.draw_colored_polygon(border.slice(0,4),Color(PINK,.35))
		overlay.draw_polyline(border,PINK,3,true)
	elif not tool.is_empty() and (_inside(_hover) or _pick_level(tool,_hover) > 0):
		var point := Vector2(_tile(_hover)) if tool.begins_with("floor:") else _point(_hover)
		var diamond := Transform2D(0,_pos(point)) * CB.outline(Vector2i.ONE)
		if _ghost is CB.Elevation or _ghost is CB.Kit:
			diamond = _ghost.transform * _ghost.base
		var tier := _pick_level(tool,_hover)
		if tier > 0:
			var mark := tr * _ghost.position
			overlay.draw_circle(mark,15,Color("101221"))
			overlay.draw_string(ThemeDB.fallback_font,mark+Vector2(-10,5),"L%d" % tier,HORIZONTAL_ALIGNMENT_CENTER,20,15,CYAN)
		elif not _preview_shapes.is_empty():
			for shape in _preview_shapes:
				var edges: PackedVector2Array = tr * _ghost.transform * shape
				overlay.draw_colored_polygon(edges, Color(CYAN,.25))
				edges.append(edges[0])
				overlay.draw_polyline(edges,CYAN,2,true)
		else:
			overlay.draw_colored_polygon(tr * diamond, Color(.2,.96,1,.20))
		diamond.append(diamond[0])
		if _preview_shapes.is_empty():
			overlay.draw_polyline(tr * diamond, CYAN, 2, true)
	if grid and cell.size == DB.BIG:
		var base: int = cell.get("base_level",0)
		var code := DB.Network.measure(cell.props,PackedStringArray(),base)
		for i in 4:
			var level := int(code[i])
			if level == 0:
				continue
			var edge := DB.Network.midpoint(i)
			var dir: Vector2 = DB.Network.AXES[i]
			var p := tr * (_pos(edge) - Vector2.DOWN * CB.Elevation.STEP * (level-base))
			var label := p + _pos(dir).normalized() * 31
			var ink: Color = CB.Elevation.LIGHTS[level-1]
			overlay.draw_line(p,label,ink,2,true)
			overlay.draw_circle(label,16,Color("101221"))
			overlay.draw_arc(label,16,0,TAU,32,ink,1.5,true)
			overlay.draw_string(ThemeDB.fallback_font,label+Vector2(-10,5),"L%d" % level,HORIZONTAL_ALIGNMENT_CENTER,20,15,ink)
	if solids or selected >= 0 or tool == "wall" or cell.props.any(func(p): return p[0] == "Block"):
		for child in built.get_children():
			var index: int = child.get_meta("prop_index",-1)
			if index < 0 or (not solids and selected != index and cell.props[index][0] != "Block" and tool != "wall"):
				continue
			if child is CB.WalkableScript and child.modular and not _dragging:
				if index == selected:
					var ring: PackedVector2Array = tr * child.global_transform * child.get_node("Sprite").top
					ring.append(ring[0])
					overlay.draw_polyline(ring, CYAN, 2, true)
				for edge in child.connections.values():
					var at_edge: Vector2 = tr * (edge - Vector2.DOWN * child.edge_height(edge))
					overlay.draw_circle(at_edge, 8, Color("101221"))
					overlay.draw_circle(at_edge, 5, CYAN)
			for cp in child.find_children("*", "CollisionPolygon2D", true, false):
				var body := cp.get_parent() as StaticBody2D
				if not body or not (body.collision_layer & (1 | CB.WalkableScript.GROUND_BLOCK_LAYER)):
					continue
				var poly: PackedVector2Array = tr * cp.global_transform * cp.polygon
				if poly.size() < 3:
					continue
				var c := CYAN if index == selected else PINK
				overlay.draw_colored_polygon(poly, Color(c, .24))
				poly.append(poly[0])
				overlay.draw_polyline(poly, c, 2.0, true)
	for k in cell.props.size():
		var p: Vector2 = tr * _handle(cell.props[k])
		if grid or k == selected:
			overlay.draw_circle(p, 9 if k == selected else 6, Color("101221"))
			overlay.draw_circle(p, 6 if k == selected else 3, CYAN if k == selected else Color("f5c6ea"))
	if cell.has("boss"):
		var marker: Vector2 = tr * _pos(cell.boss_spot)
		overlay.draw_circle(marker,15,Color("40152c"))
		overlay.draw_arc(marker,14,0,TAU,32,PINK,2,true)
		overlay.draw_string(ThemeDB.fallback_font,marker+Vector2(-6,6),"B",HORIZONTAL_ALIGNMENT_LEFT,-1,16,PINK)
	var at: Vector2 = tr * _pos(cell.spot)
	overlay.draw_circle(at, 15, Color("113645"))
	overlay.draw_arc(at, 14, 0, TAU, 32, CYAN, 2, true)
	overlay.draw_colored_polygon(PackedVector2Array([at+Vector2(-4,-7), at+Vector2(7,0), at+Vector2(-4,7)]), CYAN)
