extends StaticBody2D
## Goes on the street lamp. The lamp shines in one of its colours (pink, red, orange, green,
## blue, purple), and every so often - at a random moment - it flickers and switches to a
## different random colour. Every lamp keeps its own random timing, so they never change together.
##
## The art for each colour is in art/props/lamp_colors/ (made by tools/import_lamp_colors.ps1):
##   streetlamp_<colour>.png - the lamp with its neon strips in that colour
##   beam_<colour>.png       - the beam of light and the glow it throws on the ground

## The colours this lamp can use. Remove some to limit it (for example only "pink" and "blue").
@export var colours: Array[String] = ["pink", "red", "orange", "green", "blue", "purple"]
## Shortest time (seconds) a colour stays on.
@export var min_time := 5.0
## Longest time (seconds) a colour stays on.
@export var max_time := 12.0
## How bright the beam of light is (0 = no beam, 1 = as bright as in the videos).
@export_range(0.0, 1.5) var beam_strength := 0.55
## How bright the light on the floor and on characters is.
@export_range(0.0, 3.0) var light_energy := 1.1
## Flicker on and off for a moment when changing colour (like a neon tube).
@export var flicker := true
## Turn the light around (left-right). Used for wall lights on walls that face the other way.
@export var mirrored := false
## Where the art for each colour is (%s = the colour's name).
@export var art_path := "res://art/props/lamp_colors/streetlamp_%s.png"
@export var beam_path := "res://art/props/lamp_colors/beam_%s.png"
## Light bettys only: the art with the head pushed down (light off). When set, changing colour
## works like the videos: the head drops and the light shrinks, the colour changes, then the head
## springs back up and the light spreads out to full size again.
@export var down_path := ""
## Light bettys only: the lit glass of the head (head up / head down). It moves with the head
## and doesn't shrink with the light on the ground.
@export var head_path := ""
@export var head_down_path := ""
## How bright the lit head is.
@export_range(0.0, 1.5) var head_strength := 1.0
## How small the light gets while the head is down (1 = full size).
@export_range(0.05, 1.0) var down_spread := 0.25
## How long the light takes to spread out again after the head pops up (seconds).
@export var spread_time := 0.9
## How much of the light's glow on the floor counts as "in the light" for buffs/debuffs
## (1 = the whole glow out to its faint edge; smaller = only the bright middle).
@export_range(0.1, 1.0) var zone_size := 0.7

## The light colour of each lamp colour (measured from the videos).
const LIGHT := {
	"pink": Color(1.0, 0.14, 0.60),
	"red": Color(1.0, 0.01, 0.12),
	"orange": Color(1.0, 0.43, 0.11),
	"green": Color(0.25, 1.0, 0.25),
	"blue": Color(0.19, 0.66, 1.0),
	"purple": Color(0.82, 0.10, 1.0),
}

@onready var _sprite: Sprite2D = $Sprite
@onready var _beam: Sprite2D = get_node_or_null("Beam")
@onready var _light: PointLight2D = get_node_or_null("Light")
@onready var _head: Sprite2D = get_node_or_null("HeadGlow")

var mount_lift := 0.0
var colour := ""
var atlas_light := false   # Cell-run fixtures share a shader across their y-sorted slices.
var _grid_dark := false
var mutation_dark := false
var mutation_speed := 1.
var _grid_color := ""
var _wait := 0.0
var _tween: Tween
var _down := false              # betty head pushed down
var _beam_pos := Vector2.ZERO   # the glow's full-size placement (for shrinking/spreading it)
var _beam_scale := Vector2.ONE
var _light_size := 1.0
var _art_scale := {}            # each art sprite's normal scale (for the spring bounce)

# A separate projected target lets the player aim at a wall bar, pole
# or deck emitter without intercepting every bullet passing underneath.
const TARGET_MASK := 1 << 17
var destroyed := false
var decorative := false
@export var light_health := 60.0
var _hp := 60.0
var _off_time := 0.0            # > 0: broken / switched off, this many seconds left
var _forced_time := 0.0         # > 0: held at one colour
var _friendly_time := 0.0       # > 0: taken over by the player (Chromatic Override): it helps him, not enemies


func _ready() -> void:
	_hp = light_health
	if decorative:
		# Workshop scenery keeps its original art and never applies buffs.
		add_to_group("decorative_light")
		_register_target()
		set_process(false)
		return
	add_to_group("light_fixture")
	if mirrored:
		_mirror()
	_register_target()
	if _beam:
		_beam_pos = _beam.position
		_beam_scale = _beam.scale
	if _light:
		_light_size = _light.texture_scale
	for s in _art_sprites():
		_art_scale[s] = s.scale
	if _head:
		_art_scale[_head] = _head.scale
	var list := _usable()
	if list.is_empty():
		return
	_set_colour(list[randi() % list.size()])
	_set_power(1.0)
	_wait = randf_range(0.0, max_time)    # start everyone at a different point


func _register_target() -> void:
	var area := get_node_or_null("Hitbox") as Area2D
	if not area:
		area = Area2D.new()
		area.name = "Hitbox"
		area.collision_layer = 0
		area.collision_mask = 0
		area.monitoring = false
		add_child(area)
	if not area.get_child_count() or (atlas_light and not has_node("Motion")):
		for slice: Sprite2D in _art_sprites():
			var shape := CollisionShape2D.new()
			var box := RectangleShape2D.new()
			var bounds := slice.transform * slice.get_rect()
			box.size = Vector2(clampf(bounds.size.x,54.,245.),clampf(bounds.size.y,65.,435.))
			shape.shape = box
			shape.position = bounds.get_center()
			area.add_child(shape)
	area.collision_layer |= TARGET_MASK


static func target_at(actor: Node2D, aim: Vector2) -> Area2D:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = aim
	q.collision_mask = TARGET_MASK | 2
	q.collide_with_bodies = false
	q.collide_with_areas = true
	var lamp: Area2D
	for result in actor.get_world_2d().direct_space_state.intersect_point(q):
		var target: Area2D = result.collider
		if target.get_parent().is_in_group("npc"): return null
		if target.collision_layer & TARGET_MASK and not target.get_parent().destroyed:
			lamp = target
	return lamp


func _process(delta: float) -> void:
	_friendly_time = maxf(_friendly_time - delta, 0.0)
	if _off_time > 0.0:
		_off_time -= delta
		if _off_time <= 0.0:
			_switch_on()
		return
	if _forced_time > 0.0:
		_forced_time -= delta
		return
	if mutation_dark: return
	if _grid_dark or _grid_color != "":
		if not _grid_dark and colour != _grid_color:
			_set_colour(_grid_color)
		return
	_wait -= delta*mutation_speed
	if _wait > 0.0:
		return
	_wait = randf_range(min_time, max(min_time, max_time))
	var list := _usable()
	list.erase(colour)
	if list.is_empty():
		return
	_change_to(list[randi() % list.size()])


func _usable() -> Array[String]:
	var list: Array[String] = []
	for c in colours:
		if LIGHT.has(c):
			list.append(c)
	return list


func _change_to(next: String) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if down_path != "":
		# head drops, light shrinks...
		_tween.tween_method(_set_spread, 1.0, down_spread, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_tween.parallel().tween_method(_set_power, 1.0, 0.35, 0.25)
		_tween.tween_callback(_set_down.bind(true))
		_tween.tween_method(_set_bounce, 0.94, 1.0, 0.12)
		# ...the colour changes while it's down...
		_tween.tween_interval(0.25)
		_tween.tween_callback(_set_colour.bind(next))
		_tween.tween_interval(0.35)
		# ...then the head springs up and the light spreads out
		_tween.tween_callback(_set_down.bind(false))
		_tween.tween_method(_set_bounce, 1.12, 1.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		_tween.parallel().tween_method(_set_spread, down_spread, 1.0, spread_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_tween.parallel().tween_method(_set_power, 0.35, 1.0, spread_time * 0.6)
		return
	if flicker:
		# off - on - off (still the old colour), switch, then on again
		_tween.tween_method(_set_power, 1.0, 0.0, 0.08)
		_tween.tween_method(_set_power, 0.0, 0.7, 0.05)
		_tween.tween_method(_set_power, 0.7, 0.0, 0.06)
		_tween.tween_callback(_set_colour.bind(next))
		_tween.tween_interval(0.08)
		_tween.tween_method(_set_power, 0.0, 0.8, 0.05)
		_tween.tween_method(_set_power, 0.8, 0.2, 0.05)
		_tween.tween_method(_set_power, 0.2, 1.0, 0.2)
	else:
		_tween.tween_method(_set_power, 1.0, 0.0, 0.2)
		_tween.tween_callback(_set_colour.bind(next))
		_tween.tween_method(_set_power, 0.0, 1.0, 0.3)


func _set_colour(c: String) -> void:
	colour = c
	if atlas_light:
		_sprite.material.set_shader_parameter("tube", LIGHT[c])
	else:
		var art: Texture2D = load((down_path if _down and down_path != "" else art_path) % c)
		for s in _art_sprites():
			s.texture = art
		_update_head()
	if _beam:
		_beam.texture = load(beam_path % c)
	if _light:
		_light.color = LIGHT[c]


# The lamp art: "Sprite", plus "Sprite2", "Sprite3"... when a long light is cut into slices
# (each slice sorts in front of / behind things on its own, like the wall strips).
func _art_sprites() -> Array:
	var list := []
	for c in get_children():
		if c is Sprite2D and String(c.name).begins_with("Sprite"):
			list.append(c)
	return list


# Flip everything left-right around the light's base point.
func _mirror() -> void:
	if atlas_light and has_node("Shadow"):
		$Shadow.scale.x *= -1
	for s in _art_sprites() + [_beam, _head]:
		if s == null or s.texture == null:
			continue
		s.flip_h = not s.flip_h
		var w: float = s.region_rect.size.x if s.region_enabled else s.texture.get_width()
		s.offset.x = -s.offset.x - w if not s.centered else -s.offset.x
		s.position.x = -s.position.x
	if _light:
		_light.position.x = -_light.position.x
		_light.rotation = -_light.rotation
	for c in get_children():
		if c is CollisionPolygon2D:
			var pts: PackedVector2Array = c.polygon
			for i in pts.size():
				pts[i].x = -pts[i].x
			pts.reverse()
			c.polygon = pts


# ---------------------------------------------------------------- the light's zone on the floor
# (used by scripts/light_effects.gd: standing in a light buffs henchmen and debuffs the player)

## Is the light on right now (not mid-flicker)?
func is_lit() -> bool:
	return not destroyed and _light != null and colour != "" and _light.energy >= light_energy * 0.5


## Cheap world-space rejection for groups of actors. The exact test still uses
## the oval, height and current power of this lamp.
func contact_bounds() -> Rect2:
	if _light == null or _light.texture == null: return Rect2()
	var r := Vector2.ONE * _zone_radius()
	var box := _light.global_transform * Rect2(-r,2.*r)
	box.position.y += mount_lift
	return box.grow(1.)


## Is this floor point inside the light's zone? (The oval of light it throws on the floor.)
func covers(point: Vector2, height := 0.0) -> bool:
	if destroyed or absf(height - mount_lift) > 26.0:
		return false
	point.y -= mount_lift
	if _light == null or _light.texture == null:
		return false
	var local := _light.global_transform.affine_inverse() * point
	return local.length() <= _zone_radius()


## The middle of the zone.
func zone_center() -> Vector2:
	return projected_center() + Vector2.DOWN * mount_lift


func projected_center() -> Vector2:
	return _light.global_position if _light else global_position


## Some points spread over the zone (the middle and two rings), for finding a spot inside it.
func zone_points() -> Array:
	var pts := [zone_center()]
	if _light == null or _light.texture == null:
		return pts
	var r := _zone_radius()
	for f in [0.45, 0.8]:
		for i in 8:
			var a := i * TAU / 8.0
			pts.append(_light.global_transform * (Vector2(cos(a), sin(a)) * r * f) + Vector2.DOWN * mount_lift)
	return pts


func _zone_radius() -> float:
	return _light.texture.get_width() * _light.texture_scale * 0.5 * zone_size


# Betty head down (true) or up (false): swaps the art, keeps the colour.
func _set_down(down: bool) -> void:
	_down = down
	if atlas_light:
		_sprite.scale.y = _art_scale[_sprite].y * (.72 if down else 1.0)
		return
	if colour != "":
		var art: Texture2D = load((down_path if _down else art_path) % colour)
		for s in _art_sprites():
			s.texture = art
		_update_head()


func _update_head() -> void:
	if _head == null or colour == "":
		return
	var path := head_down_path if _down and head_down_path != "" else head_path
	_head.visible = path != ""
	if path != "":
		_head.texture = load(path % colour)


# How far the light reaches: 1 = full size. The glow and the floor light grow around the base.
func _set_spread(k: float) -> void:
	if _beam:
		_beam.position = _beam_pos * k
		_beam.scale = _beam_scale * k
	if _light:
		_light.texture_scale = _light_size * k


# Spring bounce: stretches the art up from its base (1 = normal).
func _set_bounce(f: float) -> void:
	if atlas_light and _down:
		f *= .72
	for s in _art_scale:
		s.scale = Vector2(_art_scale[s].x, _art_scale[s].y * f)


# 0 = light off, 1 = fully on. The lamp art stays; only the beam and the light dim.
func _set_power(p: float) -> void:
	if _grid_dark or mutation_dark:
		p = 0.0
	if atlas_light:
		_sprite.material.set_shader_parameter("power", p)
	if _beam:
		_beam.modulate.a = beam_strength * p
	if _light:
		_light.energy = light_energy * p
	if _head:
		_head.modulate.a = head_strength * max(p, 0.6)    # the glass stays lit while the head is down


# ---------------------------------------------------------------- breaking and taking over lights

const Sparks = preload("res://scripts/effects/sparks.gd")

## Damage destroys the fixture for this city, even during a blackout.
func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if destroyed or damage <= 0.:
		return
	var rider = get_tree().get_first_node_in_group("player") if info.get("player",false) else null
	if rider and rider.get("sets") and rider.sets.pair(32): damage *= 2.
	_hp -= damage
	if _hp > 0.0:
		return
	var s := Sparks.take(Sparks) as Sparks
	s.position = get_parent().to_local(point)
	s.direction = -direction if direction != Vector2.ZERO else Vector2.UP
	s.color = LIGHT.get(colour, Color.WHITE)
	s.count = 16
	get_parent().add_child(s)
	if not decorative and rider and rider.get("sets"): rider.sets.breaking(self)
	if rider: Run.mastery.session.terrain()
	destroyed = true
	if _tween: _tween.kill()
	_set_power(0.)
	remove_from_group("decorative_light" if decorative else "light_fixture")
	if is_in_group("vaultable"): remove_from_group("vaultable")
	hide()
	set_process(false)
	collision_layer = 0
	# Keep an inert reference for district scripts holding a lamp sequence.
	for child in get_children():
		if child is CollisionPolygon2D or child is CollisionShape2D:
			child.queue_free()
		elif child is Area2D:
			child.collision_layer = 0
	var director := get_tree().get_first_node_in_group("run_director")
	if director and director.get("routes") and has_node("Footprint"):
		director.routes.refresh_navigation(self)
	var city = get_tree().get_first_node_in_group("city_life")
	if city:
		city.debris(global_position+Vector2.DOWN*mount_lift,mount_lift)
	if not decorative:
		get_tree().call_group("street_terrain","fixture_burst",global_position+Vector2.DOWN*mount_lift,mount_lift,colour,info.get("player",false))
		get_tree().call_group("mutation_city","lamp_down",global_position+Vector2.DOWN*mount_lift,mount_lift,colour)
	if not decorative and info.get("player", false):
		var p := get_tree().get_first_node_in_group("player")
		if p and p.has_method("on_light_destroyed"):
			p.on_light_destroyed(self)


## Abilities and generator outages only interrupt power.
func switch_off(seconds: float) -> void:
	if destroyed: return
	if _tween:
		_tween.kill()
	_off_time = maxf(_off_time, seconds)
	_tween = create_tween()
	_tween.tween_method(_set_power, 1.0, 0.0, 0.12)


func is_broken() -> bool:
	return destroyed or _off_time > 0.0 or _grid_dark or mutation_dark


func outage(dark: bool):
	if destroyed or mutation_dark==dark: return
	mutation_dark = dark
	if _tween: _tween.kill()
	_set_power(0. if is_broken() else 1.)


## Keep generator power separate from damage and temporary ability timers.
func set_grid(dark: bool, tint: String) -> void:
	if destroyed: return
	if not LIGHT.has(tint):
		tint = ""
	var was_dark := _grid_dark
	_grid_dark = dark
	_grid_color = tint
	if dark or tint != "":
		if _tween:
			_tween.kill()
		if tint != "":
			_set_colour(tint)
		_set_power(0.0 if is_broken() else 1.0)
	elif was_dark and not is_broken():
		_set_power(1.0)


func _switch_on() -> void:
	if destroyed or _grid_dark or mutation_dark: return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_power, 0.0, 0.7, 0.06)
	_tween.tween_method(_set_power, 0.7, 0.1, 0.06)
	_tween.tween_method(_set_power, 0.1, 1.0, 0.3)
	_wait = randf_range(min_time, max(min_time, max_time))


## Holds the light at one colour for a while.
func force_colour(c: String, seconds: float) -> void:
	if is_broken() or not LIGHT.has(c):
		return
	_forced_time = seconds
	if c != colour:
		_change_to(c)
	elif _tween and _tween.is_running():
		# A previous flicker can still have a different color queued.
		_tween.kill()
		_set_down(false)
		_set_spread(1.)
		_set_bounce(1.)
		_set_power(1.)


## Chromatic Override: for a while this light helps the player and does nothing for enemies.
func set_friendly(seconds: float) -> void:
	_friendly_time = maxf(_friendly_time, seconds)


func is_friendly() -> bool:
	return _friendly_time > 0.0
