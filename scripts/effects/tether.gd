extends Node2D
## Life Drain: a green energy line from the player to an enemy that hurts it and heals you (half
## the damage) until it runs out, the enemy dies, or you get too far apart.

var player: Node
var target: Node
var life := 5.0
var dps := 20.0
var reach := 850.0
var _t := 0.0
var _tick := 0.0


func _ready() -> void:
	z_index = 28
	z_as_relative = false
	global_position = Vector2.ZERO
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	if _t >= life or player == null or not is_instance_valid(player) or player.dead \
			or target == null or not is_instance_valid(target) or target.dead \
			or player.global_position.distance_to(target.global_position) > reach:
		queue_free()
		return
	_tick += delta
	if _tick >= 0.25:
		_tick -= 0.25
		var amount := dps * 0.25
		target.hit(amount, target.global_position - Vector2(0, 110), Vector2.ZERO, {"player": true, "ability": true, "kind": "ability"})
		player.heal(amount * 0.5)
	queue_redraw()


func _draw() -> void:
	if target == null or not is_instance_valid(target):
		return
	var a: Vector2 = player.global_position - Vector2(0, 110.0 + player.height)
	var b: Vector2 = target.global_position - Vector2(0, 110.0 + target.height)
	var wob := Vector2(0, 8.0 * sin(_t * 18.0))
	var mid := (a + b) / 2.0 + wob
	draw_polyline(PackedVector2Array([a, mid, b]), Color(0.3, 1.0, 0.45, 0.35), 8.0)
	draw_polyline(PackedVector2Array([a, mid, b]), Color(0.7, 1.0, 0.75, 0.9), 2.5)
	draw_circle(b, 10.0 + 3.0 * sin(_t * 12.0), Color(0.4, 1.0, 0.5, 0.5))
