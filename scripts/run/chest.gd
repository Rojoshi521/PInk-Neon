extends Node2D
## The chest that drops when an area is cleared. It falls in on a beam of light; walk up to it
## and press E to open it and choose a microchip.

const TEX := preload("res://art/props/chest/chest.png")
const FloatText = preload("res://scripts/effects/float_text.gd")

@export var height_px := 120.0        ## how tall it is on screen
@export var open_radius := 120.0      ## how close you have to be to open it

var director: Node = null
var _sprite: Sprite2D
var _light: PointLight2D
var _t := 0.0
var _drop := 1.0                      # 1 = still up in the air, 0 = landed
var _opened := false
var _near := false


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.scale = Vector2.ONE * (height_px / TEX.get_height())
	_sprite.offset = Vector2(0, -TEX.get_height() * 0.42)
	add_child(_sprite)
	_light = PointLight2D.new()
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = grad
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	_light.texture = g
	_light.color = Color(1.0, 0.4, 0.85)
	_light.energy = 1.2
	_light.texture_scale = 2.2
	_light.scale = Vector2(1, 0.55)
	add_child(_light)
	var tw := create_tween()
	tw.tween_property(self, "_drop", 0.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = -_drop * 600.0 - (0.0 if _opened else 3.0 * sin(_t * 2.5)) * (1.0 - _drop)
	_light.energy = (1.0 + 0.3 * sin(_t * 3.0)) * (0.4 if _opened else 1.0)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	_near = false
	if p and not _opened and _drop <= 0.01:
		var d := p.global_position - global_position
		_near = Vector2(d.x, d.y * 2.0).length() <= open_radius
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _near and not _opened and event.is_action_pressed("interact"):
		_opened = true
		get_viewport().set_input_as_handled()
		FloatText.show_at(get_parent(), global_position + Vector2(0, -height_px - 40), "CHEST OPENED", Color(1.0, 0.5, 0.9), 22)
		var tw := create_tween()
		tw.tween_property(_sprite, "scale", _sprite.scale * Vector2(1.15, 0.85), 0.08)
		tw.tween_property(_sprite, "scale", _sprite.scale * 1.05, 0.12)
		tw.tween_callback(func():
			if director:
				director.chest_opened())


## Picked a chip: the chest fades away.
func vanish() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


func _draw() -> void:
	# the beam it rides down on, and a glow on the floor
	var a := 0.6 if not _opened else 0.15
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 80.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 95.0 + 6.0 * sin(_t * 3.0), Color(1.0, 0.3, 0.8, 0.12 * a / 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _opened:
		var w := 46.0
		draw_rect(Rect2(-w / 2.0, -900, w, 900), Color(1.0, 0.35, 0.85, 0.07 + 0.03 * sin(_t * 5.0)))
		draw_rect(Rect2(-w / 6.0, -900, w / 3.0, 900), Color(1.0, 0.7, 0.95, 0.08))
	if _near:
		var font := ThemeDB.fallback_font
		var txt := "[E] OPEN CHEST"
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var y := -height_px - 30.0
		draw_string_outline(font, Vector2(-tw / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(-tw / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.8, 0.95))
