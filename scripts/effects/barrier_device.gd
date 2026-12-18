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
		var s := Sparks.take(Sparks) as Sparks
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
				b.info = {"player": true, "kind": "bullet", "equipment": "magnetic_barrier"}
				b.color = Color(0.4, 0.8, 1.0)
				b._traveled = 0.0
				if p:
					var ex: Array[RID] = [p.get_rid(), p.get_node("Hitbox").get_rid(), p.get_node("FeetHitbox").get_rid()]
					b.exclude = ex
	queue_redraw()


func _draw() -> void:
	var solid := kind == "barricade"
	var c := Color("#19ddff")
	modulate.a = clampf((life - _t) / 0.5, 0, 1)
	var a := -_along * length * 0.5
	var b := -a
	var up := Vector2.UP * (70 if solid else 110) * smoothstep(0.0, 0.18, _t)
	var field := Color("#442348") if solid else Color(c, 0.15 + 0.07 * sin(_t * 6))
	# A wall parallel to the camera has no projected face.
	if absf(_along.x) > 0.03 and up.length() > 1:
		draw_colored_polygon([a, b, b + up, a + up], field)
		if solid:
			draw_line(a + up, b + up, Color("#fa4296"), 10, true)
			draw_line(a, b, Color("#190d2e"), 11, true)
			var n := maxi(1, int(length / 28))
			for i in n:
				var pos := a.lerp(b, (i + 0.5) / n)
				draw_line(pos, pos + _along * 11 + up * 0.24, Color("#ffb434"), 9, true)
		else:
			for i in 3:
				var shift := up * fposmod(_t * 0.5 + i / 3.0, 1)
				draw_line(a + shift, b + shift, Color(c, 0.48), 3, true)
			for i in 4:
				var pos := a.lerp(b, (i + 0.5) / 4) + up * 0.5
				var hex := PackedVector2Array()
				for j in 7:
					var v := Vector2.from_angle(j * TAU / 6)
					hex.append(pos + _along * v.x * length * 0.122 + up * v.y * 0.27)
				draw_polyline(hex, Color(c, 0.45 + sin(_t * 5 + i) * 0.35), 3, true)
	var top := up * (0.66 if solid else 1.0)
	draw_line(a + top, b + top, Color(c, 0.26), 20, true)
	draw_line(a + top, b + top, c, 7, true)
	draw_line(a + top, b + top, Color.WHITE, 3, true)
	for pos in [a, b]:
		draw_line(pos, pos + up, Color("#190d2e"), 22, true)
		draw_line(pos, pos + up, Color("#a31b61"), 15, true)
		draw_line(pos, pos + up, c, 4, true)
		for tip in [pos, pos + up]:
			draw_circle(tip, 14, Color("#190d2e"))
			draw_circle(tip, 11, Color("#ff4099"))
			draw_circle(tip, 6, Color.WHITE if life - _t > 2 or sin(_t * 20) > 0 else c)
