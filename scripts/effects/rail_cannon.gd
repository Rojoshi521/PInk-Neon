extends Node2D
## Rail Cannon: a stationary cannon. It picks the nearest enemy (or the way you aimed), charges
## up with a growing glow and an aiming line, then fires a beam that goes through everyone in
## its path. Three shots, then it's gone.

var damage := 150.0
var shots := 3
var charge_time := 1.5
var aim := Vector2.RIGHT
var reach := 1600.0
var _t := 0.0
var _beam_t := -1.0
var _beam_to := Vector2.ZERO
var _target_dir := Vector2.RIGHT


func _ready() -> void:
	_target_dir = aim


func _process(delta: float) -> void:
	_t += delta
	if _beam_t >= 0.0:
		_beam_t += delta
		if _beam_t > 0.35:
			_beam_t = -1.0
			if shots <= 0:
				queue_free()
				return
	var t := _nearest()
	if t:
		_target_dir = (t.global_position - global_position).normalized()
	if _t >= charge_time and _beam_t < 0.0 and shots > 0:
		_fire()
	queue_redraw()


func _nearest() -> Node2D:
	var best: Node2D = null
	var best_d := reach
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true:
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _fire() -> void:
	shots -= 1
	_t = 0.0
	_beam_t = 0.0
	var a := global_position
	var b := a + _target_dir * reach
	_beam_to = b
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(n.global_position, a, b)
		if closest.distance_to(n.global_position) < 40.0:
			n.hit(damage, n.global_position - Vector2(0, 100), _target_dir, {"player": true, "kind": "rail"})
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(6.0)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-22, -44, 44, 30), Color(0.22, 0.14, 0.16))
	draw_line(Vector2(0, -36), Vector2(0, -36) + _target_dir * 50.0, Color(0.4, 0.25, 0.28), 10.0)
	var k := clampf(_t / charge_time, 0.0, 1.0) if _beam_t < 0.0 else 0.0
	if shots > 0 and _beam_t < 0.0:
		draw_line(Vector2(0, -36), Vector2(0, -36) + _target_dir * 1600.0, Color(1.0, 0.2, 0.3, 0.15 + 0.35 * k), 1.5)
		draw_circle(Vector2(0, -36) + _target_dir * 50.0, 4.0 + 12.0 * k, Color(1.0, 0.3, 0.35, 0.4 + 0.5 * k))
	if _beam_t >= 0.0:
		var f := 1.0 - _beam_t / 0.35
		var to := _beam_to - global_position - Vector2(0, 36)
		draw_line(Vector2(0, -36), to, Color(1.0, 0.25, 0.35, 0.6 * f), 22.0 * f)
		draw_line(Vector2(0, -36), to, Color(1.0, 0.9, 0.9, f), 6.0 * f)
