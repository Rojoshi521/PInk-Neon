extends "res://scripts/effects/neon_paint.gd"
## A patch on the floor that hurts whoever stands in it, every so often, until it fades.
##  - the player's Kinetic Discharge trail (hurts enemies)
##  - fire left behind by grenades (hurts the player: an environmental hazard)

var radius := 90.0
var dps := 12.0                ## damage per second
var duration := 3.0
var color := Color(0.8, 0.4, 1.0)
var hurts_player := false
var heals_player := false     ## a healing light field instead (pink Major synergy)
var info := {}
var floor_lift := -1.
var _t := 0.0
var _tick := 0.0


func _ready() -> void:
	z_index = -7
	z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	_tick += delta
	if _tick >= 0.25:
		_tick -= 0.25
		_hurt(dps * 0.25)
	if _t >= duration:
		queue_free()
	queue_redraw()


func _hurt(amount: float) -> void:
	if heals_player:
		var hp := get_tree().get_first_node_in_group("player")
		if hp and hp.get("dead") != true and _inside(hp.global_position):
			hp.heal(amount)
		return
	if hurts_player:
		var p := get_tree().get_first_node_in_group("player")
		if p and floor_lift>=0. and absf(p.height-floor_lift)>=24.: return
		var ground: Vector2 = p.global_position-Vector2.DOWN*maxf(0.,floor_lift) if p else Vector2.ZERO
		if p and p.get("dead") != true and _inside(ground) and p.has_method("take_status_damage"):
			p.take_status_damage(amount, info.get("kind", "hazard"), info.get("source_name", "Unknown"))
		return
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") != true and _inside(n.global_position):
			n.hit(amount, n.global_position - Vector2(0, 90), Vector2.ZERO, info)


func _inside(p: Vector2) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.y * 2.0).length() <= radius


func _draw() -> void:
	var fade := clampf((duration - _t) / 0.5, 0.0, 1.0) * clampf(_t / 0.2, 0.0, 1.0)
	var pulse := 0.85 + 0.15 * sin(_t * 9.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius * pulse, Color(color, 0.22 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color, 0.7 * fade), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if info.get("kind") == "nanite":
		for i in 28:
			var k := fmod(_t * 0.82 + i * 0.37, 1)
			var pos := Vector2.from_angle(i * 2.4 + k * 0.8) * ISO * radius * (0.25 + fmod(i * 0.13, 0.7))
			pos.y -= 72 * k
			draw_rect(Rect2(pos, Vector2.ONE * (4 + i % 4)), Color(MINT, fade * sin(k * PI)))
		return
	for i in 6:
		var a := _t * 1.7 + i * TAU / 6.0
		var p := Vector2(cos(a), sin(a) * 0.5) * radius * 0.6
		draw_circle(p - Vector2(0, fmod(_t * 40.0 + i * 13.0, 40.0)), 3.0, Color(color.lightened(0.5), 0.8 * fade))
