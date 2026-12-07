extends Node2D
## A short message that floats up and fades (buff pickups, light effects).
##   FloatText.show_at(parent, position, "SPEED BOOST", Color.ORANGE)

var text := ""
var color := Color.WHITE
var font_size := 22
var _t := 0.0


static func show_at(parent: Node, at: Vector2, msg: String, col: Color, size := 22) -> void:
	var f = load("res://scripts/effects/float_text.gd").new()
	f.text = msg
	f.color = col
	f.font_size = size
	parent.add_child(f)
	f.global_position = at


func _ready() -> void:
	z_index = 40
	z_as_relative = false


func _process(delta: float) -> void:
	_t += delta
	position.y -= 40.0 * delta
	modulate.a = clampf(1.6 - _t, 0.0, 1.0)
	if _t > 1.6:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string_outline(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
