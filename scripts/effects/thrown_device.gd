extends "res://scripts/effects/neon_paint.gd"
## A gadget thrown in an arc from the player to a spot on the floor. When it lands it calls
## `on_land` with the landing spot (Cluster Grenade, EMP Grenade, Nanite Canister, Prism
## Grenade, Stasis Projector...).

var kind := "fragment"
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
	var k := clampf(_t / flight, 0, 1)
	var p := _arc(k)
	var small := kind == "fragment"
	draw_set_transform(from.lerp(to, k), 0, ISO)
	draw_circle(Vector2.ZERO, 10 + 5 * k, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in 5:
		var tail := _arc(maxf(0, k - 0.04 * (i + 1)))
		draw_circle(tail, (5 - i) * 1.6, Color(color, 0.54 - i * 0.1))
	draw_set_transform(p, k * TAU * signf(to.x - from.x + 0.001), Vector2.ONE)
	_glow(Vector2.ZERO, 22 if small else 42, color)
	match kind:
		"cluster_grenade":
			for i in 4:
				var tip := Vector2.from_angle(i * PI / 2) * (15 + 10 * k * k)
				_strut(Vector2.ZERO, tip, 5, PINK_LOW)
				_lens(tip, 6, SCARLET)
			_lens(Vector2.ZERO, 11, SCARLET)
		"emp_grenade":
			_plate(Vector2.ZERO, Vector2(23, 42), VIOLET.darkened(0.4))
			_bolt(Vector2.ZERO, 13, Color.WHITE)
		"nanite_canister":
			_plate(Vector2.ZERO, Vector2(30, 36), SHELL)
			_plate(Vector2(0, -16), Vector2(32, 10))
			_plus(Vector2(0, 1), 10, MINT)
		"prism_grenade":
			_strut(Vector2.ZERO, Vector2(0, 24), 10, PINK_LOW)
			draw_circle(Vector2.ZERO, 21, INK)
			for i in 6:
				draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(i * PI / 3) * 18,
					Vector2.from_angle((i + 1) * PI / 3) * 18], PALETTE[i])
			_star(Vector2.ZERO, 12, Color.WHITE)
		"stasis_projector":
			_plate(Vector2.ZERO, Vector2(29, 37))
			for side in [-1, 1]:
				draw_colored_polygon([Vector2.ZERO, Vector2(-10, side * 11), Vector2(10, side * 11)], VIOLET.lightened(0.55))
		_:
			_lens(Vector2.ZERO, 7, color)


func _arc(k: float) -> Vector2:
	return from.lerp(to, k) - Vector2(0, (1.0 - k) * (440.0 * k + 90.0))
