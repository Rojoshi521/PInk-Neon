extends Control
## Run Cell_Workshop.tscn with F6. The game menu never opens this tool.
const Canvas = preload("res://scripts/workshop/workshop_canvas.gd")
const Palette = Canvas.Palette
const DB = Canvas.DB
const Design = DB.Design
const Survey = preload("res://scripts/map/cell_survey.gd")
const Pieces = preload("res://scripts/map/piece_builder.gd")
const SIZES := [DB.S3, DB.LI, DB.LJ, DB.BIG]
const SHAPES := ["3 × 3    Square", "6 × 3    Long right", "3 × 6    Long left", "7 × 7    Full piece"]
const PANEL := Color("1b1b2c")
const DARK := Color("10101e")
const TEXT := Color("f7f4ff")
const DIM := Color("b5b4cf")
const PINK := Color("ff69b0")
const MINT := Color("61e6db")

var canvas := Canvas.new()
var design := Design.new()
var file_path := ""
var names := LineEdit.new()
var search := LineEdit.new()
var groups := OptionButton.new()
var themes := OptionButton.new()
var floor_picker := OptionButton.new()
var scroll := ScrollContainer.new()
var cards := GridContainer.new()
var layers := ItemList.new()
var solid_toggle := CheckButton.new()
var underpass := CheckButton.new()
var status: Label
var mode: Label
var stats: Label
var title: Label
var state: Label
var top: HBoxContainer
var tools: HBoxContainer
var view_tools: HBoxContainer
var left: PanelContainer
var right: PanelContainer
var walk: Button
var publish: Button
var withdraw: Button
var blocking: ColorRect
var buttons := {}
var edit_buttons := {}
var _dialog: Window
var _active_card: Button


func _ready() -> void:
	$Instructions.hide()
	theme = Theme.new()
	theme.default_font_size = 19
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", Color("777791"))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Color("9697b5"))
	for type in ["Button", "LineEdit", "OptionButton", "ItemList"]:
		theme.set_stylebox("normal", type, _box(Color("30304a") if type.ends_with("Button") else DARK))
		theme.set_stylebox("focus", type, _box(Color.TRANSPARENT, MINT))
		theme.set_stylebox("hover", type, _box(Color("434261")))
		theme.set_stylebox("pressed", type, _box(Color("554568"), PINK))
		theme.set_stylebox("disabled", type, _box(Color("232336")))
	var bg := ColorRect.new()
	bg.color = Color("0e0e1a")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	var base := _column(margin, 14)
	var header := _row(base, 14)
	_label(header, "PINK NEON", PINK, 24)
	_label(header, " / ", Color("646184"), 24)
	_label(header, "Cell Workshop", TEXT, 26)
	_space(header)
	top = _row(header, 9)
	_btn(top, "New", _new_dialog, 94)
	_btn(top, "Open / Copy", _open_dialog, 166)
	_btn(top, "Save draft", save_draft, 142)
	_btn(top, "Save copy", _save_copy, 139)
	walk = _btn(header, "▶   Playtest", _toggle_play, 174, MINT)
	var content := _row(base, 14)
	content.size_flags_vertical = SIZE_EXPAND_FILL
	left = _panel(content, 401)
	_build_palette(_column(left, 12))
	var mid := _column(content, 12)
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	tools = _row(mid, 7)
	_btn(tools, "Move", canvas.choose.bind(""), 91)
	_btn(tools, "Set start", canvas.choose.bind("start"), 110)
	_btn(tools, "Fill floor", canvas.fill_floor, 108)
	_btn(tools, "Rotate", canvas.rotate_terrain, 90)
	_btn(tools, "Draw box", canvas.choose.bind("wall"), 116).tooltip_text = "Drag to add ground collision (B)"
	_space(tools)
	_btn(tools, "Undo", canvas.history, 84)
	_btn(tools, "Redo", canvas.history.bind(true), 84)
	_btn(tools, "Fit view", canvas.fit, 107)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", _box(Color("121225"), Color("302d49"), 0))
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	mid.add_child(stage)
	stage.add_child(canvas)
	var info := _row(mid, 12)
	mode = _label(info, "", MINT)
	_space(info)
	view_tools = _row(info, 12)
	var repeat := CheckButton.new()
	repeat.text = "Repeat"
	repeat.focus_mode = FOCUS_NONE
	repeat.toggled.connect(func(on): canvas.repeat_placement = on)
	view_tools.add_child(repeat)
	var grid := CheckButton.new()
	grid.text = "Grid"
	grid.button_pressed = true
	grid.toggled.connect(func(on): canvas.grid = on; canvas._redraw())
	view_tools.add_child(grid)
	var hit := CheckButton.new()
	hit.text = "Collision"
	hit.toggled.connect(func(on): canvas.solids = on; canvas._redraw())
	view_tools.add_child(hit)
	var snap := OptionButton.new()
	for opt in ["Snap  1 tile", "Snap  ½", "Snap  ¼", "Snap  ⅛", "Free move"]:
		snap.add_item(opt)
	snap.select(2)
	snap.item_selected.connect(func(n): canvas.snap = [1.0,.5,.25,.125,0.0][n])
	view_tools.add_child(snap)
	right = _panel(content, 345)
	_build_inspector(_column(right, 10))
	status = _label(base, "", DIM, 19)
	status.custom_minimum_size.y = 32
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.clip_text = true
	blocking = ColorRect.new()
	blocking.color = Color(0,0,0,.18)
	add_child(blocking)
	blocking.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	blocking.hide()
	canvas.changed.connect(_sync)
	canvas.hint.connect(_message)
	_new_cell(DB.BIG)


func _box(bg: Color, border := Color.TRANSPARENT, padding := 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(8)
	style.set_content_margin_all(padding)
	if border.a:
		style.set_border_width_all(2)
		style.border_color = border
	return style


func _row(parent: Node, gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _column(parent: Node, gap := 8) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col


func _space(parent: Node) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(spacer)


func _panel(parent: Node, width: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL, Color.TRANSPARENT, 16))
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	return panel


func _label(parent: Node, value: String, colour := TEXT, px := 19) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", colour)
	label.add_theme_font_size_override("font_size", px)
	parent.add_child(label)
	return label


func _btn(parent: Node, caption: String, action: Callable, width := 0, accent := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 46)
	b.pressed.connect(action)
	if accent.a:
		b.add_theme_stylebox_override("normal", _box(accent))
		b.add_theme_stylebox_override("hover", _box(accent.lightened(.22)))
		b.add_theme_color_override("font_color", DARK)
		b.add_theme_color_override("font_hover_color", DARK)
	parent.add_child(b)
	buttons[caption] = b
	return b


func _build_palette(col: VBoxContainer) -> void:
	_label(col, "Terrain", TEXT, 25)
	for group in Palette.GROUPS:
		groups.add_item(group)
	groups.item_selected.connect(func(_n): search.clear(); _catalog())
	col.add_child(groups)
	search.placeholder_text = "Search all terrain"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_v): _catalog())
	col.add_child(search)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scroll)
	cards.columns = 3
	cards.add_theme_constant_override("h_separation", 7)
	cards.add_theme_constant_override("v_separation", 7)
	scroll.add_child(cards)
	_catalog()


func _catalog() -> void:
	for child in cards.get_children():
		child.free()
	scroll.scroll_vertical = 0
	var items := canvas.palette.items(groups.get_item_text(groups.selected), search.text.strip_edges())
	if items.is_empty():
		_label(cards, "No matches", DIM)
	for key in items:
		var b := Button.new()
		b.custom_minimum_size = Vector2(112, 117)
		b.focus_mode = FOCUS_NONE
		b.mouse_filter = MOUSE_FILTER_PASS
		b.tooltip_text = Palette.label(key) + "  •  " + canvas.palette.categories[key]
		b.set_meta("terrain", key)
		b.pressed.connect(canvas.choose.bind(key))
		b.add_theme_stylebox_override("normal", _box(Color("292940")))
		cards.add_child(b)
		var art := Palette.thumbnail(key)
		art.position = Vector2(56,45)
		b.add_child(art)
		var label := _label(b, Palette.caption(key), TEXT, 16)
		label.size = Vector2(106, 25)
		label.position = Vector2(3, 85)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_IGNORE
	_mark_card()


func _mark_card() -> void:
	if _active_card:
		_active_card.add_theme_stylebox_override("normal", _box(Color("292940")))
	for child in cards.get_children():
		if child.get_meta("terrain", "-") == canvas.tool:
			_active_card = child
			child.add_theme_stylebox_override("normal", _box(Color("343350"), MINT))
			break


func _build_inspector(col: VBoxContainer) -> void:
	title = _label(col, "", TEXT, 24)
	names.placeholder_text = "Name your cell"
	names.select_all_on_focus = true
	names.max_length = 42
	names.text_changed.connect(func(_v): canvas.dirty = true; _state())
	names.text_submitted.connect(func(_v): names.release_focus())
	col.add_child(names)
	_label(col, "Run theme", DIM, 17)
	themes.item_selected.connect(func(_n): canvas.dirty = true; _state())
	col.add_child(themes)
	stats = _label(col, "", DIM, 17)
	for level in range(Canvas.CB.Elevation.MAX_LEVEL+1):
		floor_picker.add_item("Base floor   •   Street" if level == 0 else "Base floor   •   L%d" % level)
	floor_picker.tooltip_text = "Terrain height is added to this floor. L4 plus a two-level ramp reaches L6."
	floor_picker.focus_mode = FOCUS_NONE
	floor_picker.item_selected.connect(canvas.set_base_level)
	col.add_child(floor_picker)
	_label(col, "Objects", TEXT, 22)
	col.add_child(layers)
	layers.size_flags_vertical = SIZE_EXPAND_FILL
	layers.custom_minimum_size.y = 116
	layers.item_selected.connect(func(n): canvas.choose("", n))
	layers.allow_reselect = true
	solid_toggle.text = "Solid collision"
	solid_toggle.focus_mode = FOCUS_NONE
	solid_toggle.pressed.connect(canvas.edit.bind("collision"))
	col.add_child(solid_toggle)
	underpass.text = "Walk underneath"
	underpass.focus_mode = FOCUS_NONE
	underpass.pressed.connect(canvas.edit.bind("underpass"))
	col.add_child(underpass)
	var row := _row(col)
	for pair in [["− Size", "smaller"], ["+ Size", "larger"], ["Flip", "flip"]]:
		edit_buttons[pair[1]] = _btn(row, pair[0], canvas.edit.bind(pair[1]), 98)
	row = _row(col)
	edit_buttons.copy = _btn(row, "Duplicate", canvas.edit.bind("copy"), 150)
	edit_buttons.erase = _btn(row, "Delete", canvas.erase, 150)
	col.add_child(HSeparator.new())
	state = _label(col, "", MINT, 17)
	publish = _btn(col, "Add to runs", _publish, 0, PINK)
	withdraw = _btn(col, "Remove from runs", _withdraw)
	var tip := _label(col, "Full pieces need a working light, cover and an open edge.", DIM, 17)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 282


func _process(_delta: float) -> void:
	if is_instance_valid(canvas.player):
		mode.text = "Playtest    /    WASD to move    /    Height %d px" % roundi(canvas.player.height)


func _sync() -> void:
	var cell := canvas.cell
	var sel := canvas.selected
	var brush := canvas.tool
	var playing := is_instance_valid(canvas.player)
	top.visible = not playing
	tools.visible = not playing
	view_tools.visible = not playing
	left.visible = not playing
	right.visible = not playing
	walk.text = "Stop playtest" if playing else "▶   Playtest"
	title.tooltip_text = ""
	title.text = "Cell    %d × %d" % [cell.size.x, cell.size.y]
	floor_picker.visible = cell.size == DB.BIG and not playing
	floor_picker.select(cell.get("base_level",0))
	if cell.size == DB.BIG:
		var code := DB.Network.measure(cell.props,PackedStringArray(),cell.get("base_level",0))
		title.text += "    Edges " + code
		title.tooltip_text = "Edge levels in order — front left, front right, back left, back right. 0 means ground."
	var counts := Pieces.light_and_cover(cell)
	stats.text = "%d objects    •    %d lights    •    %d cover" % [cell.props.size(), counts.x, counts.y]
	var old_scroll := layers.get_v_scroll_bar().value
	layers.clear()
	for pr in cell.props:
		var tier := Canvas.CB.light_level(cell,pr)
		var label := Palette.label(pr[0]) if pr[0] != "Block" else "Collision box"
		layers.add_item(label + ("   •   L%d" % tier if tier else ""))
	layers.get_v_scroll_bar().value = old_scroll
	if sel >= 0:
		layers.select(sel)
		layers.ensure_current_is_visible()
	var what: String = cell.props[sel][0] if sel >= 0 else ""
	solid_toggle.visible = Canvas.CB.can_toggle(what)
	if solid_toggle.visible:
		solid_toggle.set_pressed_no_signal(not Canvas.CB.scenery_only(cell.props[sel]))
	underpass.visible = Palette.Elevation.can_suspend(what)
	if underpass.visible:
		underpass.set_pressed_no_signal(Palette.Elevation.is_span(cell.props[sel]))
	var fixed := what in Canvas.CB.PROP_SCENES or what in Canvas.CB.Patterns.NAMES or Canvas.modular(what)
	for action in edit_buttons:
		edit_buttons[action].disabled = sel < 0 or (what == "Block" and action not in ["flip","erase"])
	if fixed:
		edit_buttons.smaller.disabled = true
		edit_buttons.larger.disabled = true
	edit_buttons.flip.text = "Rotate" if Canvas.modular(what) or what == "Block" else "Flip"
	buttons.Undo.disabled = canvas.undo_stack.is_empty()
	buttons.Redo.disabled = canvas.redo_stack.is_empty()
	buttons["Fill floor"].disabled = not brush.begins_with("floor:")
	buttons.Rotate.disabled = not canvas.can_rotate()
	_mark_card()
	_state()
	if playing:
		mode.text = "Playtest    /    WASD to move"
		_message("Press E near special terrain to interact. Esc closes a menu or returns to the editor. Playtest rewards are temporary.")
		if cell.has("boss"):
			_message("Arena layout preview. The boss marks its starting position. Esc returns to the editor.")
	elif brush == "wall":
		mode.text = "Draw collision"
		_message("Drag across the footprint to block movement. Click for a short box. R rotates a selected box.")
	elif brush == "start":
		mode.text = "Set player start"
		_message("Click open ground for the player’s feet. The turquoise marker shows the start.")
		if cell.has("boss"):
			_message("Click to set the player start. Shift-click to move the pink boss marker.")
	elif brush.begins_with("floor:"):
		mode.text = "Paint    /    " + Palette.label(brush)
		_message("Drag to paint tiles. Rotate changes the brush direction. Fill floor paints the entire cell. Right-click to finish.")
	elif not brush.is_empty():
		mode.text = "Place    /    " + Palette.label(brush)
		_message("R or Shift + wheel rotates. Shift-click repeats. Right-click cancels. " + _kind_hint(brush))
	elif sel >= 0:
		mode.text = "Move    /    " + Palette.label(what)
		_message("Drag to move. R to rotate. Delete removes it. " + _kind_hint(what))
	else:
		mode.text = "Move    /    Select an object"
		_message("Pick terrain on the left, then click the cell. Scroll to zoom, middle-drag to pan. Right-click an object to delete it.")


func _kind_hint(key: String) -> String:
	if key.begins_with(Palette.Kit.PREFIX):
		return "R turns the base and collision together. Toggle Solid collision for scenery."
	if key.begins_with(Palette.Elevation.PREFIX):
		return "Match levels edge to edge. Arrows point uphill. Mint dots show connected edges."
	if key.begins_with(Palette.Stations.PREFIX):
		return "E to interact. " + Palette.Stations.info(Palette.Stations.kind(key))[4]
	match canvas.palette.categories.get(key, ""):
		"Working lights": return "Click the deck to mount a light. Hold Alt to place it on the ground."
		"Decorative lights": return "Decoration only. Choose Working lights for gameplay lighting."
		"Structures": return "Solid scenery. For walkable stairs, use Climbable."
		"Details": return "Players can walk over this."
	return ""


func _state() -> void:
	var live := not design.live.is_empty()
	publish.disabled = canvas.cell.has("boss")
	publish.tooltip_text = "Boss arenas are separate from 7 × 7 run cells." if publish.disabled else ""
	publish.text = "Update in runs" if live else "Add to runs"
	withdraw.visible = live
	state.text = "In runs" if live else "Draft only"
	if canvas.dirty:
		state.text += "    •    Unsaved changes"
	elif live and design.draft != design.live:
		state.text += "    •    Newer draft"
	elif not file_path.is_empty():
		state.text += "    •    Saved"


func _message(message: String, error := false) -> void:
	status.add_theme_color_override("font_color", PINK if error else DIM)
	status.text = message
	status.tooltip_text = message


func _new_cell(dim: Vector2i, original := {}) -> void:
	file_path = ""
	design = Design.new()
	var layout := {"id":_id(), "name":"Untitled", "theme":"district" if dim == DB.BIG else "alley",
		"size":dim, "focus":"centre", "shape":DB.shape_of(dim), "handmade":true,
		"props":[], "turns":{}, "special":{}, "spot":(Vector2(dim) - Vector2.ONE) * .5}
	var rng := RandomNumberGenerator.new()
	if not original.is_empty():
		if original.has("base_level"):
			layout.base_level = original.base_level
		if original.has("boss"):
			layout.boss = original.boss
			layout.boss_spot = original.boss_spot
			layout.shape = "boss"
		layout.name = (original.name + " copy").left(42)
		layout.theme = original.theme
		layout.spot = original.spot
		layout.props = original.props.filter(func(pr):
			return pr[0].substr(2).get_file() not in Canvas.CB.FLAT)
		layout.turns = original.get("turns", {}).duplicate()
		rng.seed = hash(original.id)
	for j in dim.y:
		for i in dim.x:
			layout.special[Vector2i(i,j)] = "paving" if original.is_empty() else Canvas.CB.Ground.choose(original, i, j, rng)
	_load_layout(layout)
	canvas.dirty = not original.is_empty()
	_state()


func _id() -> String:
	return "workshop/" + ResourceUID.id_to_text(ResourceUID.create_id()).trim_prefix("uid://")


func _load_layout(layout: Dictionary) -> void:
	names.text = layout.name
	themes.clear()
	for key in DB.themes():
		themes.add_item(DB.THEMES[key][0].capitalize())
		themes.set_item_metadata(themes.item_count - 1, key)
		if key == layout.theme:
			themes.select(themes.item_count - 1)
	canvas.open(layout)


func _open_file(path: String) -> void:
	var saved := Design.read(path)
	if not saved or saved.draft.is_empty():
		_message("This cell could not be opened.", true)
		return
	design = saved
	file_path = path
	var draft := design.draft.duplicate(true)
	if draft.size == Vector2i(6,6):
		draft.size = DB.BIG
	_load_layout(draft)


func _confirm(title_text: String, ok: String, action: Callable) -> ConfirmationDialog:
	var d := ConfirmationDialog.new()
	d.title = title_text
	d.ok_button_text = ok
	d.exclusive = true
	add_child(d)
	_dialog = d
	d.confirmed.connect(action)
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free())
	return d


func _switch(action: Callable) -> void:
	if canvas.dirty:
		var d := _confirm("Unsaved layout", "Discard changes", action)
		d.dialog_text = "Discard the unsaved changes to this cell?"
		d.popup_centered()
	else:
		action.call()


func _new_dialog() -> void:
	var sizes := OptionButton.new()
	for item in SHAPES:
		sizes.add_item(item)
	sizes.select(3)
	var d := _confirm("New cell", "Create", func(): _switch(_new_cell.bind(SIZES[sizes.selected])))
	d.add_child(sizes)
	d.popup_centered(Vector2i(480, 160))


func _open_dialog() -> void:
	var list := ItemList.new()
	var d := _confirm("Open a draft or copy a built-in cell", "Open", func():
		var ids := list.get_selected_items()
		if not ids.is_empty():
			var item = list.get_item_metadata(ids[0])
			if item is String:
				_switch(_open_file.bind(item))
			else:
				_switch(_new_cell.bind(item.size, item)))
	var col := _column(d, 12)
	var filter := LineEdit.new()
	filter.placeholder_text = "Find by name, theme or levels (front L/R, back L/R)"
	col.add_child(filter)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(list)
	var options := []
	for id in DB.BossCells.SPECS:
		var arena := DB.BossCells.make(id)
		options.append([arena, arena, "Boss"])
	for location in Pieces.Locations.SPECS:
		var template := Pieces.location_template(location)
		options.append([template, template, "Location"])
	for path in Design.files():
		var saved := Design.read(path)
		if saved and not saved.draft.is_empty():
			var tag := "Draft" if saved.live.is_empty() else "In runs"
			options.append([saved.draft, path, tag])
	for c in DB.all_cells():
		if not c.get("handmade", false):
			options.append([c, c, "Copy"])
	var refresh := func(query: String):
		list.clear()
		for option in options:
			var c: Dictionary = option[0]
			var line := "%s    /    %s    •    %d × %d    •    %s" % [option[2], c.name, c.size.x, c.size.y, DB.THEMES[c.theme][0].capitalize()]
			if c.has("levels"):
				line += "    •    " + c.levels
			if query.is_empty() or line.containsn(query):
				var i := list.add_item(line)
				list.set_item_metadata(i, option[1])
				if option[1] is String:
					list.set_item_custom_fg_color(i, MINT)
					list.set_item_tooltip(i, option[1])
		d.get_ok_button().disabled = list.item_count == 0
		if list.item_count:
			list.select(0)
	filter.text_changed.connect(refresh)
	refresh.call("")
	list.item_activated.connect(func(_n): d.get_ok_button().pressed.emit())
	d.popup_centered(Vector2i(750, 685))
	filter.grab_focus()


func _snapshot() -> Dictionary:
	var data := canvas.cell.duplicate(true)
	data.name = names.text.strip_edges().validate_node_name()
	if data.name.is_empty():
		data.name = "Untitled"
	data.theme = themes.get_item_metadata(themes.selected)
	data.theme_title = DB.THEMES[data.theme][0]
	if not data.has("boss"):
		data.levels = DB.Network.measure(data.props,PackedStringArray(),data.get("base_level",0))
		data.signature = DB.Network.signature(data.levels)
	return data


func _save_copy() -> void:
	var data := _snapshot()
	data.id = _id()
	data.name = (data.name + " copy").left(42)
	if _write(data, {}, Design.new_path(data.name)):
		_load_layout(data)
		_message("Saved a separate draft in " + file_path)


func _write(draft: Dictionary, live: Dictionary, path := "") -> bool:
	var saved := Design.new()
	saved.draft = draft
	saved.live = live
	if path.is_empty():
		path = file_path if not file_path.is_empty() else Design.new_path(draft.name)
	var error := saved.save_to(path)
	if error != OK:
		_message("Could not save " + path + "  •  " + error_string(error), true)
		return false
	design = saved
	file_path = path
	canvas.dirty = false
	names.text = draft.name
	_state()
	return true


func save_draft() -> void:
	if _write(_snapshot(), design.live):
		_message("Saved draft to " + file_path + ". Your run pool is unchanged.")


func _withdraw() -> void:
	if _write(_snapshot(), {}):
		_message("Removed from future runs. Your draft is still saved.")


func _publish() -> void:
	if canvas.cell.has("boss"):
		return
	var data := _snapshot()
	canvas.busy = true
	blocking.show()
	_message("Checking floor space, player start and open edges…")
	# Let freshly placed collision objects enter the physics space.
	await get_tree().physics_frame
	var survey := Survey.new()
	await survey.inspect(data, canvas.built)
	survey.finish()
	canvas.busy = false
	blocking.hide()
	var issues := PackedStringArray()
	DB.Network.measure(data.props, issues,data.get("base_level",0))
	for surface in canvas.built.get_children():
		if surface is Canvas.CB.WalkableScript and surface.modular and surface.route_to(null).is_empty():
			issues.append("Connect each elevated route to a ground ramp or stairs.")
			break
	for failure in survey.fails:
		issues.append(failure[1])
	var count := Pieces.light_and_cover(data)
	if data.size == DB.BIG:
		if count.x == 0:
			issues.append("Add a light from Working lights.")
		if count.y == 0:
			issues.append("Add cover such as a crate, vehicle or building.")
	if not issues.is_empty():
		_message("Not added. " + issues[0], true)
		var d := AcceptDialog.new()
		d.title = "Fix these before adding to runs"
		d.dialog_text = "•  " + "\n•  ".join(issues.slice(0, 7)) + "\n\nYou can still save this draft."
		add_child(d)
		_dialog = d
		d.visibility_changed.connect(func():
			if not d.visible:
				d.queue_free())
		d.popup_centered()
		return
	data.openings = survey.measured
	if _write(data, data.duplicate(true)):
		canvas.cell.openings = survey.measured
		_message("Added to %s for future runs. %d%% walkable floor, %d open edge segments." % [
			data.theme_title.capitalize(), roundi(survey.space * 100), survey.open_text.size()])


func _toggle_play() -> void:
	if canvas.player:
		canvas.stop()
	else:
		get_viewport().gui_release_focus()
		canvas.play()


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if canvas.busy or (_dialog and _dialog.visible):
		return
	if canvas.player:
		if event.keycode == KEY_ESCAPE:
			_toggle_play()
			get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		if event.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
		elif not (event.ctrl_pressed and event.keycode == KEY_S):
			return
	if event.ctrl_pressed:
		match event.keycode:
			KEY_S: save_draft()
			KEY_Z: canvas.history(event.shift_pressed)
			KEY_Y: canvas.history(true)
			KEY_D: canvas.edit("copy")
			_: return
	else:
		match event.keycode:
			KEY_ESCAPE: canvas.choose("")
			KEY_DELETE: canvas.erase()
			KEY_B: canvas.choose("wall")
			KEY_R: canvas.rotate_terrain(-1 if event.shift_pressed else 1)
			_: return
	get_viewport().set_input_as_handled()
