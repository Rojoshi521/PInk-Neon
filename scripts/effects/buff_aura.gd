extends Node2D
## Drawn on the player while buffs are active: a see-through blue bubble while the shield is
## up, and a thin coloured ring at his feet for each other buff (they spin, the last seconds blink).

const COLORS := {
	"light_armor": Color("68ff91"),
	"encore": Color("ffda68"),
	"speed": Color(1.0, 0.6, 0.15),
	"gun": Color(1.0, 0.15, 0.15),
	"cooldown": Color(0.8, 0.3, 1.0),
	"light": Color(1.0, 0.25, 0.65),
}

var player: Node2D
var _t := 0.0
var _painted := false


func _process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(player): return
	var active: bool = not player.dead and (not player.buffs.is_empty() or player.get("shield_flash") or player.get("overshield"))
	if not active and not _painted: return
	_painted = active
	queue_redraw()


func _draw() -> void:
	if player == null or player.get("dead") == true:
		return
	var raised: float = player.height
	var buffs: Dictionary = player.buffs
	# rings at his feet
	var k := 0
	for kind in COLORS:
		if not buffs.has(kind):
			continue
		var left: float = buffs[kind]
		if left < 2.0 and int(_t * 8.0) % 2 == 0:
			k += 1
			continue                      # running out: blink
		var c: Color = COLORS[kind]
		if kind == "encore":
			draw_set_transform(Vector2(0,-raised),0,Vector2.ONE)
			for j in 2:
				var at := Vector2(-42,-24-10*j-9*fmod(_t*2,1))
				draw_polyline(PackedVector2Array([at+Vector2(-8,6),at,at+Vector2(8,6)]),c,3,true)
		var r := 40.0 + k * 9.0
		draw_set_transform(Vector2(0, -raised), 0.0, Vector2(1.0, 0.45))
		var spin := _t * (1.6 + k * 0.4) * (1 if k % 2 == 0 else -1)
		for i in 6:                        # six dashes going round
			var a := spin + i * TAU / 6.0
			draw_arc(Vector2.ZERO, r, a, a + TAU / 12.0, 6, Color(c.r, c.g, c.b, 0.85), 3.0)
		k += 1
	# shield bubble: only for EXTRA shield (blue pickup, abilities, chips). Your own shield
	# (always there) just flashes for a moment when it blocks a hit.
	var flash: float = player.get("shield_flash") if player.get("shield_flash") != null else 0.0
	var extra: float = player.get("overshield") if player.get("overshield") != null else 0.0
	if extra > 0.0:
		var left: float = player.get("overshield_timer")
		if left < 2.0 and int(_t * 8.0) % 2 == 0:
			return
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_set_transform(Vector2(0, -92 - raised), 0.0, Vector2(0.62, 1.0))
		draw_circle(Vector2.ZERO, 105.0, Color(0.25, 0.65, 1.0, 0.10 + 0.04 * pulse))
		draw_arc(Vector2.ZERO, 105.0, 0.0, TAU, 48, Color(0.5, 0.85, 1.0, 0.55 + 0.25 * pulse), 2.5)
	elif flash > 0.0:
		draw_set_transform(Vector2(0, -92 - raised), 0.0, Vector2(0.62, 1.0))
		draw_circle(Vector2.ZERO, 105.0, Color(0.25, 0.65, 1.0, 0.12 * flash))
		draw_arc(Vector2.ZERO, 105.0, 0.0, TAU, 48, Color(0.5, 0.85, 1.0, 0.8 * flash), 2.5)
