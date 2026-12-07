extends Node2D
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
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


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
	var k := _t / pull_time
	draw_set_transform(Vector2.ZERO, _t * 4.0, Vector2(1.0, 0.5))
	for i in 4:
		var r := pull_reach * fmod(1.0 - k * 2.0 + i * 0.25, 1.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU * 0.8, 40, Color(0.35, 0.65, 1.0, 0.5 * (1.0 - r / pull_reach)), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 30.0 + 20.0 * k, Color(0.05, 0.0, 0.15, 0.8))
	draw_arc(Vector2.ZERO, 30.0 + 20.0 * k, 0.0, TAU, 32, Color(0.5, 0.8, 1.0, 0.9), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
