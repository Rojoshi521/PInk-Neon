extends Node2D
## Drawing vocabulary for the in-world devices and ability effects. All measurements
## are in world pixels. These helpers respect the caller's current draw transform.

const INK := Color("#190d2e")
const SHELL := Color("#51244e")
const PINK_HI := Color("#ff4099")
const PINK_LOW := Color("#ae1b61")
const EDGE := Color("#ffafde")
const GOLD := Color("#ffb434")
const ICE := Color("#1ce5ff")
const MINT := Color("#95ff23")
const VIOLET := Color("#d754ff")
const SCARLET := Color("#ff2049")
const PALETTE := [PINK_HI, SCARLET, GOLD, VIOLET, ICE, MINT]
const ISO := Vector2(1, 0.5)
static var _halo: GradientTexture2D


func _glow(at: Vector2, r: float, c: Color) -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 96
		_halo.height = 96
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
		_halo.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	draw_texture_rect(_halo, Rect2(at - Vector2.ONE * r, Vector2.ONE * 2.0 * r), false, c)


func _panel(points: PackedVector2Array, c: Color, weight := 3.0) -> void:
	draw_colored_polygon(points, c)
	points.append(points[0])
	draw_polyline(points, INK, weight, true)


func _plate(at: Vector2, size: Vector2, c := PINK_LOW) -> void:
	# Chamfered shell with a sloped, lit top and a recessed lower lip.
	var x := Vector2(size.x * 0.5, 0)
	var y := Vector2(0, size.y * 0.5)
	var dx := Vector2.RIGHT * minf(size.x, size.y) * 0.2
	var dy := dx.orthogonal()
	var a := at - x - y
	var b := at + x - y
	var d := at - x + y
	var e := at + x + y
	_panel([a + dy, a + dx, b - dx, b + dy, e - dy, e - dx, d + dx, d - dy], c)
	draw_colored_polygon([a + dy, a + dx, b - dx, b + dy, b + dy - 2 * dx, a + dy + dx], c.lightened(0.35))
	draw_line(a + dx, b - dx, EDGE, 1.8, true)
	draw_line(d + dx, e - dx, INK, 4.0, true)


func _strut(a: Vector2, b: Vector2, w: float, c := SHELL) -> void:
	draw_line(a, b, INK, w + 5.0, true)
	draw_line(a, b, c, w, true)
	var edge := (a - b).normalized().orthogonal() * w * 0.3
	draw_line(a + edge, b + edge, c.lightened(0.5), 1.8, true)


func _beam(a: Vector2, b: Vector2, c: Color, w := 4.0) -> void:
	draw_line(a, b, Color(c, c.a * 0.22), w * 3.5, true)
	draw_line(a, b, c, w, true)
	draw_line(a, b, c.lightened(0.75), w * 0.43, true)


func _lens(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at, r + 3.0, INK, true, -1, true)
	draw_circle(at, r, c, true, -1, true)
	_glow(at, r * 3.2, Color(c, 0.6))
	draw_circle(at, r * 0.6, Color.WHITE, true, -1, true)


func _star(at: Vector2, r: float, c: Color, angle := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(at + Vector2.from_angle(angle + i * PI / 4) * r * (1.0 if i % 2 == 0 else 0.28))
	draw_colored_polygon(pts, c)
	draw_circle(at, r * 0.23, Color(Color.WHITE, c.a))


func _plus(at: Vector2, r: float, c: Color) -> void:
	for dir in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(at - dir * r, at + dir * r, c, r * 0.75, true)


func _bolt(at: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon([at + Vector2(0.5, -1) * r, at + Vector2(-0.8, 0.14) * r,
		at + Vector2(-0.13, 0.14) * r, at + Vector2(-0.5, 1) * r,
		at + Vector2(0.8, -0.16) * r, at + Vector2(0.13, -0.16) * r], c)


func _foot(r: float, c: Color, at := Vector2.ZERO) -> void:
	draw_set_transform(at, 0, ISO)
	draw_circle(Vector2.ZERO, r + 6, Color(0.04, 0, 0.08, 0.6))
	draw_circle(Vector2.UP * 7, r, INK)
	draw_circle(Vector2.UP * 12, r - 2, PINK_LOW)
	draw_arc(Vector2.UP * 12, r - 5, 0.4, PI - 0.4, 20, c, 4, true)
	draw_circle(Vector2.UP * 15, r * 0.75, SHELL)
	draw_set_transform(at, 0, Vector2.ONE)


func _dish(at: Vector2, tilt: float, t: float, c: Color) -> void:
	draw_set_transform(at, tilt, Vector2.ONE)
	draw_arc(Vector2.ZERO, 14, 0, PI, 24, INK, 10, true)
	draw_arc(Vector2.ZERO, 14, 0, PI, 24, PINK_HI, 5, true)
	_beam(Vector2(-17, -2), Vector2(17, -2), c)
	_strut(Vector2.ZERO, Vector2(0, -16), 3)
	_lens(Vector2(0, -16), 4, c)
	for i in 2:
		var k := fposmod(t * 1.6 + i * 0.5, 1)
		draw_arc(Vector2(0, -16), 7 + k * 30, -2.3, -0.84, 16, Color(c, 1 - k), 4, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
