extends CanvasLayer
## "Pick 1 of 3" for Neural Augments or Equipment: the run's first augment and gadget, and a new
## augment every few rounds (cell_director.gd). The game pauses; click a card or press 1 / 2 / 3.
##
##   var p := OfferPicker.new()
##   p.kind = "augment"            # or "equipment"
##   p.choices = OfferPicker.roll("augment", 3, Run.augments)
##   p.picked.connect(func(id): ...)
##   add_child(p)

signal picked(id: String)

const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const KEYS := ["Q", "F", "C", "V"]

var kind := "augment"
var choices: Array = []          # ids
var title := ""
var subtitle := ""
var _root: Control
var _cards: Array = []
var _t := 0.0


## n different random ids of that kind, leaving out the ones in `skip`.
static func roll(of_kind: String, n: int, skip: Array = []) -> Array:
	var pool := []
	for a in (AugDB.AUGMENTS if of_kind == "augment" else EqDB.EQUIPMENT):
		if not skip.has(a.id):
			pool.append(a.id)
	pool.shuffle()
	return pool.slice(0, n)


static func info(of_kind: String, id: String) -> Dictionary:
	return AugDB.get_aug(id) if of_kind == "augment" else EqDB.get_eq(id)


class Card extends Control:
	var data: Dictionary = {}
	var key_label := ""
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
		var colname: String = data.get("color", "purple")
		var col: Color = picker.ChipDB.COLORS.get(colname, Color.WHITE)
		var lift := -12.0 if hover else 0.0
		var r := Rect2(Vector2(0, lift + (1.0 - appear) * 60.0), size)
		var a := clampf(appear, 0.0, 1.0)
		draw_rect(r, Color(0.04, 0.02, 0.06, 0.95 * a))
		draw_rect(r, Color(col, (1.0 if hover else 0.6) * a), false, 3.0)
		draw_rect(r.grow(-8), Color(col, 0.15 * a), false, 1.0)
		var x0 := r.position.x
		var y := r.position.y + 24.0
		draw_string(font, Vector2(x0 + 14, y), "[%d]" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5 * a))
		# the key it goes on
		var badge := Rect2(Vector2(r.end.x - 52, r.position.y + 12), Vector2(40, 40))
		draw_rect(badge, Color(col, a))
		var kw := font.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(font, badge.position + Vector2(20 - kw / 2.0, 30), key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0, 0, 0, a))
		y += 70.0
		_center(font, colname.to_upper(), y, 16, Color(col, 0.9 * a))
		y += 40.0
		_center(font, String(data.get("name", "?")), y, 30, Color(1, 1, 1, a))
		y += 34.0
		_center(font, "%d second cooldown" % int(data.get("cd", 0.0)), y, 16, Color(col, 0.9 * a))
		y += 36.0
		draw_multiline_string(font, Vector2(x0 + 24, y), String(data.get("desc", "")), HORIZONTAL_ALIGNMENT_CENTER,
			size.x - 48, 19, -1, Color(0.9, 0.85, 0.95, a))

	func _center(font: Font, text: String, y: float, fs: int, c: Color) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	if title == "":
		title = "CHOOSE A NEURAL AUGMENT" if kind == "augment" else "CHOOSE YOUR EQUIPMENT"
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	var key := "1"
	if kind == "augment":
		key = KEYS[mini(Run.augments.size(), 3)]
	var n := choices.size()
	var view := _root.get_viewport_rect().size
	var cw := 360.0
	var ch := 340.0
	var gap := 36.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		var card := Card.new()
		card.data = info(kind, choices[i])
		card.key_label = key
		card.index = i
		card.picker = self
		card.position = Vector2(view.x / 2.0 - total / 2.0 + i * (cw + gap), view.y / 2.0 - ch / 2.0 + 40.0)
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
	picked.emit(choices[i])
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - 250.0
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := subtitle
	if sub == "":
		if kind == "equipment":
			sub = "One gadget for the whole run - you use it with the 1 key"
		else:
			var held := []
			for id in Run.augments:
				held.append(AugDB.get_aug(id).get("name", id))
			sub = "Augments so far: " + (", ".join(held) if not held.is_empty() else "none")
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
