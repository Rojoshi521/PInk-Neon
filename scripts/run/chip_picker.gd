extends CanvasLayer
## The "choose a microchip" screen that opens from a chest. The game pauses; click a card (or
## press 1 / 2 / 3) to keep that chip. Capacitor then asks which ability gets the extra charge.

signal picked(id: String)

const ChipDB = preload("res://scripts/run/chip_db.gd")
const Card = preload("res://scripts/run/choice_card.gd")
const AugDB = preload("res://scripts/run/augment_db.gd")

var choices: Array = []
var _root: Control
var _cards: Array = []
var _asking_ability := false
var _chosen := ""
var _t := 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	_make_cards()


func _make_cards() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var ids := Run.augments if _asking_ability else choices
	var n: int = ids.size()
	var view := _root.get_viewport_rect().size
	var cw := 376.0 if n <= 4 else 338.0
	var ch := 406.0 if _asking_ability else 542.0
	var gap := 30.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		var card := Card.new()
		if _asking_ability:
			card.setup(i, "augment", AugDB.get_aug(ids[i]), ["Q","F","C","V"][i], Vector2(cw, ch), true)
		else:
			card.setup(i, "chip", ChipDB.get_chip(ids[i]), "", Vector2(cw, ch))
		card.selected.connect(choose)
		card.position = Vector2((view.x - total) * .5 + i * (cw + gap), (view.y - ch) * .5 + 35.0)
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
	if _asking_ability:
		Run.capacitor_slot = i       # (only the keys that have an augment are offered, in order)
		_finish()
		return
	_chosen = choices[i]
	if _chosen == "capacitor" and Run.augments.size() > 1:
		_asking_ability = true
		_make_cards()
		return
	if _chosen == "capacitor":
		Run.capacitor_slot = 0       # only one augment so far: it gets the extra charge
	_finish()


func _finish() -> void:
	get_tree().paused = false
	picked.emit(_chosen)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var title := "CHOOSE AN ABILITY FOR THE EXTRA CHARGE" if _asking_ability else "CHOOSE A MICROCHIP"
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - (262.0 if _asking_ability else 336.0)
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := "Click a card or press its number"
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
