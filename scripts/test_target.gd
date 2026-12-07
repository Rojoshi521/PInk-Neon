extends StaticBody2D
## A shooting-practice post. Blocks walking (its base), takes bullets (its whole body),
## flashes and wobbles when hit, and counts how many times it's been hit.
##
## Anything bullets should be able to hit needs a hitbox on physics layer 2 and a
## hit(damage, point, direction) function, like this one.

@export var size := Vector2(70, 170)   ## Width and height on screen.
@export var color := Color(0.0, 0.85, 1.0) ## Neon outline color.

var hits := 0
var _flash := 0.0
var _wobble := Vector2.ZERO


func _ready() -> void:
	# The base: a flat oval on the floor that the player bumps into (layer 1).
	collision_layer = 1
	var base := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = size.x * 0.5
	base.shape = circle
	base.scale = Vector2(1, 0.5)
	add_child(base)

	# The hitbox: the whole post as drawn, on layer 2 (what bullets look for).
	var hitbox := Area2D.new()
	hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(0, -size.y / 2.0)
	hitbox.add_child(shape)
	add_child(hitbox)


func hit(_damage: float, _point: Vector2, direction: Vector2, _info := {}) -> void:
	hits += 1
	_flash = 1.0
	_wobble = direction * 6.0


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_wobble = _wobble.lerp(Vector2.ZERO, 1.0 - exp(-20.0 * delta))
	queue_redraw()


func _draw() -> void:
	# Shadow on the floor.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, size.x * 0.6, Color(0, 0, 0, 0.4))
	draw_set_transform(_wobble, 0.0, Vector2.ONE)
	var r := Rect2(-size.x / 2.0, -size.y, size.x, size.y)
	draw_rect(r, Color(0.08, 0.06, 0.12).lerp(Color(1, 1, 1), _flash * 0.8))
	draw_rect(r, color.lerp(Color(1, 1, 1), _flash), false, 3.0)
	# Bullseye rings.
	var c := Vector2(0, -size.y * 0.62)
	draw_arc(c, size.x * 0.32, 0, TAU, 24, Color(1, 0.3, 0.7), 3.0)
	draw_arc(c, size.x * 0.14, 0, TAU, 16, Color(1, 0.3, 0.7), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, -size.y - 10.0), str(hits),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, color)
