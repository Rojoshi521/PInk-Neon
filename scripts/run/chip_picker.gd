extends CanvasLayer
## The "choose a microchip" screen that opens from a chest. The game pauses; click a card (or
## press 1 / 2 / 3) to keep that chip. Capacitor then asks which ability gets the extra charge.

signal picked(id: String)

const ChipDB = preload("res://scripts/run/chip_db.gd")
const ABILITY_NAMES := ["Q  PULSE", "F  BLINK", "C  BARRIER", "V  ARC MINE"]

var choices: Array = []
var _root: Control
var _cards: Array = []
var _asking_ability := false
var _chosen := ""
var _t := 0.0


class Card extends Control:
	const CardDB = preload("res://scripts/run/chip_db.gd")
	const CardSyn = preload("res://scripts/run/synergies.gd")
	var chip: Dictionary = {}
	var title := ""
	var index := 0
	var picker: Node
	var hover := false
	var appear := 0.0
	var icon: Texture2D = null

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
		var col: Color = CardDB.COLORS.get(chip.get("color", "purple"), Color.WHITE)
		var lift := -12.0 if hover else 0.0
		var r := Rect2(Vector2(0, lift + (1.0 - appear) * 60.0), size)
		var a := appear
		draw_rect(r, Color(0.04, 0.02, 0.06, 0.95 * a))
		draw_rect(r, Color(col, (1.0 if hover else 0.6) * a), false, 3.0)
		draw_rect(r.grow(-8), Color(col, 0.15 * a), false, 1.0)
		var x0 := r.position.x
		var y := r.position.y + 24.0
		# key hint
		draw_string(font, Vector2(x0 + 14, y), "[%d]" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5 * a))
		if chip.has("id"):
			if icon == null:
				icon = load("res://art/ui/chips/chip_%s.png" % chip.color)   # kept, so it isn't freed before it's drawn
			var tex: Texture2D = icon
			var ih := 150.0
			var iw := ih * tex.get_width() / tex.get_height()
			draw_texture_rect(tex, Rect2(Vector2(x0 + (size.x - iw) / 2.0, y + 6), Vector2(iw, ih)), false, Color(1, 1, 1, a))
			y += ih + 40.0
			var group: String = CardDB.GROUP_NAMES[chip.color]
			_center(font, group, y, 15, Color(col, 0.85 * a))
			y += 36.0
			_center(font, chip.name, y, 26, Color(1, 1, 1, a))
			y += 22.0
			draw_multiline_string(font, Vector2(x0 + 22, y + 18), chip.desc, HORIZONTAL_ALIGNMENT_CENTER, size.x - 44, 18, -1, Color(0.6, 1.0, 0.6, a) if chip.color == "corrupted" else Color(0.9, 0.85, 0.95, a))
			if chip.has("bad"):
				draw_multiline_string(font, Vector2(x0 + 22, y + 74), chip.bad, HORIZONTAL_ALIGNMENT_CENTER, size.x - 44, 18, -1, Color(1.0, 0.4, 0.4, a))
			# synergy progress for this colour
			if chip.color != "corrupted":
				var n: int = Run.count(chip.color) + 1
				var line := ""
				var lvl := CardSyn.TIERS.find(n)
				if lvl >= 0:
					line = "COMPLETES %s: %s!" % [CardSyn.TIER_NAMES[lvl], CardSyn.SYNERGIES[chip.color].tiers[lvl]]
				else:
					for t in CardSyn.TIERS.size():
						if n < CardSyn.TIERS[t]:
							line = "%s SYNERGY %d / %d" % [chip.color.to_upper(), n, CardSyn.TIERS[t]]
							break
				if line != "":
					draw_multiline_string(font, Vector2(x0 + 18, r.end.y - 34), line, HORIZONTAL_ALIGNMENT_CENTER, size.x - 36, 15, -1, Color(col, a) if lvl >= 0 else Color(col, 0.7 * a))
		else:
			y += 120.0
			_center(font, title, y, 30, Color(1, 1, 1, a))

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
	_show_chips()


func _show_chips() -> void:
	var list := []
	for id in choices:
		list.append(ChipDB.get_chip(id))
	_make_cards(list, [])


func _make_cards(chips: Array, titles: Array) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var n: int = chips.size() if not chips.is_empty() else titles.size()
	var view := _root.get_viewport_rect().size
	var cw := 330.0 if n <= 3 else 290.0
	var ch := 470.0 if not chips.is_empty() else 260.0
	var gap := 36.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		var card := Card.new()
		if not chips.is_empty():
			card.chip = chips[i]
		else:
			card.title = titles[i]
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
	if _asking_ability:
		Run.capacitor_slot = i       # (only the keys that have an augment are offered, in order)
		_finish()
		return
	_chosen = choices[i]
	if _chosen == "capacitor" and Run.augments.size() > 1:
		_asking_ability = true
		var names := []
		var keys := ["Q", "F", "C", "V"]
		for k in mini(Run.augments.size(), 4):
			var a: Dictionary = load("res://scripts/run/augment_db.gd").get_aug(Run.augments[k])
			names.append(keys[k] + "  " + a.get("name", "-"))
		_make_cards([], names)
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
	var y := view.y / 2.0 - 290.0
	_root.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, 0.9))
	_root.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := "Click a card or press its number"
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
