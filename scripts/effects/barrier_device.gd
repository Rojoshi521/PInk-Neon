extends StaticBody2D
## A wall the player puts up in front of himself.
##   barricade - a solid block: stops bullets both ways (you shoot round it), can be shot down
##   magnetic  - an energy wall: enemies can't walk through it, enemy bullets that reach it
##               bounce back at them; you and your shots pass through

const Sparks = preload("res://scripts/effects/sparks.gd")

var kind := "barricade"
var life := 12.0
var length := 170.0
var facing := Vector2.RIGHT        ## which way it faces (the aim direction)
var hp := 400.0
var _t := 0.0
var _along := Vector2.RIGHT


func _ready() -> void:
	_along = Vector2(-facing.y, facing.x)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, 22.0)
	shape.shape = rect
	shape.rotation = _along.angle()
	add_child(shape)
	if kind == "barricade":
		collision_layer = 1            # blocks everyone and everything on layer 1 (bullets too)
	else:
		collision_layer = 16           # only blocks enemies (they collide with layer 16)
		var p := get_tree().get_first_node_in_group("player")
		if p:
			p.add_collision_exception_with(self)
	collision_mask = 0


func hit(damage: float, point: Vector2, direction: Vector2, _info := {}) -> void:
	if kind != "barricade":
		return
	hp -= damage
	if hp <= 0.0:
		var s := Sparks.new()
		s.global_position = point
		s.direction = -direction
		s.color = Color(0.4, 0.8, 1.0)
		s.count = 18
		get_parent().add_child(s)
		queue_free()


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	if kind == "magnetic":
		var p := get_tree().get_first_node_in_group("player")
		for b in get_tree().get_nodes_in_group("enemy_bullet"):
			var ground: Vector2 = b.global_position + Vector2(0, b.height)
			var rel := ground - global_position
			if absf(rel.dot(_along)) <= length / 2.0 and absf(rel.dot(facing)) < 18.0:
				# bounce it back: it's the player's bullet now
				b.remove_from_group("enemy_bullet")
				b.direction = b.direction.bounce(facing) if b.direction.dot(facing) < 0.0 else -b.direction
				b.info = {"player": true, "kind": "bullet"}
				b.color = Color(0.4, 0.8, 1.0)
				b._traveled = 0.0
				if p:
					var ex: Array[RID] = [p.get_rid(), p.get_node("Hitbox").get_rid(), p.get_node("FeetHitbox").get_rid()]
					b.exclude = ex
	queue_redraw()


func _draw() -> void:
	var fade := clampf((life - _t) / 0.5, 0.0, 1.0)
	var blink := life - _t > 2.0 or int(_t * 8.0) % 2 == 0
	var a := -_along * length / 2.0
	var b := _along * length / 2.0
	var h := 70.0 if kind == "barricade" else 110.0
	var poly := PackedVector2Array([a, b, b - Vector2(0, h), a - Vector2(0, h)])
	if kind == "barricade":
		draw_colored_polygon(poly, Color(0.12, 0.16, 0.26, fade))
		draw_polyline(PackedVector2Array([a, b, b - Vector2(0, h), a - Vector2(0, h), a]), Color(0.35, 0.75, 1.0, 0.9 * fade), 2.5)
		if blink:
			draw_line(a - Vector2(0, h * 0.35), b - Vector2(0, h * 0.35), Color(0.4, 0.85, 1.0, 0.8 * fade), 3.0)
	else:
		draw_colored_polygon(poly, Color(0.3, 0.7, 1.0, (0.18 + 0.05 * sin(_t * 6.0)) * fade))
		for k in 5:
			var y := h * (k + 1) / 6.0
			draw_line(a - Vector2(0, y), b - Vector2(0, y), Color(0.5, 0.85, 1.0, 0.3 * fade), 1.5)
		draw_line(a, a - Vector2(0, h), Color(0.6, 0.9, 1.0, fade), 4.0)
		draw_line(b, b - Vector2(0, h), Color(0.6, 0.9, 1.0, fade), 4.0)
