extends Node2D
## An empty shell that pops out of the gun, tumbles, bounces on the floor and fades away.
## Its position is where it is on the floor; "height" is how far above the floor it is.

var velocity := Vector2.ZERO          ## Sideways movement across the floor.
var height := 40.0
var height_speed := 260.0             ## Upward speed.
var length := 7.0                     ## Rifle shells are longer.

const GRAVITY := 1400.0
var _spin := 0.0
var _angle := 0.0
var _bounces := 0
var _resting_time := 0.0


func _ready() -> void:
	_spin = randf_range(-25.0, 25.0)
	_angle = randf() * TAU


func _process(delta: float) -> void:
	if _bounces < 2:
		height_speed -= GRAVITY * delta
		height += height_speed * delta
		position += velocity * delta
		_angle += _spin * delta
		if height <= 0.0:
			height = 0.0
			height_speed = -height_speed * 0.35
			velocity *= 0.45
			_spin *= 0.5
			_bounces += 1
	else:
		_resting_time += delta
		if _resting_time > 2.0:
			modulate.a = 1.0 - (_resting_time - 2.0)
			if modulate.a <= 0.0:
				queue_free()
	queue_redraw()


func _draw() -> void:
	if height > 0.0:
		draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3)) # tiny shadow on the floor
	draw_set_transform(Vector2(0, -height), _angle, Vector2.ONE)
	draw_rect(Rect2(-length / 2.0, -1.8, length, 3.6), Color(0.86, 0.66, 0.3))
	draw_rect(Rect2(-length / 2.0, -1.8, length * 0.3, 3.6), Color(0.6, 0.42, 0.18))
