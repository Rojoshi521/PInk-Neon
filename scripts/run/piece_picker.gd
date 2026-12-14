extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
## Pick an open edge on the map, then one of the compatible cells.
signal picked(index: int)

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const THEME_COLORS := {
	"district": Color(1.0, 0.49, 0.74),
	"alley": Color(1.0, 0.45, 0.35), "street": Color(1.0, 0.3, 0.8), "yard": Color(1.0, 0.75, 0.3),
	"roof": Color(0.5, 0.75, 1.0), "concrete": Color(0.8, 0.8, 0.85), "catwalk": Color(0.95, 0.55, 0.2),
	"rooms": Color(0.75, 0.5, 1.0), "landmarks": Color(0.4, 1.0, 0.7),
}
const CARD := Vector2(380, 560)
const PICTURE := Vector2i(352, 300)
## The part of a piece the picture shows (piece-local pixels): the 7 x 7 tiles and the tall art
## standing at the back.
const FRAME := Rect2(-1006, -434, 2012, 1369)

var sites := {}
var selected := Vector2i.ZERO
var player_site := Vector2i.ZERO
var _board := Control.new()
var _map_panel := Control.new()
var _centers := {}
var _unit := 0.0
var _hover = null
const BASE := Vector2(1800,800)
const MINT := Color("60efdb")
const PINK := Color("ff67b3")
var existing := {}  # Occupied grid coordinates and their four edge levels.
var choices: Array = []     # piece dictionaries (piece_builder.gd)
var _root: Control
var _cards: Array = []


## What a piece plays like, as short tags: [[text, colour]].
static func tags(piece: Dictionary) -> Array:
	var lights := 0
	var cover := 0
	var high := false
	var indoors := false
	for c in piece.cells:
		var cell := PieceBuilder.resolve_cell(piece,c.id)
		var lc := PieceBuilder.light_and_cover(cell)
		lights += lc.x
		cover += lc.y
		for pr in cell.props:
			var what: String = pr[0]
			var file := what.substr(2).get_file() if what.contains(":") else what
			if what.begins_with("rise:") or (what.begins_with("p:") and (CellBuilder.CLIMBS.has(file) or CellBuilder.BUILDINGS.has(file))):
				high = true
			if file.begins_with("room_"):
				indoors = true
	var out := []
	if cover <= 4:
		out.append(["OPEN GROUND", Color(0.6, 1.0, 0.7)])
	elif cover <= 6:
		out.append(["SOME COVER", Color(1.0, 0.9, 0.5)])
	else:
		out.append(["LOTS OF COVER", Color(1.0, 0.6, 0.4)])
	if lights <= 1:
		out.append(["DARK", Color(0.6, 0.6, 1.0)])
	elif lights >= 4:
		out.append(["BRIGHT", Color(1.0, 1.0, 0.6)])
	else:
		out.append(["SOME LIGHT", Color(0.9, 0.85, 1.0)])
	if high:
		out.append(["HIGH GROUND", Color(0.5, 0.9, 1.0)])
	if indoors:
		out.append(["INDOORS", Color(0.8, 0.6, 1.0)])
	return out


class Card extends Control:
	var piece: Dictionary = {}
	var index := 0
	var picker: Node
	var hover := false
	var appear := 0.0
	var picture: SubViewport = null
	var tag_list: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(MenuAudio.hover)
		mouse_entered.connect(func(): hover = true)
		mouse_exited.connect(func(): hover = false)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			picker.choose(index)

	func _process(delta: float) -> void:
		appear = minf(1.0, appear + delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var col: Color = picker.THEME_COLORS.get(piece.theme, Color.WHITE)
		var lift := -12.0 if hover else 0.0
		var r := Rect2(Vector2(0, lift + (1.0 - appear) * 60.0), size)
		var a := clampf(appear, 0.0, 1.0)
		Metro.frame(self,r,8)
		Metro.stop(self,r.position+Vector2(24,43),Metro.ROUTE[index%6],9)
		draw_rect(r, Color(col, (1.0 if hover else 0.6) * a), false, 3.0)
		var x0 := r.position.x
		var y := r.position.y + 24.0
		draw_string(font, Vector2(x0 + 14, y), "[%d]" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5 * a))
		y += 22.0
		_center(font, CellDB.THEMES[piece.theme][0], y, 30, Color(col, a))
		y += 22.0
		_center(font, String(piece.layout).to_upper(), y, 13, Color(1, 1, 1, 0.5 * a))
		y += 12.0
		# the picture
		var pr := Rect2(Vector2(x0 + (size.x - picker.PICTURE.x) / 2.0, y), Vector2(picker.PICTURE))
		draw_rect(pr, Color(0.0, 0.0, 0.0, 0.6 * a))
		if picture:
			draw_texture_rect(picture.get_texture(), pr, false, Color(1, 1, 1, a))
		draw_rect(pr, Color(col, 0.35 * a), false, 1.0)
		y = pr.end.y + 30.0
		# what it plays like
		var widths := []
		var total := 0.0
		for t in tag_list:
			var w := font.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
			widths.append(w)
			total += w + 6.0
		var tx := x0 + (size.x - total + 6.0) / 2.0
		for k in tag_list.size():
			var tc: Color = tag_list[k][1]
			var tr := Rect2(Vector2(tx, y - 17), Vector2(widths[k], 24))
			draw_rect(tr, Color(tc, 0.14 * a))
			draw_rect(tr, Color(tc, 0.8 * a), false, 1.0)
			draw_string(font, Vector2(tx + 8, y), tag_list[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(tc, a))
			tx += widths[k] + 6.0
		y += 34.0
		# the cells in it
		for c in piece.cells:
			var cell := CellDB.get_cell(c.id)
			var tag := "" if cell.theme == piece.theme else "  (%s)" % String(CellDB.THEMES[cell.theme][0]).to_lower()
			var machine := ""
			for prop in PieceBuilder.resolve_cell(piece, c.id).props:
				if prop[0].begins_with(PieceBuilder.Stations.PREFIX):
					machine = PieceBuilder.Stations.info(PieceBuilder.Stations.kind(prop[0]))[0]
					break
			if machine != "":
				_center(font, machine.to_upper(), y, 17, Color("ffcf73",a))
			else:
				_center(font, String(cell.name) + tag, y, 17, Color(0.95, 0.9, 1.0, 0.85 * a))
			y += 23.0

		if piece.has("site"):
			var code := PieceBuilder.levels(piece)
			_map(Vector2(96, y+19), code, a)
			for row in 2:
				var baseline := y + 10 + row * 26
				draw_string(font, Vector2(190,baseline), ["BACK","FRONT"][row], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(.82,.81,.94,a))
				for side in 2:
					var level := int(code[2 - row*2 + side])
					var ink: Color = Color(.58,.56,.7) if not level else CellBuilder.Elevation.LIGHTS[level-1]
					var label := "—" if not level else "L%d" % level
					draw_string(font, Vector2(270 + side*45,baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ink,a))

	func _map(center: Vector2, code: String, alpha: float) -> void:
		var cells: Dictionary = picker.existing.duplicate()
		cells[piece.site] = code
		var positions := {}
		var bounds := Rect2()
		for spot in cells:
			var v := Vector2(spot.x - spot.y, (spot.x + spot.y)*.5)
			positions[spot] = v
			bounds = bounds.expand(v)
		var unit := minf(150.0 / (bounds.size.x + 2), 69.0 / (bounds.size.y + 1))
		for spot in cells:
			var p: Vector2 = center + (positions[spot] - bounds.get_center())*unit
			var u := Vector2(unit,0)
			var v := Vector2(0,unit*.5)
			var ring := PackedVector2Array([p-u,p-v,p+u,p+v,p-u])
			var fresh: bool = spot == piece.site
			draw_colored_polygon(ring.slice(0,4),Color("804166" if fresh else "272b44",alpha))
			draw_polyline(ring,Color("ff69ad" if fresh else "686889",alpha),2 if fresh else 1,true)
			for i in 4:
				var level := int(cells[spot][i])
				if level:
					var dir: Vector2 = CellDB.Network.AXES[i]
					var end := p + Vector2(dir.x-dir.y,(dir.x+dir.y)*.5)*unit*.5
					draw_line(p,end,Color(CellBuilder.Elevation.LIGHTS[level-1],alpha),2,true)
			if fresh:
				draw_circle(p,3,Color(1,1,1,alpha))

	func _center(font: Font, text: String, y: float, fs: int, c: Color) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	_board.size = BASE
	_root.add_child(_board)
	_board.draw.connect(_headings)
	_map_panel.position = Vector2(22,153)
	_map_panel.size = Vector2(495,560)
	_board.add_child(_map_panel)
	_map_panel.draw.connect(_draw_map)
	_map_panel.gui_input.connect(_map_input)
	_map_panel.mouse_exited.connect(func(): _hover = null; _map_panel.queue_redraw())
	_root.resized.connect(_fit)
	_fit()
	_layout_map()
	if sites.is_empty():
		_show_cards()
	else:
		select_site(sites.keys()[0])


func _fit() -> void:
	var view := _root.get_viewport_rect().size
	var z := minf(view.x / BASE.x, view.y / BASE.y)
	_board.scale = Vector2.ONE * z
	_board.position = (view - BASE * z) * .5


func select_site(spot: Vector2i) -> void:
	if not sites.has(spot):
		return
	if is_node_ready() and spot != selected:
		MenuAudio.play("page")
	selected = spot
	choices = sites[spot]
	_clear_cards()
	_show_cards()
	_map_panel.queue_redraw()


func _clear_cards() -> void:
	for card in _cards:
		_board.remove_child(card)
		card.queue_free()
	_cards.clear()


func _show_cards() -> void:
	var n := choices.size()
	var gap := 30.0
	var total := n * CARD.x + (n - 1) * gap
	# (no pictures without a screen: the simulated runs pick straight away)
	var pictures := DisplayServer.get_name() != "headless"
	for i in n:
		var card := Card.new()
		card.piece = choices[i]
		card.index = i
		card.picker = self
		card.tag_list = tags(choices[i])
		card.position = Vector2(1165 - total * .5 + i * (CARD.x + gap),153)
		card.size = CARD
		card.appear = -0.15 * i
		_board.add_child(card)
		_cards.append(card)
		if pictures:
			card.picture = _picture(choices[i])
			card.add_child(card.picture)     # (in the tree now, so the lamps have joined their groups)
			_quiet(card.picture)


# The piece, built off screen in its own little world, framed to fit the card.
func _picture(piece: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.world_2d = World2D.new()
	vp.size = PICTURE
	vp.transparent_bg = true
	vp.process_mode = Node.PROCESS_MODE_DISABLED       # nothing in it runs: it's only a picture
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.msaa_2d = Viewport.MSAA_4X
	var holder := Node2D.new()
	holder.y_sort_enabled = true
	var z := minf(PICTURE.x / FRAME.size.x, PICTURE.y / FRAME.size.y)
	holder.scale = Vector2(z, z)
	var lift: float = piece.get("base_level",0) * CellBuilder.Elevation.STEP
	holder.position = Vector2(PICTURE) / 2.0 - (FRAME.get_center() - Vector2.DOWN * lift * .7) * z
	vp.add_child(holder)
	holder.add_child(PieceBuilder.build(piece, piece.get("seed", 0)))
	return vp


# Lamps and stairs in the picture mustn't count as part of the real map (the player's light
# exposure, enemy pathfinding and the minimap look them up by group).
func _quiet(n: Node) -> void:
	for g in ["light_fixture", "walkable", "elevation", "vaultable"]:
		if n.is_in_group(g):
			n.remove_from_group(g)
	for c in n.get_children():
		_quiet(c)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_LEFT, KEY_RIGHT] and not sites.is_empty():
			var keys := sites.keys()
			var step := 1 if event.physical_keycode == KEY_RIGHT else -1
			select_site(keys[posmod(keys.find(selected) + step, keys.size())])
			get_viewport().set_input_as_handled()
			return
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _cards.size():
			choose(k)
			get_viewport().set_input_as_handled()


func choose(i: int) -> void:
	_clear_cards()
	get_tree().paused = false
	MenuAudio.play("route")
	picked.emit(i)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))


func _headings() -> void:
	var font := ThemeDB.fallback_font
	_board.draw_string(Metro.font(), Vector2(22,64), "EXPAND THE CITY", HORIZONTAL_ALIGNMENT_LEFT,-1,46,PINK)
	_board.draw_string(font, Vector2(22,122), "01    CHOOSE A LOCATION", HORIZONTAL_ALIGNMENT_LEFT,-1,23,MINT)
	_board.draw_string(font, Vector2(568,122), "02    PICK A MATCHING CELL", HORIZONTAL_ALIGNMENT_LEFT,-1,23,MINT)
	_board.draw_string(font, Vector2(568,759), "Click a card or press its number to build.   •   Colored routes mark elevated connections.", HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("c6c3e4"))
	_board.draw_string(font, Vector2(22,759), "Click a + or use the left and right arrows", HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("c6c3e4"))


func _map_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var previous = _hover
	_hover = null
	for spot in sites:
		if not _centers.has(spot):
			continue
		var d: Vector2 = (event.position - _centers[spot]).abs()
		if d.x + d.y * 2 <= _unit:
			_hover = spot
			break
	if _hover != null and _hover != previous:
		MenuAudio.hover()
	if _hover != null and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_site(_hover)
	_map_panel.queue_redraw()


func _draw_map() -> void:
	var m := _map_panel
	var rect := Rect2(Vector2.ZERO,m.size)
	Metro.frame(m,rect,11)
	m.draw_rect(rect,Color("393a58"),false,2)
	var font := ThemeDB.fallback_font
	m.draw_string(Metro.font(),Vector2(22,41),"CITY MAP",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("e6e6fe"))
	m.draw_string(font,Vector2(22,41),"%d OPEN" % sites.size(),HORIZONTAL_ALIGNMENT_RIGHT,450,18,MINT)
	for at in _centers:
		if at != selected:
			_diamond(at,_centers[at])
	if _centers.has(selected):
		_diamond(selected,_centers[selected])
	m.draw_circle(Vector2(32,519),7,Color.WHITE)
	m.draw_string(font,Vector2(49,526),"You",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
	m.draw_string(font,Vector2(131,526),"+  Open",HORIZONTAL_ALIGNMENT_LEFT,-1,18,MINT)
	m.draw_string(font,Vector2(282,526),"◆  Selected",HORIZONTAL_ALIGNMENT_LEFT,-1,18,PINK)


func _diamond(at: Vector2i, p: Vector2) -> void:
	var m := _map_panel
	var u := Vector2(_unit-2,0)
	var v := Vector2(0,(_unit-2)*.5)
	var ring := PackedVector2Array([p-u,p-v,p+u,p+v,p-u])
	var occupied := existing.has(at)
	var col := Color("717799") if occupied else (PINK if at == selected else MINT)
	var fill := Color("303451") if occupied else (Color("73335e") if at == selected else Color("12333e"))
	m.draw_colored_polygon(ring.slice(0,4),fill.lightened(.18) if at == _hover else fill)
	m.draw_polyline(ring,col,3 if at == selected else 1.5,true)
	if occupied:
		for i in 4:
			var level := int(existing[at][i])
			if level:
				var d: Vector2 = CellDB.Network.AXES[i]
				m.draw_line(p,p+Vector2(d.x-d.y,(d.x+d.y)*.5)*_unit*.5,CellBuilder.Elevation.LIGHTS[level-1],4,true)
		if at == player_site:
			m.draw_circle(p,10,Color("101122"))
			m.draw_circle(p,7,Color.WHITE)
	else:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var arm: Vector2 = axis * minf(11,_unit*.22)
			m.draw_line(p-arm,p+arm,col,4,true)


func _layout_map() -> void:
	var bounds := Rect2()
	for at in existing.keys() + sites.keys():
		var v := Vector2(at.x-at.y, (at.x+at.y)*.5)
		_centers[at] = v
		bounds = bounds.expand(v)
	_unit = minf(453.0/(bounds.size.x+2),395.0/(bounds.size.y+1))
	for at in _centers:
		var pos: Vector2 = Vector2(247,267) + (_centers[at] - bounds.get_center()) * _unit
		_centers[at] = pos
