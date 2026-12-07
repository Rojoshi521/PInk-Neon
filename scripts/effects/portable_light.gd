extends Node2D
## A light the player puts down (Portable Emitter, Prism Grenade fields, Spectrum Drone). It
## works like the level's coloured lights (scripts/light_effects.gd treats it the same) but it's
## always friendly: standing in it gives the player that colour's GOOD effect, and enemies get
## nothing from it.
## enemy_effect: the Prism Grenade's fields also hurt enemies standing in them, each colour its
## own way. follow: a node to float above (the Spectrum Drone follows the player).
## cycle: changes colour every few seconds through all six.

const ORDER := ["pink", "red", "orange", "purple", "blue", "green"]
const COLS := {"pink": Color(1.0, 0.3, 0.8), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.2),
	"purple": Color(0.8, 0.4, 1.0), "blue": Color(0.3, 0.7, 1.0), "green": Color(0.4, 1.0, 0.45)}

var colour := "pink"
var radius := 150.0
var life := 12.0
var enemy_effect := false
var follow: Node2D = null
var cycle := false
var _t := 0.0
var _tick := 0.0
var _light: PointLight2D


func _ready() -> void:
	add_to_group("light_fixture")
	z_index = -6
	z_as_relative = false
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
	_light.texture_scale = radius / 100.0
	_light.scale = Vector2(1, 0.5)
	_light.energy = 1.0
	add_child(_light)
	_light.color = COLS[colour]


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	if follow and is_instance_valid(follow):
		global_position = global_position.lerp(follow.global_position, minf(1.0, delta * 5.0))
	if cycle and int(_t / 2.5) != int((_t - delta) / 2.5):
		colour = ORDER[(ORDER.find(colour) + 1) % 6]
		_light.color = COLS[colour]
	if enemy_effect:
		_tick += delta
		if _tick >= 0.5:
			_tick = 0.0
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") == true or not covers(n.global_position):
					continue
				match colour:
					"red": n.hit(8.0 * Run.mult("ability_dmg"), n.global_position - Vector2(0, 100), Vector2.ZERO, {"player": true, "ability": true, "kind": "ability"})
					"orange": n.root_timer = maxf(n.root_timer, 0.6)
					"blue": n.weak_timer = maxf(n.weak_timer, 0.6)
					"purple": n.confuse(0.6)
					"green": n.scramble_timer = maxf(n.scramble_timer, 0.6)
					"pink": n.deathmark_timer = maxf(n.deathmark_timer, 0.6)
	_light.energy = 0.9 + 0.2 * sin(_t * 3.0)
	queue_redraw()


# --- what the light system asks every light
func is_lit() -> bool:
	return true


func covers(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= radius


func zone_center() -> Vector2:
	return global_position


func zone_points() -> Array:
	return [global_position]


func is_friendly() -> bool:
	return true


func is_broken() -> bool:
	return false


func force_colour(c: String, _seconds: float) -> void:
	if COLS.has(c):
		colour = c
		_light.color = COLS[c]


func set_friendly(_seconds: float) -> void:
	pass


func switch_off(_seconds: float) -> void:
	pass


func hit(_d: float, _p: Vector2, _dir: Vector2, _info := {}) -> void:
	pass


func _draw() -> void:
	var c: Color = COLS[colour]
	var fade := clampf((life - _t) / 0.6, 0.0, 1.0) * clampf(_t / 0.25, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(c, 0.13 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(c, 0.55 * fade), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if follow == null:
		# the emitter: a little tripod lamp
		for a in [-0.6, 0.6]:
			draw_line(Vector2(0, -30), Vector2(sin(a) * 16.0, 0), Color(0.3, 0.25, 0.3), 3.0)
		draw_rect(Rect2(-8, -46, 16, 18), Color(0.2, 0.16, 0.2))
		draw_circle(Vector2(0, -40), 6.0, c)
		draw_circle(Vector2(0, -40), 16.0, Color(c, 0.35))
	else:
		draw_circle(Vector2(0, -170), 9.0, Color(0.15, 0.13, 0.18))
		draw_circle(Vector2(0, -168), 6.0, c)
		draw_circle(Vector2(0, -168), 18.0, Color(c, 0.35))
		draw_line(Vector2(0, -160), Vector2(0, 0), Color(c, 0.12), 14.0)
