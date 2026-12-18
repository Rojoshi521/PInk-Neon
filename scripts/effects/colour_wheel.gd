extends CanvasLayer
## Chromatic Override: six colours around the mouse. Time slows right down while it's open; click
## a colour (or press 1-6) and the light you picked turns that colour and helps you, not the enemy.
## Picks pink by itself after a few seconds.

const ORDER := ["pink", "red", "orange", "purple", "blue", "green"]
const COLS := {"pink": Color(1.0, 0.3, 0.8), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.2),
	"purple": Color(0.8, 0.4, 1.0), "blue": Color(0.3, 0.7, 1.0), "green": Color(0.4, 1.0, 0.45)}

var light: Node = null
var seconds := 10.0
var _root: Control
var _centre := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Engine.time_scale = 0.15
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.draw.connect(_draw_wheel)
	_root.gui_input.connect(_on_input)
	add_child(_root)
	_centre = _root.get_viewport().get_mouse_position()


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)      # real seconds
	if _t > 3.0:
		_pick("pink")
	_root.queue_redraw()


func _slot_pos(i: int) -> Vector2:
	return _centre + Vector2.UP.rotated(i * TAU / 6.0) * 80.0


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := ""
		var best_d := 50.0
		for i in 6:
			var d: float = _slot_pos(i).distance_to(event.position)
			if d < best_d:
				best_d = d
				best = ORDER[i]
		if best != "":
			_pick(best)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < 6:
			get_viewport().set_input_as_handled()
			_pick(ORDER[k])


func _pick(c: String) -> void:
	Engine.time_scale = 1.0
	if light and is_instance_valid(light):
		light.force_colour(c, seconds)
		preload("res://scripts/effects/cast_fx.gd").play(get_parent(), "chromatic_override", light.projected_center(), 145.0, COLS[c])
		if light.has_method("set_friendly"):
			light.set_friendly(seconds)
	queue_free()


func _draw_wheel() -> void:
	var font := ThemeDB.fallback_font
	_root.draw_circle(_centre, 125.0, Color(0, 0, 0, 0.55))
	for i in 6:
		var c: Color = COLS[ORDER[i]]
		var p := _slot_pos(i)
		var hov: bool = p.distance_to(_root.get_local_mouse_position()) < 40.0
		_root.draw_circle(p, 34.0 if hov else 28.0, c)
		_root.draw_string(font, p + Vector2(-5, 7), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0, 0, 0))
	var t := "CHOOSE THE LIGHT'S COLOUR"
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_root.draw_string(font, _centre + Vector2(-w / 2.0, 150), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.8, 0.95))
