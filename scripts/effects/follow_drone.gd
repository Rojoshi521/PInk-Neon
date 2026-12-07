extends Node2D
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
	var blink := life - _t > 2.0 or int(_t * 8.0) % 2 == 0
	draw_circle(Vector2.ZERO, 11.0, Color(0.15, 0.13, 0.18))
	draw_line(Vector2(-22, -2), Vector2(22, -2), Color(0.3, 0.28, 0.35), 3.0)
	if blink:
		draw_circle(Vector2(0, 2), 5.0, color)
		draw_circle(Vector2(0, 2), 13.0, Color(color, 0.3))
	for z in _zaps:
		draw_line(Vector2.ZERO, z[0], Color(color, 1.0), 2.0)
