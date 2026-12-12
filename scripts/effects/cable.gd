extends "res://scripts/effects/neon_paint.gd"
## The Grappling Launcher's cable: a line from the player to where it hooked, for a moment.

var from_node: Node2D
var to := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	z_index = 29
	z_as_relative = false
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.35 or from_node == null or not is_instance_valid(from_node):
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(from_node):
		return
	var a: Vector2 = from_node.global_position - Vector2(0, 110.0 + from_node.height + from_node._vault_lift)
	var hook := a.lerp(to - Vector2(0, 20), minf(1.0, _t * 16))
	var dir := a.direction_to(hook)
	draw_line(a, hook, INK, 8, true)
	_beam(a, hook, GOLD, 3.5)
	for i in 4:
		var k := fposmod(i / 4.0 - _t * 3.5, 1)
		draw_circle(a.lerp(hook, k), 4, Color.WHITE)
	_plate(a, Vector2(31, 24))
	_lens(a, 7, GOLD)
	draw_set_transform(hook, dir.angle(), Vector2.ONE)
	for side in [-1, 1]:
		var tip := Vector2(7, side * (14 - _t * 23))
		_strut(Vector2(-10, 0), tip, 5, PINK_LOW)
		_strut(tip, Vector2(16, 0), 4, GOLD)
	if _t > 0.06 and _t < 0.18:
		_star(Vector2(14, 0), 28 * (0.18 - _t) / 0.12, Color.WHITE, _t * 8)
