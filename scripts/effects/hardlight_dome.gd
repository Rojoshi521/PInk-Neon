extends Node2D
## Hardlight Dome: a stationary bubble. Enemy shots coming in from outside stop at its edge
## (bullets, sniper shots, beams, grenade blasts); the player can shoot out of it freely.

var radius := 170.0
var life := 6.0
var _t := 0.0


func _ready() -> void:
	add_to_group("hardlight_dome")
	z_index = 26
	z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


## Is this floor point inside the dome?
func contains(p: Vector2) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.y * 2.0).length() <= radius


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade := clampf((life - _t) / 0.5, 0.0, 1.0) * clampf(_t / 0.2, 0.0, 1.0)
	var blink := 1.0 if life - _t > 1.0 or int(_t * 10.0) % 2 == 0 else 0.4
	var c := Color(0.35, 0.75, 1.0)
	# the base ring on the floor
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(c, 0.08 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, Color(c, 0.8 * fade * blink), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the dome itself: half an ellipse rising over the ring, with hex-ish ribs
	var h := radius * 1.1
	var pts := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		pts.append(Vector2(cos(a) * radius, sin(a) * h))
	draw_polyline(pts, Color(c, 0.6 * fade * blink), 2.5)
	for k in [0.33, 0.66]:
		var arc := PackedVector2Array()
		for i in 33:
			var a := PI + PI * i / 32.0
			arc.append(Vector2(cos(a) * radius, sin(a) * h * k - (1.0 - k) * 0.0))
		draw_polyline(arc, Color(c, 0.25 * fade), 1.5)
	var fill := PackedVector2Array(pts)
	draw_colored_polygon(fill, Color(c, 0.06 * fade))
