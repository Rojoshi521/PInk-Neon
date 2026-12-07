extends Node2D
## A flickering copy of the player left behind by a dash (the Afterimage chip). Enemies that
## can see it shoot at it instead of you until it fades.

var texture: Texture2D
var flip := false
var sprite_offset := Vector2.ZERO
var sprite_scale := Vector2.ONE
var life := 2.5
var retarget := true      ## enemies switch to shooting at it (False Reality illusions: only confused ones do)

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
	s.modulate = Color(1.0, 0.5, 0.9, 0.6)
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


func hit(_d: float, _p: Vector2, _dir: Vector2, _info := {}) -> void:
	pass


func _end() -> void:
	dead = true
	var p := get_tree().get_first_node_in_group("player")
	for n in get_tree().get_nodes_in_group("npc"):
		if n.player == self:
			n.player = p
	queue_free()
