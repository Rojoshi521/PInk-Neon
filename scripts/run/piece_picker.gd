extends CanvasLayer
## "Choose the next piece of the map": after a chip, three pieces from three themes. The game
## pauses; click a card (or press 1 / 2 / 3). The piece is attached to the map next to you and
## the next round's enemies come from it.
##
## Each card shows the piece itself (built for real, off screen, with the same floor it will
## have - the director gives each offered piece a "seed"), what it plays like (cover, light,
## high ground) and the cells it's made of.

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
## The part of a piece the picture shows (piece-local pixels): the 6 x 6 tiles and the tall art
## standing at the back.
const FRAME := Rect2(-790, -430, 1580, 1150)

var choices: Array = []     # piece dictionaries (piece_builder.gd)
var _root: Control
var _cards: Array = []
var _t := 0.0


## What a piece plays like, as short tags: [[text, colour]].
static func tags(piece: Dictionary) -> Array:
	var lights := 0
	var cover := 0
	var high := false
	var indoors := false
	for c in piece.cells:
		var cell := CellDB.get_cell(c.id)
		var lc := PieceBuilder.light_and_cover(cell)
		lights += lc.x
		cover += lc.y
		for pr in cell.props:
			var what: String = pr[0]
			var file := what.substr(2).get_file() if what.contains(":") else what
			if what.begins_with("p:") and (CellBuilder.CLIMBS.has(file) or CellBuilder.BUILDINGS.has(file)):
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
		draw_rect(r, Color(0.04, 0.02, 0.06, 0.95 * a))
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
			_center(font, String(cell.name) + tag, y, 17, Color(0.95, 0.9, 1.0, 0.85 * a))
			y += 23.0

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
	var n := choices.size()
	var view := _root.get_viewport_rect().size
	var gap := 36.0
	var total := n * CARD.x + (n - 1) * gap
	# (no pictures without a screen: the simulated runs pick straight away)
	var pictures := DisplayServer.get_name() != "headless"
	for i in n:
		var card := Card.new()
		card.piece = choices[i]
		card.index = i
		card.picker = self
		card.tag_list = tags(choices[i])
		card.position = Vector2(view.x / 2.0 - total / 2.0 + i * (CARD.x + gap), view.y / 2.0 - CARD.y / 2.0 + 50.0)
		card.size = CARD
		card.appear = -0.15 * i
		_root.add_child(card)
		_cards.append(card)
		if pictures:
			card.picture = _picture(choices[i])
			card.add_child(card.picture)     # (in the tree now, so the lamps have joined their groups)
			_quiet(card.picture)


# The piece, built off screen in its own little world, framed to fit the card.
func _picture(piece: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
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
	holder.position = Vector2(PICTURE) / 2.0 - FRAME.get_center() * z
	vp.add_child(holder)
	holder.add_child(PieceBuilder.build(piece, piece.get("seed", 0)))
	return vp


# Lamps and stairs in the picture mustn't count as part of the real map (the player's light
# exposure, enemy pathfinding and the minimap look them up by group).
func _quiet(n: Node) -> void:
	for g in ["light_fixture", "walkable"]:
		if n.is_in_group(g):
			n.remove_from_group(g)
	for c in n.get_children():
		_quiet(c)


func _process(delta: float) -> void:
	_t += delta
	_root.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _cards.size():
			choose(k)
			get_viewport().set_input_as_handled()


func choose(i: int) -> void:
	# take the pictures out now, before the chosen piece is built and the map re-measured
	for c in _cards:
		if c.picture:
			c.remove_child(c.picture)
			c.picture.queue_free()
			c.picture = null
	get_tree().paused = false
	picked.emit(i)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var title := "CHOOSE THE NEXT PIECE OF THE MAP"
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - CARD.y / 2.0 - 30.0
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := "It attaches next to you - the next round's enemies come from it"
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
