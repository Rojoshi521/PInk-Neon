extends Node2D
## The Light Addict's beam: a glowing rainbow band from his helmet to what it hit. It flares,
## flickers and fades in a fraction of a second, with sparks where it lands.

const Sparks = preload("res://scripts/effects/sparks.gd")
const BANDS := [Color(1.0, 0.2, 0.55), Color(1.0, 0.15, 0.15), Color(1.0, 0.55, 0.1), Color(0.3, 1.0, 0.35), Color(0.25, 0.65, 1.0), Color(0.75, 0.3, 1.0)]

var from := Vector2.ZERO        ## world positions (as drawn)
var source: Node2D
var to := Vector2.ZERO
var sparks := true
var life := 0.42
var _t := 0.0


func _ready() -> void:
	z_index = 30
	z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	global_position = Vector2.ZERO
	if sparks:
		for c in [BANDS[0], BANDS[3], BANDS[4]]:
			var s := Sparks.take(Sparks) as Sparks
			s.global_position = to
			s.direction = (from - to).normalized()
			s.color = c
			get_parent().add_child.call_deferred(s)


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(source) and source._move == "attack":
		from = source.beam_origin()
	var k := _t / life
	# quick flare up, then fade; flicker on top
	var power := (minf(1.0, _t / 0.05)) * (1.0 - k) * (0.8 + 0.2 * sin(_t * 90.0))
	var dir := (to - from)
	if dir.length() < 1.0:
		return
	var side := Vector2(-dir.y, dir.x).normalized()
	var width := 26.0 * (1.0 - 0.5 * k)
	# soft outer glow
	draw_line(from, to, Color(1.0, 0.6, 0.95, 0.18 * power), width * 2.2)
	# the rainbow bands across the beam, drifting so it shimmers
	var n := BANDS.size()
	for i in n:
		var off := (float(i) - (n - 1) / 2.0) / n * width + sin(_t * 30.0 + i) * 1.5
		var c: Color = BANDS[(i + int(_t * 20.0)) % n]
		draw_line(from + side * off, to + side * off, Color(c.r, c.g, c.b, 0.85 * power), width / n + 1.5)
	# hot white core
	draw_line(from, to, Color(1, 1, 1, 0.9 * power), 3.0)
	# glows at both ends
	draw_circle(from, width * 0.7, Color(1, 0.8, 1, 0.5 * power))
	draw_circle(to, width * 0.9, Color(1, 0.9, 1, 0.45 * power))
