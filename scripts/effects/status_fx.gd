extends "res://scripts/effects/neon_paint.gd"
## One visual child per active effect. Use the actor's simulation clock so that
## refreshes, early consumption, infection spread and enemy slow motion stay in sync.

const TIMERS := {
	"refraction": "refraction_time", "cellular_repair": "_hot_left",
	"adrenal_surge": "surge_time", "mutation": "mutation_time",
	"mirror_field": "mirror_time", "shield_surge": "surge_shield_time",
	"velocity": "velocity_time", "bullet_storm": "storm_time",
	"phase_dash": "dash_timer", "contagion": "infect_timer",
	"neural_hijack": "confuse_timer", "deathmark": "deathmark_timer",
	"auto_injector": "status_immune_time", "life_support": "life_support_time",
	"thruster_pack": "thrust_time", "time_fracture": "_fracture_time"
}
var kind: String
var _t := 0.0
var _clock: Node


static func attach(actor: Node2D, id: String) -> void:
	var key := "VFX_" + id
	var old := actor.get_node_or_null(key)
	if old and not old.is_queued_for_deletion():
		old._t = 0.0
		return
	if old:
		old.name = "Expired_" + str(old.get_instance_id())
	var fx = load("res://scripts/effects/status_fx.gd").new()
	fx.name = key
	fx.kind = id
	fx._clock = actor.abilities if id == "time_fracture" else actor
	fx.z_index = -1 if id in ["time_fracture", "phase_dash"] else 2
	actor.add_child(fx)


func _process(delta: float) -> void:
	var actor := get_parent()
	if actor.dead or not is_instance_valid(_clock):
		queue_free()
		return
	var left: float = _clock.get(TIMERS[kind])
	if left <= 0.0 or (kind == "neural_hijack" and not actor._hijacked):
		queue_free()
		return
	_t += delta
	position.y = -actor.height
	if "_vault_lift" in actor:
		position.y -= actor._vault_lift
	if kind != "phase_dash":
		modulate.a = minf(1.0, left * 3)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + sin(_t * 6) * 0.5
	var kick := 1.0 - smoothstep(0, 0.55, _t)
	var chest := Vector2(0, -94)
	match kind:
		"refraction":
			var pos := Vector2(-56, -124 + 9 * sin(_t * 3))
			_glow(pos, 44, Color(PINK_HI, 0.52))
			for i in 6:
				var ray := Vector2(-42 - 23 * kick, (i - 2.5) * (7 + pulse * 3))
				_beam(pos, pos + ray, PALETTE[i], 3)
			_panel([pos + Vector2(0, -23), pos + Vector2(19, 12), pos + Vector2(-21, 12)], PINK_HI)
			draw_colored_polygon([pos + Vector2(0, -18), pos + Vector2(0, 10), pos + Vector2(15, 10)], EDGE)
			_star(pos, 8 + pulse * 7, Color.WHITE)
		"cellular_repair":
			for i in 7:
				var k := fmod(_t * 0.68 + i / 7.0, 1)
				var pos := Vector2((43 + sin(k * 6 + i) * 11) * (-1 if i % 2 else 1), -k * 176)
				_glow(pos, 24, Color(MINT, 0.46 * sin(k * PI)))
				_plus(pos, 10 + kick * 4, Color(MINT, sin(k * PI)))
				_plus(pos, 6, Color(Color.WHITE, sin(k * PI)))
			if kick > 0.0:
				var heart := Vector2(0, -168 - 36 * (1 - kick))
				for side in [-1, 1]:
					draw_circle(heart + Vector2(10 * side, 0), 14, Color(MINT, kick))
				draw_colored_polygon([heart + Vector2(-22, 5), heart + Vector2(22, 5), heart + Vector2(0, 28)], Color(MINT, kick))
				_plus(heart + Vector2(0, 5), 10, Color(Color.WHITE, kick))
		"adrenal_surge":
			for i in 5:
				var k := fmod(_t * 1.55 + i / 5.0, 1)
				var pos := Vector2((44 + i * 3) * (-1 if i % 2 else 1), -k * 156)
				_glow(pos, 25, Color(MINT, 0.6 * sin(k * PI)))
				_bolt(pos, 16 + kick * 12, Color(MINT, sin(k * PI)))
		"mutation":
			for side in [-1, 1]:
				var pos := Vector2(side * 42, -75 + 5 * sin(_t * 4 + side))
				for i in 3:
					var root_pos := pos - Vector2(0, i * 10)
					var tip := root_pos + Vector2(side * (17 + 7 * pulse + 22 * kick), -i * 9)
					_panel([root_pos + Vector2(0, 6), tip, root_pos - Vector2(0, 8)], MINT, 2)
				_plate(pos, Vector2(24, 36))
				_beam(pos + Vector2(-8, 2), pos + Vector2(8, 2), MINT)
		"contagion":
			for i in 6:
				var a := TAU * i / 6 + _t * 2
				var pos := chest + Vector2.from_angle(a) * Vector2(51, 65) * (0.94 + 0.12 * sin(12 * _t + i))
				var trail := Vector2.from_angle(a - 1.1) * 24
				draw_polyline([pos, pos + trail * 0.5, pos + trail.rotated(0.5)], MINT, 3, true)
				_lens(pos, 5 + 3 * pulse, MINT)
		"mirror_field":
			for i in 4:
				var a := i * PI / 2 + _t * 2.4
				var pos := chest + Vector2(cos(a) * (78 + 20 * kick), sin(a) * 47)
				draw_set_transform(pos, 0.34 * cos(a), Vector2(0.4 + absf(cos(a)) * 0.6, 1))
				var pts := PackedVector2Array([Vector2(-16, -31), Vector2(14, -37), Vector2(16, 25), Vector2(-12, 34)])
				draw_colored_polygon(pts, Color(ICE, 0.35))
				pts.append(pts[0])
				draw_polyline(pts, ICE, 3, true)
				_beam(Vector2(-11, -3), Vector2(10, -21), Color.WHITE, 3)
		"shield_surge":
			for side in [-1, 1]:
				var pos := Vector2(side * (57 + 28 * kick), -72 + 14 * sin(_t * 3 + side))
				_panel([pos + Vector2(0, -26), pos + Vector2(20, -17), pos + Vector2(15, 8),
					pos + Vector2(0, 25), pos + Vector2(-15, 8), pos + Vector2(-20, -17)], Color("#1875dc"))
				draw_arc(pos, 28, _t * 4, _t * 4 + PI, 18, ICE, 3, true)
				_bolt(pos, 15 + 3 * pulse, Color.WHITE)
		"time_fracture":
			draw_set_transform(Vector2.ZERO, 0, ISO)
			var r := 103 + 92 * kick
			for i in 12:
				var a := TAU * i / 12.0 - 0.14 * _t
				var axis := Vector2.from_angle(a)
				draw_arc(Vector2.ZERO, r, a + 0.04, a + 0.46, 9, Color(VIOLET, 0.77), 5, true)
				_beam(axis * (r - 22), axis * (r - 6), VIOLET, 5)
			_beam(Vector2.ZERO, Vector2.from_angle(-floorf(_t * 5) * PI / 6) * r * 0.69, EDGE, 6)
			_beam(Vector2.ZERO, Vector2.from_angle(-_t - PI) * r * 0.46, VIOLET, 9)
		"neural_hijack":
			var bar := Vector2(0, -178 + 5 * sin(_t * 4))
			_strut(bar - Vector2(35, 0), bar + Vector2(35, 0), 7, PINK_LOW)
			for i in 3:
				var pin := bar + Vector2(30 * (i - 1), 0)
				_lens(pin, 5, VIOLET)
				_beam(pin, Vector2((i - 1) * 46, -100 + sin(_t * 5 + i) * 13), VIOLET, 2.5)
		"deathmark":
			var pos := Vector2(0, -107)
			var r := 56 + 34 * kick
			_glow(pos, r * 1.55, Color(SCARLET, 0.23))
			for i in 4:
				var a := i * PI / 2 + kick
				var axis := Vector2.from_angle(a)
				draw_arc(pos, r, a + 0.15, a + 1.42, 14, SCARLET, 4, true)
				_beam(pos + axis * (r - 10), pos + axis * (r + 9), SCARLET, 4)
			var skull := pos + Vector2(r, 0)
			draw_circle(skull, 13, SCARLET)
			draw_rect(Rect2(skull + Vector2(-8, 6), Vector2(16, 11)), SCARLET)
			for side in [-1, 1]:
				draw_circle(skull + Vector2(5 * side, 2), 3.6, INK)
		"velocity", "phase_dash":
			var dash := kind == "phase_dash"
			var axis: Vector2 = get_parent().velocity.normalized()
			if axis == Vector2.ZERO:
				axis = get_parent().facing_vector()
			draw_set_transform(chest if dash else Vector2(0, -20), axis.angle(), Vector2.ONE)
			for i in (7 if dash else 4):
				var k := fmod(_t * 3.8 + i * 0.37, 1)
				var pos := Vector2(-20 - k * (170 if dash else 65), (i - (3.0 if dash else 1.5)) * (20 if dash else 10))
				_beam(pos, pos + Vector2(50 if dash else 28, 0), Color(GOLD, 1 - k), 7)
			if dash:
				for i in [-1, 1]:
					_beam(Vector2(5, 70 * i), Vector2(71, 0), GOLD, 9)
		"bullet_storm":
			for i in 3:
				var k := fmod(_t * 1.5 + i / 3.0, 1)
				var pos := Vector2(-94 + i * 22 + k * 18, -176 + k * 94)
				var dir := Vector2(20, 42)
				_beam(pos - dir, pos, Color(SCARLET, sin(k * PI)), 7)
				_star(pos, 13, Color(Color.WHITE, sin(k * PI)))
		"auto_injector":
			for i in 2:
				var a := _t * 3 + i * PI
				var pos := Vector2(cos(a) * 66, -31 + sin(a) * 28)
				draw_set_transform(pos, 0.85, Vector2.ONE)
				_plate(Vector2.ZERO, Vector2(17, 32), SHELL)
				_beam(Vector2(0, -10), Vector2(0, 9), MINT, 8)
				_plate(Vector2(0, -16), Vector2(16, 8))
				draw_line(Vector2(0, 13), Vector2(0, 24), MINT, 3)
		"life_support":
			var pos := Vector2(54, -127 + 5 * pulse)
			_plate(pos, Vector2(54, 37))
			_plate(pos, Vector2(45, 25), INK)
			var points := PackedVector2Array()
			for i in 21:
				var k := fposmod(_t * 1.15 - i / 21.0, 1)
				var y := -11.0 * sin(k * PI * 6) * sin(k * PI * 3) if k < 0.33 else 0.0
				points.append(pos + Vector2(i * 2 - 20, y))
			draw_polyline(points, MINT, 3, true)
		"thruster_pack":
			for side in [-1, 1]:
				var pos := Vector2(side * 43, -78)
				var length := 44 + 9 * sin(_t * 31 + side) + kick * 16
				var tip: Vector2 = pos + Vector2(side * 8, length + 22) - get_parent().velocity.limit_length(460) * 0.065
				_glow(pos + Vector2(0, 39), 42, Color(GOLD, 0.75))
				draw_colored_polygon([pos + Vector2(-10, 15), pos + Vector2(10, 15), tip], Color("#ff7434"))
				_beam(pos + Vector2(0, 14), pos.lerp(tip, 0.78), GOLD, 8)
				_plate(pos, Vector2(25, 51))
				_plate(pos + Vector2(0, 15), Vector2(29, 18), SHELL)
				_beam(pos + Vector2(-10, 15), pos + Vector2(10, 15), GOLD, 5)
