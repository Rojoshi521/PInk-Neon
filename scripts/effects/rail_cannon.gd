extends "res://scripts/effects/neon_paint.gd"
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
			n.hit(damage, n.global_position - Vector2(0, 100+n.height), _target_dir, {"player": true, "kind": "rail"})
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(6.0)


func _draw() -> void:
	var origin := Vector2(0, -36)
	var charging := _beam_t < 0.0
	var k := clampf(_t / charge_time, 0, 1) if charging else 0.0
	var axis := _target_dir if charging else global_position.direction_to(_beam_to)
	_foot(34, SCARLET)
	_plate(Vector2(0, -21), Vector2(42, 25))
	var kick := 0.0 if charging else 1.0 - _beam_t / 0.35
	draw_set_transform(origin - axis * kick * 14, axis.angle(), Vector2.ONE)
	_plate(Vector2(8, 0), Vector2(85, 31))
	_plate(Vector2(-17, 0), Vector2(25, 40), SHELL)
	_beam(Vector2(-2, 0), Vector2(49, 0), SCARLET, 4 + k * 7)
	for i in 3:
		draw_rect(Rect2(-25 + i * 6, -10, 4, 20), GOLD if k * 3 > i else INK)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if charging:
		draw_line(origin + axis * 50, origin + axis * reach, Color(SCARLET, 0.15 + 0.35 * k), 2)
		_glow(origin + axis * 50, 20 + k * 36, SCARLET)
		_star(origin + axis * 50, 6 + k * 16, Color.WHITE, _t * 3)
	else:
		_beam(origin + axis * 35, origin + _beam_to - global_position, Color(SCARLET, kick), 18 * kick + 1)
		_star(origin + axis * 43, 36 * kick, Color.WHITE, _t * 4)
