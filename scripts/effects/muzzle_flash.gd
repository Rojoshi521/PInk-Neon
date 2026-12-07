extends Node2D
## A muzzle flash: a bright star-shaped burst plus a quick flash of light on the floor.
## Lives for a split second, then removes itself. Point it the way the gun fires (rotation).

var size := 1.0                       ## Bigger for bigger guns.
var color := Color(1.0, 0.3, 0.7)    ## Outer glow color (neon pink).
var life := 0.06                      ## Seconds on screen.

var _age := 0.0
var _points_outer: PackedVector2Array
var _points_inner: PackedVector2Array
var _light: PointLight2D

# One shared soft round texture for every flash's light.
static var _light_texture: GradientTexture2D


func _ready() -> void:
	# Add colors together instead of painting over: makes it glow.
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

	# A spiky star stretched forward along the barrel, slightly different every shot.
	_points_outer = _star(7, 17.0 * size, 5.0 * size, 1.8)
	_points_inner = _star(7, 9.0 * size, 2.6 * size, 1.5)

	if _light_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_light_texture = GradientTexture2D.new()
		_light_texture.gradient = g
		_light_texture.fill = GradientTexture2D.FILL_RADIAL
		_light_texture.fill_from = Vector2(0.5, 0.5)
		_light_texture.fill_to = Vector2(1.0, 0.5)
		_light_texture.width = 256
		_light_texture.height = 256
	_light = PointLight2D.new()
	_light.texture = _light_texture
	_light.texture_scale = 1.4 * size
	_light.color = color.lerp(Color(1, 0.8, 0.6), 0.4)
	_light.energy = 0.8
	add_child(_light)


func _star(spikes: int, long: float, short: float, stretch: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var twist := randf() * TAU
	for i in spikes * 2:
		var a := twist + i * PI / spikes
		var r := long * randf_range(0.6, 1.0) if i % 2 == 0 else short
		var p := Vector2(cos(a), sin(a)) * r
		if p.x > 0.0:
			p.x *= stretch # longer in front of the barrel
		pts.append(p)
	return pts


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	var t := _age / life
	modulate.a = 1.0 - t
	_light.energy = 0.8 * (1.0 - t)
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_points_outer, Color(color, 0.75))
	draw_colored_polygon(_points_inner, Color(1.0, 0.8, 0.65, 0.9))
	draw_circle(Vector2.ZERO, 3.0 * size, Color(1, 1, 1))
