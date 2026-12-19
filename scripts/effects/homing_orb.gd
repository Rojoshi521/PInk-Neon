extends "res://scripts/effects/neon_paint.gd"
## Ricochet Array: a homing bolt. It curves onto an enemy, hits it, then bounces on to the nearest
## enemy it hasn't hit yet - a bit weaker each time - until it runs out of bounces.

var target: Node = null
var damage := 20.0
var velocity := Vector2.ZERO
var bounces := 4
var speed := 900.0
var explode_radius := 0.0      ## > 0: blows up on hitting (Seeker Drone) instead of bouncing
var _hit := []
var _t := 0.0
var _trail := []
var pinball := false


func _ready() -> void:
	z_index = 27
	z_as_relative = false
	if explode_radius > 0 or pinball:
		return
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	delta *= Run.Pace.PROJECTILE
	_t += delta
	if _t > 6.0:
		queue_free()
		return
	if target == null or not is_instance_valid(target) or target.dead:
		target = _next()
		if target == null:
			queue_free()
			return
	var aim: Vector2 = target.global_position - Vector2(0, 100.0 + target.height)
	var want := (aim - global_position).normalized() * speed
	velocity = velocity.lerp(want, minf(1.0, delta * 6.0))
	global_position += velocity * delta
	_trail.push_front(global_position)
	if _trail.size() > 10:
		_trail.pop_back()
	if global_position.distance_to(aim) < 30.0:
		if explode_radius > 0.0:
			load("res://scripts/effects/explosion.gd").blast(get_parent(), target.global_position, explode_radius, damage, Color(1.0, 0.3, 0.3),
				{"player": true, "kind": "explosive", "stagger": 0.5, "knockback": 250.0})
			queue_free()
			return
		target.hit(damage, aim, velocity.normalized(), {"player":true,"ability":true,"kind":"ability","source":"ricochet_array","ricocheted":not _hit.is_empty()})
		_hit.append(target)
		bounces -= 1
		damage *= 0.75
		if bounces < 0:
			queue_free()
			return
		target = _next()
	queue_redraw()


func _next() -> Node:
	var best: Node = null
	var best_d := 700.0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true or _hit.has(n):
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _draw() -> void:
	for i in range(1, _trail.size()):
		var f := 1.0 - float(i) / _trail.size()
		draw_line(_trail[i] - global_position, _trail[i - 1] - global_position, Color(SCARLET, f), 1 + f * 10, true)
	if pinball:
		draw_circle(Vector2.ZERO,16.,Color("170f23"))
		draw_circle(Vector2.ZERO,13.,Color.from_hsv(fposmod(_t+_hit.size()*.19,1.),.7,1.))
		draw_circle(Vector2(-4,-5),5.,Color.WHITE)
		draw_string(preload("res://scripts/metro_ui.gd").font(),Vector2(-27,-21),str(_hit.size()+1)+"x",HORIZONTAL_ALIGNMENT_CENTER,54,18,Color("ffe25f"))
		return
	_glow(Vector2.ZERO, 32, SCARLET)
	if explode_radius > 0.0:
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		for side in [-1, 1]:
			var tip := Vector2(-25, side * (18 + 4 * sin(_t * 12)))
			_panel([Vector2(24, 0), tip, Vector2(-9, 0)], PINK_LOW)
			_beam(tip, Vector2(18, 0), SCARLET, 3)
		_lens(Vector2.ZERO, 7, SCARLET)
	else:
		_star(Vector2.ZERO, 15 + 3 * sin(_t * 15), Color.WHITE, _t * 5)
