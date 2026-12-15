extends CanvasLayer
## One announcement per newly active tier. Let shops and reward pickers finish first.
const Metro = preload("res://scripts/metro_ui.gd")
const Syn = preload("res://scripts/run/synergies.gd")
signal finished

var seen := {}
var pending := []
var card := Control.new()
var action := Button.new()
var hue := ""
var step := 0


func _ready() -> void:
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	for color in Syn.SYNERGIES:
		seen[color] = Run.tier(color)
	Run.chips_changed.connect(func(): set_process(true))
	var shade := ColorRect.new()
	shade.color = Color("070415c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(card)
	card.custom_minimum_size = Vector2(960, 530)
	card.draw.connect(_draw_card)
	action.position = Vector2(280, 418)
	action.size = Vector2(400, 64)
	Metro.button(action, 1, 27)
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action.pressed.connect(_advance)
	card.add_child(action)


func _process(_delta: float) -> void:
	if not get_tree().paused:
		present()


func present() -> void:
	if get_tree().paused:
		return
	set_process(false)
	for color in Syn.SYNERGIES:
		var current := Run.tier(color)
		for index in range(seen[color], current):
			pending.append([color, index])
		seen[color] = current
	if pending.is_empty():
		return
	get_tree().paused = true
	show()
	_next()
	await finished


func _next() -> void:
	var entry: Array = pending.pop_front()
	hue = entry[0]
	step = entry[1]
	action.text = "CONTINUE" if pending.is_empty() else "NEXT  /  +%d" % pending.size()
	card.queue_redraw()
	MenuAudio.play("gold" if step == 3 else "upgrade")


func _advance() -> void:
	if not visible:
		return
	if not pending.is_empty():
		_next()
		return
	hide()
	get_tree().paused = false
	finished.emit()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			_advance()


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func _line(value: String, y: int, px: int, tint: Color) -> void:
	card.draw_string(Metro.font(), Vector2(20,y), value, HORIZONTAL_ALIGNMENT_CENTER, 920, px, tint)


func _draw_card() -> void:
	if hue.is_empty():
		return
	var data: Dictionary = Syn.SYNERGIES[hue]
	var tint := Run.ChipDB.ink(hue)
	Metro.frame(card, Rect2(Vector2.ZERO, card.size), 22)
	card.draw_rect(Rect2(22,22,916,60), tint)
	_line("SYNERGY UNLOCKED", 65, 34, Metro.INK)
	_line("%s   /   %s" % [data.title, Syn.TIER_NAMES[step]], 132, 26, tint)
	_line(data.tiers[step].to_upper(), 191, 40, Metro.WHITE)
	card.draw_multiline_string(ThemeDB.fallback_font, Vector2(52,244), data.text[step],
		HORIZONTAL_ALIGNMENT_CENTER, 856, 26, -1, Metro.WHITE)
	var points := Run.synergy_points(hue)
	for i in 12:
		var x := 107 + 62*i + 4*int(i/3)
		card.draw_rect(Rect2(x,335,52,12), tint if i < points else Color("47334e"))
	_line("CHIPS %d  +  AUGMENTS %d  +  GEAR %d  =  %d POINTS" % [
		Run.count(hue), Run.augment_points(hue), Run.equipment_points(hue), points], 389, 21, tint)
	_line("RUN PAUSED   /   PRESS ENTER", 513, 15, Color("c4b3d1"))

