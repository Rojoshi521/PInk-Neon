extends "res://scripts/effects/neon_paint.gd"
## The player's Arc Mine (V): flies in an arc to where you threw it, arms, then blows up when an
## enemy comes close - or by itself when its time runs out.

const Explosion = preload("res://scripts/effects/explosion.gd")

var from := Vector2.ZERO
var to := Vector2.ZERO
var damage := 70.0
var radius := 140.0
var life := 6.0
var trigger_radius := 90.0
var abilities: Node = null
var hidden_mine := false      ## Proximity Mine: dropped (no throw), hard to see
var _t := 0.0
const FLIGHT := 0.35
const ARM := 0.5


func _ready() -> void:
	z_index = 25
	z_as_relative = false
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	if _t > FLIGHT + ARM:
		var go := _t >= FLIGHT + life
		if not go:
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true:
					var d: Vector2 = n.global_position - to
					if Vector2(d.x, d.y * 2.0).length() <= trigger_radius:
						go = true
						break
		if go:
			Explosion.blast(get_parent(), to, radius, damage, Color(1.0, 0.3, 0.8),
				{"player": true, "ability": true, "kind": "ability", "source": "arc_mine", "electric": true, "stagger": 0.6, "knockback": 280.0})
			if abilities and is_instance_valid(abilities):
				abilities.mine_exploded(to, radius)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if hidden_mine:
		# A quick arming flash, then just a faint periodic locator.
		var arm := clampf(_t / (FLIGHT + ARM), 0, 1)
		var flash := pow(maxf(0, cos((_t - FLIGHT - ARM) * 5.5)), 14)
		modulate.a = 0.38 + 0.55 * maxf(1 - arm, flash)
		draw_set_transform(to, 0, ISO)
		draw_circle(Vector2.ZERO, 19, INK)
		draw_circle(Vector2.UP * 5, 16, PINK_LOW)
		draw_arc(Vector2.UP * 5, 12, 0, TAU * arm, 25, SCARLET, 4, true)
		_lens(Vector2.UP * 5, 3 + flash * 4, SCARLET)
		return
	var p := to
	if _t < FLIGHT:
		var k := _t / FLIGHT
		p = from.lerp(to, k) - Vector2(0, 90.0 * 4.0 * k * (1.0 - k) + 60.0 * (1.0 - k))
	draw_set_transform(to, 0.0, Vector2(1.0, 0.5))
	if _t > FLIGHT + ARM:
		draw_arc(Vector2.ZERO, trigger_radius, 0.0, TAU, 36, Color(1.0, 0.3, 0.8, 0.35), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(p, 9.0, Color(0.12, 0.1, 0.14))
	draw_circle(p, 6.0, Color(0.3, 0.25, 0.35))
	var blink := 0.12 if _t > FLIGHT + life - 1.0 else 0.35
	if _t < FLIGHT + ARM or fmod(_t, blink * 2.0) < blink:
		draw_circle(p + Vector2(0, -3), 3.5, Color(1.0, 0.3, 0.8))
		draw_circle(p + Vector2(0, -3), 10.0, Color(1.0, 0.3, 0.8, 0.3))
