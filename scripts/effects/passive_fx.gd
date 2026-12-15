extends Node2D
## Short, local flashes and a traveling crescent. Positions use the same floor
## plane as the other effects, with height applied only to the drawing.
const AMBER := Color("#ffb634")
const LIME := Color("#b6ff35")
const REACH := 460.0

var kind := ""
var life := .3
var age := 0.0
var direction := Vector2.ZERO
var elevation := 0.0
var struck := {}
var origin := Vector2.ZERO


static func _make(parent: Node, effect: String, duration: float):
	var fx = load("res://scripts/effects/passive_fx.gd").new()
	fx.kind = effect
	fx.life = duration
	fx.z_index = 23
	fx.z_as_relative = false
	parent.add_child(fx)
	return fx


static func afterimage(actor: Node, color: Color) -> void:
	var sprite: AnimatedSprite2D = actor.sprite
	var frames := sprite.sprite_frames
	if not frames or not frames.has_animation(sprite.animation) or sprite.frame >= frames.get_frame_count(sprite.animation):
		# Articulated enemies draw their parts directly. Leave an exposure
		# frame at the hit position even if the enemy dies before the echo.
		var exposure = _make(actor.get_parent(), "exposure", .35)
		exposure.global_position = sprite.global_position - Vector2(0, 85)
		exposure.modulate = color
		return
	var ghost := Sprite2D.new()
	ghost.texture = frames.get_frame_texture(sprite.animation, sprite.frame)
	ghost.flip_h = sprite.flip_h
	ghost.offset = sprite.offset
	ghost.centered = sprite.centered
	ghost.z_index = 20
	ghost.z_as_relative = false
	ghost.modulate = Color(color * 2.5, .8)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ghost.material = mat
	actor.get_parent().add_child(ghost)
	ghost.global_transform = sprite.global_transform
	var t := ghost.create_tween()
	t.tween_property(ghost, "position", ghost.position + Vector2(-54, -12), .32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(ghost, "modulate:a", 0.0, .35)
	t.tween_callback(ghost.queue_free)


static func flash(player: Node) -> void:
	var fx = _make(player.get_parent(), "flash", .29)
	fx.global_position = player.global_position + player.muzzle_position()


static func freeze(foe: Node, duration: float) -> void:
	var fx = _make(foe, "freeze", duration)
	fx.position = Vector2(0, -foe.height - 100)


static func crescent(player: Node, dir: Vector2) -> void:
	var fx = _make(player.get_parent(), "crescent", .36 / Run.Pace.PROJECTILE)
	fx.direction = dir
	fx.elevation = player.height
	fx.origin = player.global_position
	fx.global_position = fx.origin


func _physics_process(delta: float) -> void:
	age += delta
	if kind == "crescent":
		var next := origin + direction * REACH * minf(age / life, 1.0)
		var query := PhysicsRayQueryParameters2D.create(global_position, next, 1)
		var block := get_world_2d().direct_space_state.intersect_ray(query)
		if not block.is_empty() and not block.collider.is_in_group("npc") and not block.collider.is_in_group("player"):
			queue_free()
			return
		global_position = next
		for foe in get_tree().get_nodes_in_group("npc"):
			if foe.dead or foe in struck or foe.get("_hijacked") == true or absf(foe.height - elevation) > 90:
				continue
			var offset: Vector2 = foe.global_position - next
			if absf(offset.dot(direction)) <= 44 and absf(offset.cross(direction)) <= 100:
				struck[foe] = true
				foe.hit((Run.passive_value("perfect_step") + (20 if Run.skill("sharpen") else 0)) * Run.mult("dmg"), foe.global_position - Vector2(0, 100 + foe.height),
						direction, {"player": true, "kind": "perfect_step", "dash": true})
	if age >= life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := age / life
	if kind == "exposure":
		var fade := clampf(1.0-t, 0.0, 1.0)
		draw_set_transform(Vector2(-54,-12)*t, 0)
		draw_rect(Rect2(-49,-80,98,160),Color(Color.WHITE,.24*fade))
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := Vector2(x*49,y*80)
				draw_polyline(PackedVector2Array([corner-Vector2(18*x,0),corner,corner-Vector2(0,18*y)]),Color(Color.WHITE,fade),4.)
	elif kind == "flash":
		var fade := 1.0 - t
		for i in 4:
			draw_circle(Vector2.ZERO, (i + 1) * 27 * fade, Color(AMBER, .17 * fade))
		for i in 8:
			var ray := Vector2.RIGHT.rotated(i * PI / 4)
			var a := ray * (145 if i % 2 == 0 else 74) * fade
			var b := ray.orthogonal() * 14 * fade
			draw_colored_polygon(PackedVector2Array([a, b, -b]), Color(Color.WHITE, fade))
		draw_arc(Vector2.ZERO, 10 + t * 160, 0, TAU, 48, Color(AMBER, fade), 4, true)
	elif kind == "freeze":
		var box := Rect2(-64, -99, 128, 198)
		var fade := minf(1.0, (1.0 - t) * 5)
		draw_rect(box, Color(AMBER, (.05 + .18 * maxf(0.0, 1 - t * 6)) * fade))
		draw_rect(box, Color(AMBER, .66 * fade), false, 2)
		for y in range(-95, 96, 8):
			draw_line(Vector2(-64, y), Vector2(64, y), Color(AMBER, .1 * fade), 1)
		draw_rect(Rect2(34, -99, 30, 28), Color(AMBER, fade))
		for x in [-7, 7]:
			draw_rect(Rect2(46 + x, -93, 6, 16), Color(Color("#221223"), fade))
	elif kind == "crescent":
		draw_set_transform(Vector2(0, -elevation - 90), direction.angle())
		var fade := minf(1, (1 - t) * 5)
		for i in range(3, -1, -1):
			var points := PackedVector2Array()
			var rim := PackedVector2Array()
			for j in 33:
				var u := j / 16.0 - 1.0
				var point := Vector2(24 - 86 * u * u, u * 111)
				rim.append(point)
				if j > 0 and j < 32:
					points.append(point - Vector2((5 + i * 11) * (1 - u * u), 0))
			points.reverse()
			var glow := Color(Color.WHITE if i == 0 else LIME, fade * (1 - i * .26))
			draw_colored_polygon(rim + points, glow)
			draw_polyline(rim, glow, 1.3, true)
