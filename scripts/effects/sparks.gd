extends Node2D
## A quick burst of glowing sparks where a bullet hits something.

var direction := Vector2.LEFT          ## The general way the sparks fly.
var color := Color(1.0, 0.5, 0.85)
var count := 10
var life := 0.28

var _age := 0.0
var _sparks: Array = []                # each: [position, velocity]


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	for i in count:
		var v := direction.rotated(randf_range(-1.1, 1.1)) * randf_range(150.0, 520.0)
		_sparks.append([Vector2.ZERO, v])


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	for s in _sparks:
		s[1] *= 1.0 - 6.0 * delta   # slow down
		s[0] += s[1] * delta
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - _age / life
	for s in _sparks:
		var p: Vector2 = s[0]
		var v: Vector2 = s[1]
		draw_line(p, p - v * 0.03, Color(color, fade), 3.0)
		draw_line(p, p - v * 0.015, Color(1, 0.95, 0.85, fade), 1.5)
	if _age < 0.06:
		draw_circle(Vector2.ZERO, 14.0 * (1.0 - _age / 0.06), Color(1, 0.9, 0.95, 0.9))
