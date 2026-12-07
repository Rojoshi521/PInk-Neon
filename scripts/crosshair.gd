extends Node2D
## A neon crosshair that replaces the mouse pointer while a weapon is out.
## It spreads open briefly each time you fire.

@export var color := Color(1.0, 0.35, 0.75)
@export var gap := 3.0          ## Space between the center and the lines (when perfectly accurate).
@export var line_length := 10.0

var player: Node
var _spread := 0.0


func _process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	var armed: bool = player.weapon() != ""
	visible = armed
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if armed else Input.MOUSE_MODE_VISIBLE
	position = get_viewport().get_mouse_position()
	# Open up with recoil, then settle back.
	_spread = maxf(_spread * exp(-12.0 * delta), player.recoil_offset.length() * 1.2)
	queue_redraw()


func _draw() -> void:
	# Tighter while aiming (follows the gun's spread), plus a kick from recoil.
	var g: float = gap + (player.current_spread * 0.8 if player != null else 0.0) + _spread
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = dir * g
		var b: Vector2 = dir * (g + line_length)
		draw_line(a, b, Color(0, 0, 0, 0.7), 5.0)  # dark outline so it shows on bright areas
		draw_line(a, b, color, 2.0)
	draw_circle(Vector2.ZERO, 2.5, Color(0, 0, 0, 0.7))
	draw_circle(Vector2.ZERO, 1.5, Color(1, 1, 1))
