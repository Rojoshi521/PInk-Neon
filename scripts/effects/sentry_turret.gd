extends "res://scripts/effects/neon_paint.gd"
## Sentry Turret: sits where it was dropped and shoots the nearest enemy in range until its time
## runs out.

const Bullet = preload("res://scripts/effects/bullet.gd")

var life := 15.0
var reach := 650.0
var fire_every := 0.3
var damage := 10.0
var _t := 0.0
var _shot := 0.5
var _recoil := 0.0
var _aim := Vector2.RIGHT


func _process(delta: float) -> void:
	_t += delta
	_recoil = maxf(0.0, _recoil - delta * 9.0)
	if _t >= life:
		queue_free()
		return
	var target := _nearest()
	if target:
		_aim = (target.global_position - global_position).normalized()
		_shot -= delta
		if _shot <= 0.0:
			_shot = fire_every
			_recoil = 1.0
			var b := Bullet.take(Bullet) as Bullet
			b.direction = _aim
			b.speed = 2600.0
			b.max_distance = reach + 100.0
			b.damage = damage
			b.color = Color(1.0, 0.3, 0.3)
			b.info = {"player": true, "kind": "turret"}
			var p := get_tree().get_first_node_in_group("player")
			if p:
				var ex: Array[RID] = [p.get_rid(), p.get_node("Hitbox").get_rid(), p.get_node("FeetHitbox").get_rid()]
				b.exclude = ex
			b.height = 60.0
			get_parent().add_child(b)
			b.global_position = global_position + _aim * 26.0 - Vector2(0, 60)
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


func _draw() -> void:
	var center := Vector2(0, -60)
	_foot(33, SCARLET)
	for i in [-1, 1]:
		_strut(Vector2(i * 26, -3), Vector2(i * 12, -39), 12, PINK_LOW)
	center -= _aim * _recoil * 8
	_plate(center + Vector2(0, 7), Vector2(63, 48))
	_plate(center + Vector2(0, -16), Vector2(31, 14), PINK_HI)
	var face := center + _aim * 15
	_plate(face, Vector2(47, 30), SHELL)
	for i in [-1, 1]:
		_lens(face + Vector2(i * 10, 1), 7, SCARLET)
	if _recoil > 0.0:
		_star(face + _aim * 14, 25 * _recoil, GOLD, _t)
	if life - _t < 2.0:
		modulate.a = 0.75 + 0.25 * sin(_t * 18)
