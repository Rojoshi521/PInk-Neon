extends "res://scripts/effects/neon_paint.gd"
## A flickering copy of the player left behind by a dash (the Afterimage chip). Enemies that
## can see it shoot at it instead of you until it fades.

var texture: Texture2D
var flip := false
var sprite_offset := Vector2.ZERO
var sprite_scale := Vector2.ONE
var life := 2.5
var retarget := true      ## enemies switch to shooting at it (False Reality illusions: only confused ones do)
var explosive := false

# what henchmen read from their target
var height := 0.0
var dead := false
var state := "idle"
var on_piece: Node = null
var velocity := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	add_to_group("decoy")
	var s := Sprite2D.new()
	s.texture = texture
	s.flip_h = flip
	s.offset = sprite_offset
	s.scale = sprite_scale
	s.modulate = Color(1, 0.62, 0.14, 0.92) if explosive else Color(1.0, 0.5, 0.9, 0.6)
	add_child(s)
	if retarget:
		for n in get_tree().get_nodes_in_group("npc"):
			if n.get("dead") != true:
				n.player = self


func _process(delta: float) -> void:
	_t += delta
	modulate.a = (0.55 + 0.35 * sin(_t * 30.0)) * clampf((life - _t) / 0.4, 0.0, 1.0)
	if _t >= life:
		_end()
	if explosive or not retarget:
		queue_redraw()


func _draw() -> void:
	if explosive:
		var progress := clampf(_t / life, 0, 1)
		draw_set_transform(Vector2.ZERO, 0, ISO)
		draw_arc(Vector2.ZERO, 62, -PI / 2, -PI / 2 + TAU * (1 - progress), 48, GOLD, 8, true)
		for i in 6:
			var pos := Vector2.from_angle(i * TAU / 6 + _t * 2) * (62 + progress * 72)
			_star(pos, 16, GOLD, _t)
	elif not retarget:
		for i in 6:
			var y := -fmod(i * 31 + _t * 118, 186)
			var x := 21 * sin(_t * 17 + i)
			_beam(Vector2(x - 39, y), Vector2(x + 39, y), Color(PINK_HI, 0.7), 4)
		_glow(Vector2(0, -89), 104, Color(PINK_HI, 0.4))


func hit(_d: float, _p: Vector2, _dir: Vector2, _info := {}) -> void:
	pass


func _end() -> void:
	dead = true
	var p := get_tree().get_first_node_in_group("player")
	for n in get_tree().get_nodes_in_group("npc"):
		if n.player == self:
			n.player = p
	queue_free()
