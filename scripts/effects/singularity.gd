extends "res://scripts/effects/neon_paint.gd"
## Singularity: a gravity well on the floor. For a couple of seconds it drags nearby enemies and
## their bullets toward the middle, then collapses in a damaging implosion.

const Explosion = preload("res://scripts/effects/explosion.gd")

var radius := 200.0          ## implosion size
var damage := 80.0
var pull_time := 2.0
var pull_reach := 420.0
var abilities: Node = null
var _t := 0.0


func _ready() -> void:
	z_index = 24
	z_as_relative = false


func _process(delta: float) -> void:
	_t += delta
	if _t < pull_time:
		for n in get_tree().get_nodes_in_group("npc"):
			if n.get("dead") == true:
				continue
			var to: Vector2 = global_position - n.global_position
			if to.length() < pull_reach and to.length() > 20.0:
				n.stagger(0.15, to.normalized() * 260.0)
		for b in get_tree().get_nodes_in_group("enemy_bullet"):
			var tb: Vector2 = global_position - (b.global_position + Vector2(0, b.height))
			if tb.length() < pull_reach:
				b.direction = b.direction.lerp(tb.normalized(), 0.2).normalized()
	else:
		Explosion.blast(get_parent(), global_position, radius, damage, Color(0.3, 0.6, 1.0),
			{"player": true, "ability": true, "kind": "ability", "stagger": 0.6, "knockback": 120.0})
		if abilities and is_instance_valid(abilities):
			abilities.singularity_done(global_position, radius)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / pull_time, 0.0, 1.0)
	var core := 23 + 30 * smoothstep(0, 0.83, k) - 39 * smoothstep(0.87, 1.0, k)
	_glow(Vector2.ZERO, core * 3.5, Color(ICE, 0.64))
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.61))
	for i in 6:
		var phase := i * TAU / 6 + 5.0 * _t + 6.0 * k * k
		var last := Vector2.from_angle(phase) * core
		for j in range(1, 17):
			var u := j / 16.0
			var axis := Vector2.from_angle(phase - 2.5 * u)
			var point := axis * (core + u * u * (pull_reach * 0.8 - core))
			var c := ICE if i % 2 else Color("#367cff")
			draw_line(last, point, Color(c, 1 - u * u), 2 + 23 * (1 - u), true)
			last = point
		var f := 1 - fposmod(_t * 1.7 + 0.21 * i, 1)
		var rock := Vector2.from_angle(phase - 2.5 * f) * (core + f * f * pull_reach * 0.8)
		_star(rock, 7 + 9 * f, EDGE if i % 2 else Color.WHITE, phase)
	draw_circle(Vector2.ZERO, core, Color("#09041c"))
	draw_arc(Vector2.ZERO, core, 0, TAU, 48, ICE, 8, true)
	draw_arc(Vector2.ZERO, core + 2, _t * 9, _t * 9 + PI, 32, Color.WHITE, 4, true)
