extends Node2D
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
	var a: Vector2 = from_node.global_position - Vector2(0, 110.0 + from_node.height + from_node._vault_lift)
	var f := 1.0 - _t / 0.35
	draw_line(a, to - Vector2(0, 20), Color(1.0, 0.6, 0.2, 0.9 * f), 2.5)
	draw_circle(to - Vector2(0, 20), 6.0, Color(1.0, 0.75, 0.3, f))
