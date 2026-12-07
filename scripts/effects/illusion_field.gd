extends Node2D
## False Reality: a field of corrupted pink light. Enemies inside lose track of you and turn on
## each other (or on the two illusions of you it projects) until the field fades.

const Decoy = preload("res://scripts/effects/decoy.gd")

var radius := 380.0
var life := 6.0
var _t := 0.0


func _ready() -> void:
	z_index = -7
	z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	# two illusions of the player
	var p := get_tree().get_first_node_in_group("player")
	if p:
		for k in 2:
			var d := Decoy.new()
			d.texture = p.sprite.sprite_frames.get_frame_texture(p.sprite.animation, p.sprite.frame)
			d.flip = p.sprite.flip_h
			d.sprite_offset = p.sprite.offset
			d.sprite_scale = p.sprite.scale
			d.life = life
			d.retarget = false
			get_parent().add_child.call_deferred(d)
			d.position = p.global_position + Vector2(-170.0 if k == 0 else 170.0, 40.0 * (k * 2 - 1))


func _process(delta: float) -> void:
	_t += delta
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true:
			continue
		var d: Vector2 = n.global_position - global_position
		if Vector2(d.x, d.y * 2.0).length() <= radius:
			n.confuse(0.6)
	if _t >= life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade := clampf((life - _t) / 0.6, 0.0, 1.0) * clampf(_t / 0.3, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.2, 0.7, 0.08 * fade))
	for k in 3:
		var r := radius * (0.4 + 0.3 * k) + 10.0 * sin(_t * 4.0 + k)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.3, 0.8, 0.35 * fade), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
