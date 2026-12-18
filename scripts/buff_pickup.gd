extends Node2D
## A buff lying on the ground. Walk over it to pick it up: it gives you its effect (see the
## Player's "Buffs" settings for how strong and how long), pops up a message, and comes back
## after a while.
##
##   health   (green)  - heals you (only picked up if you're hurt)
##   speed    (orange) - you move faster for a while
##   gun      (red)    - you fire faster for a while
##   shield   (blue)   - absorbs damage before your health does
##   cooldown (purple) - your dash recharges faster for a while
##   light    (pink)   - light resistance for a while

@export_enum("health", "speed", "gun", "shield", "cooldown", "light") var kind := "health"
@export var size := 80.0             ## How tall it is on screen (pixels).
@export var pickup_radius := 55.0    ## How close you have to walk.
@export var respawn_time := 30.0     ## Seconds before it comes back (0 = never).
@export var bob_height := 6.0        ## How far it floats up and down.
@export var lifetime := 0.0           ## Seconds until an uncollected drop expires, or 0 for permanent spawns.
var lift := 0.0                      # Height of the floor where the enemy fell.

const FloatText = preload("res://scripts/effects/float_text.gd")

const COLORS := {
	"health": Color(0.35, 1.0, 0.4),
	"speed": Color(1.0, 0.6, 0.15),
	"gun": Color(1.0, 0.15, 0.15),
	"shield": Color(0.25, 0.7, 1.0),
	"cooldown": Color(0.8, 0.3, 1.0),
	"light": Color(1.0, 0.25, 0.65),
}

var _sprite: Sprite2D
var _light: PointLight2D
var _time := 0.0
var _away := 0.0        # > 0 while it's been picked up and is waiting to come back


func _ready() -> void:
	add_to_group("loose_pickup")
	_time = randf() * 10.0
	if kind == "health":
		add_to_group("health_pack")
	var tex: Texture2D = load("res://art/pickups/buff_%s.png" % kind)
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var s := size / tex.get_height()
	_sprite.scale = Vector2(s, s)
	_sprite.centered = false
	_sprite.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	add_child(_sprite)
	_light = PointLight2D.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 128
	gt.height = 128
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	_light.texture = gt
	_light.color = COLORS[kind]
	_light.energy = 0.9
	_light.texture_scale = 1.6
	_light.scale = Vector2(1, 0.55)
	_light.position.y = -lift
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	if lifetime > 0.0 and _away <= 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
		if lifetime < 3.0:
			_sprite.modulate.a = 0.4 + 0.6 * float(int(lifetime * 8.0) % 2)
	if _away > 0.0:
		_away -= delta
		if _away <= 0.0:
			_come_back()
		return
	# float and pulse
	_sprite.position.y = -lift - bob_height * (0.5 + 0.5 * sin(_time * 2.4)) - 4.0
	_light.energy = 0.75 + 0.25 * sin(_time * 3.1)
	queue_redraw()
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or p.get("dead") == true or not p.has_method("apply_buff"):
		return
	var d := p.global_position - global_position
	d.y *= 2.0                      # the floor is squashed: measure in floor distance
	var reach := pickup_radius*(1.4 if p.get("sets") and p.sets.pair(23) else 1.)
	if d.length() > reach or absf(p.height - lift) >= 40.0:
		return
	var message: String = p.apply_buff(kind, true)
	if message == "":
		return                      # not needed right now (full health)
	_popup(message)
	visible_parts(false)
	if respawn_time <= 0.0:
		queue_free()
	else:
		_away = respawn_time


func visible_parts(on: bool) -> void:
	_sprite.visible = on
	_light.visible = on
	queue_redraw()


func _come_back() -> void:
	visible_parts(true)
	_sprite.scale *= 0.2
	var full := Vector2.ONE * (size / _sprite.texture.get_height())
	create_tween().tween_property(_sprite, "scale", full, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if _away > 0.0:
		return
	# soft coloured shadow/glow on the floor
	draw_set_transform(Vector2.UP * lift, 0.0, Vector2(1.0, 0.45))
	var c: Color = COLORS[kind]
	draw_circle(Vector2.ZERO, size * 0.42, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, size * 0.55, Color(c.r, c.g, c.b, 0.12 + 0.05 * sin(_time * 3.1)))


func _popup(text: String) -> void:
	FloatText.show_at(get_parent(), global_position + Vector2(0, -lift - size - 20), text, COLORS[kind])
