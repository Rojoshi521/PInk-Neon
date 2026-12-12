extends "res://scripts/effects/neon_paint.gd"
## Brief world-space animations triggered at the resolved cast, hit or landing.
## They only draw. No physics bodies, RNG rolls or changes to combat state.

var kind: String
var radius: float
var tint: Color
var life: float
var _t := 0.0


static func play(world: Node, id: String, at: Vector2, r := 120.0, c := PINK_HI, seconds := 0.62) -> void:
	var fx = load("res://scripts/effects/cast_fx.gd").new()
	fx.kind = id
	fx.radius = r
	fx.life = seconds
	fx.tint = c
	fx.z_as_relative = false
	fx.z_index = 23
	world.add_child(fx)
	fx.global_position = at


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / life, 0, 1)
	var expand := 1.0 - (1.0 - k) * (1.0 - k)
	var r := maxf(1, radius * expand)
	var peak := sin(k * PI)
	modulate.a = 1.0 - smoothstep(0.54, 1, k)
	match kind:
		"blackout":
			draw_set_transform(Vector2.ZERO, 0, ISO)
			draw_circle(Vector2.ZERO, r, Color(INK, 0.36 * peak))
			for i in 12:
				var a := i * TAU / 12
				draw_arc(Vector2.ZERO, r, a, a + 0.42, 16, PINK_HI, 8 * peak + 1, true)
				var pos := Vector2.from_angle(a) * r
				_bolt(pos, 25 + 22 * peak, EDGE)
			draw_set_transform(Vector2(0, -162 - 49 * expand), 0, Vector2.ONE)
			draw_arc(Vector2.ZERO, 34, PI, TAU, 20, INK, 13, true)
			draw_arc(Vector2.ZERO, 34, PI, TAU, 20, PINK_HI, 5, true)
			_beam(Vector2(-39, 0), Vector2(39, 0), PINK_HI, 6)
			_beam(Vector2(-40, 32), Vector2(40, -51), Color.WHITE, 8)
		"full_circuit":
			draw_set_transform(Vector2.ZERO, 0, ISO)
			draw_arc(Vector2.ZERO, r, 0, TAU, 80, Color(tint, 0.22), 28, true)
			draw_arc(Vector2.ZERO, r, 0, TAU, 80, tint.lightened(0.6), 5, true)
			for i in 8:
				var a := TAU * i / 8.0 + k * 0.35
				draw_arc(Vector2.ZERO, r * 0.84, a, a + 0.56, 12, tint, 8, true)
				_beam(Vector2.from_angle(a) * r * 0.84, Vector2.from_angle(a) * r, ICE, 5)
		"spectral_pulse", "repulsion":
			for i in 3:
				var phase := clampf(1.5 * k - 0.21 * i, 0, 1)
				if phase <= 0 or phase >= 1:
					continue
				var size := radius * (1 - pow(1 - phase, 2))
				draw_set_transform(Vector2(0, -i * 22 * peak), 0, ISO)
				draw_arc(Vector2.ZERO, size, 0, TAU, 72, Color(tint, 0.36), 20, true)
				draw_arc(Vector2.ZERO, size, 0, TAU, 72, tint.lightened(0.55), 6 * (1 - phase) + 1, true)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			for i in 12:
				var axis := Vector2.from_angle(i * PI / 6 + k * 0.32)
				var pos := axis * ISO * r
				if kind == "repulsion":
					for side in [-1, 1]:
						_beam(pos, pos - (axis * 26 + axis.orthogonal() * side * 17) * ISO, ICE, 6)
				else:
					_star(pos, peak * (26 if i % 2 else 42), tint.lightened(0.4), k)
		"chromatic_override", "prism_grenade":
			for i in 6:
				var axis := Vector2.from_angle(i * TAU / 6)
				var tip := axis * ISO * r
				if kind == "chromatic_override":
					tip = axis.rotated(1.8 * k) * ISO * radius * (1.0 - expand)
				_beam(tip, tip + Vector2.UP * 65 * peak, PALETTE[i], 8)
				_star(tip + Vector2.UP * 65 * peak, 22 * peak, Color.WHITE, k)
			_glow(Vector2(0, -15), radius * 0.7, Color(tint, peak))
		"neural_echo", "deja_vu", "reboot_aug":
			var center := Vector2(0, -104 - 38 * expand)
			_glow(center, 92, Color(VIOLET, 0.58))
			if kind == "reboot_aug":
				for i in 4:
					var a := i * PI / 2 + expand * TAU
					draw_arc(center, 62 - expand * 20, a, a + 1.29, 24, VIOLET, 9, true)
					_star(center + Vector2.from_angle(a) * 48, 12, Color.WHITE)
				draw_arc(center, 26, -1.14, 4.28, 32, EDGE, 6, true)
				_beam(center + Vector2(0, -33), center + Vector2(0, -4), VIOLET, 8)
			else:
				var rewind := kind == "deja_vu"
				for side in [-1, 1] if not rewind else [-1]:
					for i in 3:
						var tip := center + Vector2(side * (i * 24 + 64 * expand), 0)
						var back := tip - Vector2(side * 20, 0)
						var c := Color(VIOLET, 1.0 - 0.18 * i)
						_beam(back + Vector2(0, -25), tip, c, 8)
						_beam(back + Vector2(0, 25), tip, c, 8)
				draw_arc(center, 85, -k * TAU, PI - k * TAU, 36, VIOLET, 4, true)
		"blink", "exit", "recall":
			var close := kind == "exit"
			var h := 1.0 - k * k if close else minf(1.0, 0.2 + k * 5.0)
			var pos := Vector2(0, -91 * h)
			draw_set_transform(pos, 0, Vector2(0.47 + peak * 0.18, h))
			draw_circle(Vector2.ZERO, 95, Color(GOLD, 0.17))
			draw_arc(Vector2.ZERO, 95, 0, TAU, 64, GOLD, 11, true)
			draw_arc(Vector2.ZERO, 88, 0, TAU, 64, Color.WHITE, 4, true)
			for i in 8:
				_star(Vector2.from_angle(i * TAU / 8 + 1.3 * k) * 99, 15 * peak, Color.WHITE)
			if kind == "recall":
				_beam(Vector2(0, -450), Vector2(0, 80), Color(GOLD, 0.5), 32)
		"kinetic_slam":
			for i in 10:
				var axis := Vector2.from_angle(i * TAU / 10)
				var pos := axis * ISO * r
				var mid := axis.rotated(0.18) * ISO * r * 0.6
				_beam(axis * r * ISO * 0.2, mid, GOLD, 8 * (1 - k) + 2)
				_beam(mid, pos, GOLD, 6 * (1 - k) + 2)
				var debris := pos - Vector2(0, 4 * k * (1 - k) * (42 + i % 3 * 48))
				draw_set_transform(debris, k * (i + 3), Vector2.ONE)
				_panel([Vector2(-11, 4), Vector2(-7, -9), Vector2(9, -5), Vector2(6, 10)], SHELL)
				draw_line(Vector2(-7, -9), Vector2(9, -5), GOLD, 3, true)
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"execution":
			for side in [-1, 1]:
				var u := clampf(k * 2.0 - (0.25 if side > 0 else 0.0), 0.0, 1.0)
				var axis := Vector2(0.77 * side, 1.0)
				var start := axis * (-90.0 + 127 * u * u * u)
				var end := axis * (-90.0 + 188 * (1 - pow(1 - u, 3)))
				_beam(start, end, SCARLET, 17)
				_star(end, 27 * sin(u * PI), Color.WHITE)
			_glow(Vector2.ZERO, 90, Color(SCARLET, peak * 0.62))
		"emp_grenade", "disrupt":
			for i in 9:
				var axis := Vector2.from_angle(i * TAU / 9 + k * 0.14) * ISO
				var bend := axis.orthogonal() * (15 * sin(i + k * 27))
				var path := PackedVector2Array([axis * r * 0.23, axis * r * 0.58 + bend, axis * r * 0.7 - bend, axis * r])
				draw_polyline(path, VIOLET, 8, true)
				draw_polyline(path, Color.WHITE, 3, true)
				_bolt(axis * r, 24 * peak, EDGE)
		"lumen_transmitter":
			_foot(29, PINK_HI)
			_plate(Vector2(0, -25), Vector2(28, 44))
			_dish(Vector2(0, -54), sin(_t * 5) * 0.8, _t, PINK_HI)
			draw_set_transform(Vector2.ZERO, 0.0, ISO)
			for i in 3:
				var f := fmod(k * 1.25 + i / 3.0, 1.0)
				draw_arc(Vector2.ZERO, 30 + f * radius, 0, TAU, 80, Color(PINK_HI, 1 - f), 6, true)
		"revive":
			for i in 8:
				var a := TAU * i / 8.0
				_plus(Vector2.from_angle(a) * r - Vector2(0, 104), 17 * peak, MINT)
			_glow(Vector2(0, -100), 92, Color(MINT, 0.65 * peak))
			_plus(Vector2(0, -100), 38 * peak, Color.WHITE)
