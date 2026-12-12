extends CanvasLayer
## Normal chests offer a choice. High Roller reveals both rewards as a single draw.

signal picked(ids: Array)

const Card = preload("res://scripts/run/choice_card.gd")
const AugDB = preload("res://scripts/run/augment_db.gd")

var choices: Array = []
var _root: Control
var _cards: Array = []
var _asking_ability := false
var _chosen: Array = []
var _reveal := false
var _continue: Button
var _t := 0.0


func prepare_chest(bonus := 0) -> void:
	choices = Run.chest_offers(bonus)
	_reveal = Run.has("high_roller") or choices.is_empty()


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	_make_cards()
	if _reveal:
		_continue = Button.new()
		_continue.text = "CONTINUE    [ENTER]"
		_continue.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_continue.focus_mode = Control.FOCUS_NONE
		_continue.add_theme_font_size_override("font_size", 19)
		_continue.add_theme_color_override("font_color", Color("#ffadd5"))
		for state in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("#321629") if state == "normal" else Color("#76244e")
			box.border_color = Color("#ff4994")
			box.set_border_width_all(2)
			_continue.add_theme_stylebox_override(state, box)
		_continue.size = Vector2(294, 54)
		_continue.position = _root.get_viewport_rect().size * .5 + Vector2(-147, 339 if not choices.is_empty() else -27)
		_continue.pressed.connect(choose.bind(0))
		_root.add_child(_continue)


func _make_cards() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var ids := Run.active_augments() if _asking_ability else choices
	if _asking_ability and "power_trip" in _chosen:
		ids = ids.slice(0, 3)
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
			card.setup(i, "chip", Run.chip_details(ids[i]), "", Vector2(cw, ch))
		if _reveal:
			for id in ids:
				if Run.ChipDB.get_chip(id).color == card.data.color:
					card.rewards_of_color += 1
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			card.selected.connect(choose)
		card.position = Vector2((view.x - total) * .5 + i * (cw + gap), (view.y - ch) * .5 + 35.0)
		_root.add_child(card)
		_cards.append(card)


func _process(delta: float) -> void:
	_t += delta
	_root.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _reveal:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				choose(0)
				get_viewport().set_input_as_handled()
			return
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _cards.size():
			choose(k)
			get_viewport().set_input_as_handled()


func choose(i: int) -> void:
	if is_queued_for_deletion():
		return
	if _asking_ability:
		Run.capacitor_slot = i       # (only the keys that have an augment are offered, in order)
		_finish()
		return
	_chosen = choices if _reveal else [choices[i]]
	if "capacitor" in _chosen and Run.active_augments().size() > 1:
		_reveal = false
		if _continue:
			_continue.queue_free()
		_asking_ability = true
		_make_cards()
		return
	if "capacitor" in _chosen:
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
	var sub := "Click a card or press its number"
	if _reveal:
		title = "HIGH ROLLER" if not choices.is_empty() else "COLLECTION COMPLETE"
		sub = "Both chips are yours." if choices.size() == 2 else "You found the last remaining chip."
		if choices.is_empty():
			sub = "You've collected every microchip."
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - (262.0 if _asking_ability else 336.0)
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
