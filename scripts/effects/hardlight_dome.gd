extends "res://scripts/effects/neon_paint.gd"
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
	var fade := smoothstep(0, 0.5, life - _t)
	var blink := 1.0 if life - _t > 1.0 else 0.7 + 0.3 * cos(_t * 18)
	modulate.a = fade
	draw_set_transform(Vector2.ZERO, 0, ISO)
	draw_circle(Vector2.ZERO, radius, Color(ICE, 0.065))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(ICE, blink), 5, true)
	# Build the shell upwards, then sweep narrow bands across its curved surface.
	var h := 1.1 * smoothstep(0, 0.32, _t) + 0.01
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, h))
	var shell := PackedVector2Array()
	for i in 49:
		shell.append(Vector2.from_angle(PI + PI * i / 48) * radius)
	draw_colored_polygon(shell, Color("#137aff18"))
	draw_polyline(shell, Color(ICE, 0.24), 15, true)
	draw_polyline(shell, Color(ICE, blink), 4, true)
	for j in 2:
		var theta := fmod(_t * 0.45 + j * 0.5, 1) * PI / 2
		var center := Vector2.UP * radius * h * sin(theta)
		draw_set_transform(center, 0, ISO)
		draw_arc(Vector2.ZERO, radius * cos(theta), 0, PI, 40, Color(ICE, 0.36 * sin(theta * 2)), 3, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in 4:
		var a := PI + fmod(i * 0.25 + _t * 0.22, 1) * PI
		var pos := Vector2(cos(a), sin(a) * h) * radius
		_glow(pos, 29, ICE)
		_star(pos, 14, Color.WHITE, _t)
