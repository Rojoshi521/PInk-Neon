extends Node2D
## Sentry Turret: sits where it was dropped and shoots the nearest enemy in range until its time
## runs out.

const Bullet = preload("res://scripts/effects/bullet.gd")

var life := 15.0
var reach := 650.0
var fire_every := 0.3
var damage := 10.0
var _t := 0.0
var _shot := 0.5
var _aim := Vector2.RIGHT


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	var target := _nearest()
	if target:
		_aim = (target.global_position - global_position).normalized()
		_shot -= delta
		if _shot <= 0.0:
			_shot = fire_every
			var b := Bullet.new()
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
	var blink := life - _t > 2.0 or int(_t * 8.0) % 2 == 0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for a in [-0.6, 0.6, PI / 2.0]:
		draw_line(Vector2(0, -40), Vector2(cos(a) * 24.0, sin(a) * 10.0), Color(0.3, 0.25, 0.3), 4.0)
	draw_rect(Rect2(-16, -72, 32, 28), Color(0.2, 0.16, 0.2))
	draw_line(Vector2(0, -60), Vector2(0, -60) + _aim * 34.0, Color(0.35, 0.3, 0.35), 7.0)
	if blink:
		draw_circle(Vector2(0, -64), 5.0, Color(1.0, 0.25, 0.3))
		draw_circle(Vector2(0, -64), 12.0, Color(1.0, 0.25, 0.3, 0.3))
