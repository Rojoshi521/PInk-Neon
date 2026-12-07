extends Node2D
## A number that pops up where a hit landed, floats up and fades away.

var amount := 0
var color := Color(1.0, 0.85, 0.3)
var life := 0.8
var scale_up := 1.0      ## bigger number (critical hits)
var suffix := ""        ## e.g. "!" on a critical hit

var _age := 0.0
var _drift := Vector2.ZERO


func _ready() -> void:
	z_index = 21
	z_as_relative = false
	_drift = Vector2(randf_range(-30, 30), -90)


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	position += _drift * delta
	_drift.y += 120.0 * delta # slows its rise
	queue_redraw()


func _draw() -> void:
	var t := _age / life
	var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - _age / 0.1) # quick "pop" bigger at the start
	var size := int(22 * pop * scale_up)
	var text := str(amount) + suffix
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var a := 1.0 - t * t
	draw_string_outline(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.8 * a))
	draw_string(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, a))
