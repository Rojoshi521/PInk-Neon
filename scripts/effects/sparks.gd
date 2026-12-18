extends "res://scripts/effects/effect_pool.gd"
## A quick burst of glowing sparks where a bullet hits something.

var direction := Vector2.LEFT          ## The general way the sparks fly.
var color := Color(1.0, 0.5, 0.85)
var count := 10
var life := 0.28

var _age := 0.0
var _points := PackedVector2Array()
var _speeds := PackedVector2Array()
var _streaks := PackedVector2Array()
var _cores := PackedVector2Array()


func _reset_effect():
	direction = Vector2.LEFT
	color = Color(1.,.5,.85)
	count = 10
	life = .28
	_age = 0.


func _ready() -> void:
	reset_physics_interpolation()
	material = shared_material()
	var shown := ceili(count * (.25 if Graphics.particles==0 else (.55 if Graphics.particles==1 else 1.)))
	_points.resize(shown)
	_points.fill(Vector2.ZERO)
	_speeds.resize(shown)
	_streaks.resize(shown*2)
	_cores.resize(shown*2)
	# Quality changes must not shift combat's random sequence.
	for i in count:
		var v := direction.rotated(randf_range(-1.1, 1.1)) * randf_range(150.0, 520.0)
		if i<shown: _speeds[i] = v


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		_retire()
		return
	for i in _points.size():
		_speeds[i] *= 1.0 - 6.0 * delta
		_points[i] += _speeds[i] * delta
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - _age / life
	for i in _points.size():
		var p := _points[i]
		var v := _speeds[i]
		_streaks[i*2] = p
		_cores[i*2] = p
		_streaks[i*2+1] = p-v*.03
		_cores[i*2+1] = p-v*.015
	if not _streaks.is_empty():
		draw_multiline(_streaks,Color(color,fade),3.)
		draw_multiline(_cores,Color(1,.95,.85,fade),1.5)
	if _age < 0.06:
		draw_circle(Vector2.ZERO, 14.0 * (1.0 - _age / 0.06), Color(1, 0.9, 0.95, 0.9))
