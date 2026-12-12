extends "res://scripts/effects/neon_paint.gd"
## A small drone that floats beside the player until its time runs out.
## kind:
##   guardian     - shoots down enemy bullets coming at you
##   interference - every few seconds cancels nearby enemies' special attacks
##   harvest      - brings nearby health packs to you; enemies killed near you heal you

var kind := "guardian"
var life := 12.0
var color := Color(0.3, 0.7, 1.0)
var _t := 0.0
var _tick := 0.0
var _zaps := []
var _pos := Vector2.ZERO


func _ready() -> void:
	z_index = 30
	z_as_relative = false
	var p := get_tree().get_first_node_in_group("player")
	if p:
		_pos = p.global_position
	global_position = _pos


func _process(delta: float) -> void:
	_t += delta
	_tick += delta
	var p := get_tree().get_first_node_in_group("player")
	if _t >= life or p == null or p.get("dead") == true:
		queue_free()
		return
	# float beside him, bobbing
	var want: Vector2 = p.global_position + Vector2(60.0 * cos(_t * 1.3), 26.0 * sin(_t * 1.3)) - Vector2(0, 170.0 + p.height + 8.0 * sin(_t * 4.0))
	_pos = _pos.lerp(want, minf(1.0, delta * 6.0))
	global_position = _pos
	match kind:
		"guardian":
			if _tick >= 0.2:
				_tick = 0.0
				var best: Node2D = null
				var best_d := 260.0
				for b in get_tree().get_nodes_in_group("enemy_bullet"):
					var d: float = b.global_position.distance_to(p.global_position - Vector2(0, 100))
					if d < best_d:
						best_d = d
						best = b
				if best:
					_zaps.append([best.global_position - global_position, 0.12])
					best.queue_free()
		"interference":
			if _tick >= 2.5:
				_tick = 0.0
				for n in get_tree().get_nodes_in_group("npc"):
					if n.get("dead") == true or n.global_position.distance_to(p.global_position) > 450.0:
						continue
					if "_move" in n and n._move in ["aim", "snipe", "throw", "roll"]:
						n._move = ""
						n.stagger(0.4)
						_zaps.append([n.global_position - Vector2(0, 110) - global_position, 0.2])
					if n.get("_burst_left") != null and n._burst_left > 0:
						n._burst_left = 0
		"harvest":
			p.harvest_time = 0.3
			for b in get_tree().get_nodes_in_group("health_pack"):
				if b.global_position.distance_to(p.global_position) < 450.0 and b._away <= 0.0:
					b.global_position = b.global_position.move_toward(p.global_position, 500.0 * delta)
	for z in _zaps:
		z[1] -= delta
	_zaps = _zaps.filter(func(z): return z[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(9 * _t)
	var blink := 1.0 if life - _t > 2.0 or int(_t * 8) % 2 == 0 else 0.45
	_glow(Vector2.ZERO, 52, Color(color, blink * 0.55))
	if kind == "guardian":
		for side in [-1, 1]:
			var tip := Vector2(side * 40, 2 - pulse * 10)
			_panel([Vector2(0, -15), tip, Vector2(side * 12, 6), Vector2(side * 6, 20)], PINK_LOW)
			_beam(Vector2(8 * side, -10), tip, ICE, 3)
		_panel([Vector2(0, -19), Vector2(15, -9), Vector2(12, 9), Vector2(0, 21), Vector2(-12, 9), Vector2(-15, -9)], SHELL)
		_lens(Vector2.ZERO, 6 + pulse * 2, ICE)
	else:
		for side in [-1, 1]:
			for row in (2 if kind == "interference" else 1):
				var pos := Vector2(side * (22 + row * 5), -11 + row * 20)
				_strut(Vector2.ZERO, pos, 6, PINK_LOW)
				draw_set_transform(pos, 0, ISO)
				draw_circle(Vector2.ZERO, 16, INK)
				draw_arc(Vector2.ZERO, 14, 0, TAU, 32, color, 3, true)
				var rotor := Vector2.from_angle(_t * side * 20) * 12
				_beam(-rotor, rotor, color, 4)
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		_plate(Vector2(0, 2), Vector2(35, 26))
		if kind == "interference":
			_dish(Vector2(0, -13), sin(_t * 2) * 0.55, _tick, VIOLET)
			_lens(Vector2(0, 3), 6, VIOLET)
		else:
			_plus(Vector2(0, 3), 9, MINT)
			for i in 3:
				var k := fmod(_t * 1.6 + i / 3.0, 1)
				_plus(Vector2(10 * sin(i * 2 + k), 55 - 38 * k), 5, Color(MINT, k))
	for z in _zaps:
		_beam(Vector2.ZERO, z[0], color, 5)
		_star(z[0], 14, Color.WHITE)
