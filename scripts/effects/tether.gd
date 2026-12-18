extends "res://scripts/effects/neon_paint.gd"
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
		target.hit(amount, target.global_position - Vector2(0, 110), Vector2.ZERO, {"player": true, "ability": true, "kind": "ability", "source": "life_drain"})
		player.heal(amount * 0.5 * (1.15 if Run.chip_set(28,2) else 1.))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(target) or not is_instance_valid(player):
		return
	var a: Vector2 = player.global_position - Vector2(0, 110.0 + player.height + player._vault_lift)
	var b: Vector2 = target.global_position - Vector2(0, 110.0 + target.height)
	var normal := b.direction_to(a).orthogonal()
	var path := PackedVector2Array()
	for i in 41:
		var k := i / 40.0
		path.append(b.lerp(a, k) + normal * (sin(k * 11 - _t * 12) * 18 * sin(k * PI)))
	draw_polyline(path, Color(MINT, 0.25), 14, true)
	draw_polyline(path, Color(MINT, 0.8), 4, true)
	for i in 4:
		# One packet arrives at the player per quarter-second drain tick.
		var pos := path[int(fmod(_t + i * 0.25, 1) * 40)]
		_glow(pos, 23, MINT)
		_plus(pos, 8, Color.WHITE)
	_glow(a, 30 + 22 * (1 - _tick * 4), Color(MINT, 0.56))
