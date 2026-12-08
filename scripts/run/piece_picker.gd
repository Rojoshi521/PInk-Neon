extends CanvasLayer
## "Choose the next piece of the map": after a chip, three pieces from three themes. The game
## pauses; click a card (or press 1 / 2 / 3). The piece is attached to the map next to you and
## the next round's enemies come from it.

signal picked(index: int)

const CellDB = preload("res://scripts/map/cell_db.gd")
const THEME_COLORS := {
	"alley": Color(1.0, 0.45, 0.35), "street": Color(1.0, 0.3, 0.8), "yard": Color(1.0, 0.75, 0.3),
	"roof": Color(0.5, 0.75, 1.0), "concrete": Color(0.8, 0.8, 0.85), "catwalk": Color(0.95, 0.55, 0.2),
	"rooms": Color(0.75, 0.5, 1.0), "landmarks": Color(0.4, 1.0, 0.7),
}

var choices: Array = []     # piece dictionaries (piece_builder.gd)
var _root: Control
var _cards: Array = []
var _t := 0.0


class Card extends Control:
	var piece: Dictionary = {}
	var index := 0
	var picker: Node
	var hover := false
	var appear := 0.0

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
		var a := appear
		draw_rect(r, Color(0.04, 0.02, 0.06, 0.95 * a))
		draw_rect(r, Color(col, (1.0 if hover else 0.6) * a), false, 3.0)
		var x0 := r.position.x
		var y := r.position.y + 24.0
		draw_string(font, Vector2(x0 + 14, y), "[%d]" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5 * a))
		y += 50.0
		var first := CellDB.get_cell(piece.cells[0].id)
		_center(font, CellDB.THEMES[piece.theme][0], y, 28, Color(col, a))
		y += 30.0
		_center(font, String(piece.layout).to_upper(), y, 14, Color(1, 1, 1, 0.55 * a))
		y += 44.0
		for c in piece.cells:
			var cell := CellDB.get_cell(c.id)
			var tag := "" if cell.theme == piece.theme else "  (%s)" % String(CellDB.THEMES[cell.theme][0]).to_lower()
			_center(font, String(cell.name) + tag, y, 20, Color(0.95, 0.9, 1.0, a))
			y += 30.0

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
	var cw := 340.0
	var ch := 360.0
	var gap := 36.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		var card := Card.new()
		card.piece = choices[i]
		card.index = i
		card.picker = self
		card.position = Vector2(view.x / 2.0 - total / 2.0 + i * (cw + gap), view.y / 2.0 - ch / 2.0 + 30.0)
		card.size = Vector2(cw, ch)
		card.appear = -0.15 * i
		_root.add_child(card)
		_cards.append(card)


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
	get_tree().paused = false
	picked.emit(i)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var title := "CHOOSE THE NEXT PIECE OF THE MAP"
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - 240.0
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := "It attaches next to you - the next round's enemies come from it"
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
