extends Node2D
## A gadget thrown in an arc from the player to a spot on the floor. When it lands it calls
## `on_land` with the landing spot (Cluster Grenade, EMP Grenade, Nanite Canister, Prism
## Grenade, Stasis Projector...).

var from := Vector2.ZERO
var to := Vector2.ZERO
var flight := 0.5
var color := Color(1, 0.4, 0.8)
var on_land: Callable
var _t := 0.0


func _ready() -> void:
	z_index = 25
	z_as_relative = false
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	if _t >= flight:
		if on_land.is_valid():
			on_land.call(to)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / flight
	var p := from.lerp(to, k) - Vector2(0, 110.0 * 4.0 * k * (1.0 - k) + 90.0 * (1.0 - k))
	draw_set_transform(from.lerp(to, k), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(p, 8.0, Color(0.12, 0.1, 0.14))
	draw_circle(p + Vector2(0, -3), 4.0, color)
	draw_circle(p + Vector2(0, -3), 10.0, Color(color, 0.3))
