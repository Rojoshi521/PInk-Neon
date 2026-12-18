extends Node2D
## The sniper's shot: a bright streak from the rifle to what it hit, gone in a blink.

const Sparks = preload("res://scripts/effects/sparks.gd")

var from := Vector2.ZERO        ## world positions (as drawn)
var to := Vector2.ZERO
var color := Color(1.0, 0.35, 0.45)
var sparks := true
var life := 0.3
var _t := 0.0


func _ready() -> void:
	z_index = 30
	z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	global_position = Vector2.ZERO
	if sparks:
		for c in [color, Color(1, 0.9, 0.7)]:
			var s := Sparks.take(Sparks) as Sparks
			s.global_position = to
			s.direction = (from - to).normalized()
			s.color = c
			s.count = 14
			get_parent().add_child.call_deferred(s)


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / life
	var power := 1.0 - k
	draw_line(from, to, Color(color, 0.25 * power), 16.0 * (1.0 - 0.5 * k))
	draw_line(from, to, Color(color, 0.8 * power), 5.0)
	draw_line(from, to, Color(1, 1, 1, power), 2.0)
	draw_circle(from, 14.0 * power, Color(1, 0.85, 0.7, 0.7 * power))
	draw_circle(to, 10.0 * power, Color(1, 0.9, 0.9, 0.6 * power))
