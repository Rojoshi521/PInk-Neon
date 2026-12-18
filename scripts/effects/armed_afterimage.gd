extends Node2D
## An armed afterimage (orange Ascension, Phantom Mode): a flickering copy of the player left
## behind by a dash that shoots at the nearest enemy for a few seconds, then fades.

const Bullet = preload("res://scripts/effects/bullet.gd")

var texture: Texture2D
var pose: Node2D
var flip := false
var sprite_offset := Vector2.ZERO
var sprite_scale := Vector2.ONE
var life := 3.0
var fire_every := 0.4
var damage := 12.0
var reach := 600.0
var _t := 0.0
var _shot := 0.2


func _ready() -> void:
	if pose:
		pose.scale = sprite_scale*2.
		pose.modulate = Color(1.0, 0.6, 0.25, 0.65)
		add_child(pose)
		return
	var s := Sprite2D.new()
	s.texture = texture
	s.flip_h = flip
	s.offset = sprite_offset
	s.scale = sprite_scale
	s.modulate = Color(1.0, 0.6, 0.25, 0.65)
	add_child(s)


func _process(delta: float) -> void:
	_t += delta
	modulate.a = (0.6 + 0.3 * sin(_t * 25.0)) * clampf((life - _t) / 0.4, 0.0, 1.0)
	_shot -= delta
	if _shot <= 0.0:
		_shot = fire_every
		_fire()
	if _t >= life:
		queue_free()


func _fire() -> void:
	var best: Node2D = null
	var best_d := reach
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true:
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return
	var b := Bullet.take(Bullet) as Bullet
	b.direction = (best.global_position - global_position).normalized()
	b.speed = 2600.0
	b.max_distance = reach + 100.0
	b.damage = damage * Run.mult("dmg")
	b.color = Color(1.0, 0.6, 0.25)
	b.info = {"player": true, "kind": "afterimage"}
	var p := get_tree().get_first_node_in_group("player")
	if p:
		var ex: Array[RID] = [p.get_rid(), p.get_node("Hitbox").get_rid(), p.get_node("FeetHitbox").get_rid()]
		b.exclude = ex
	b.height = 100.0
	get_parent().add_child(b)
	b.global_position = global_position - Vector2(0, 100)
