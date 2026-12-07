extends Node2D
## A gadget placed on the floor that does something inside its circle until its time runs out.
## kind:
##   overclock   - augments recharge twice as fast while you stand in it
##   shield_gen  - refills your shield while you stand in it
##   medical     - heals you while you stand in it
##   scrambler   - enemies in it shoot wildly and don't call each other over
##   null_lamp   - blacks out every coloured light around it
##   interceptor - shoots down enemy bullets and grenades flying near it
##   tether      - anchors enemies near it in place
##   launchpad   - step on it to be launched toward the mouse
##   beacon      - Extraction Beacon (the player's abilities teleport you back to it)
##   stasis      - enemies and their bullets in it slow to a crawl

const Walkable = preload("res://scripts/walkable.gd")

var kind := "medical"
var radius := 180.0
var life := 10.0
var color := Color(0.4, 1.0, 0.45)
var _t := 0.0
var _tick := 0.0
var _zaps := []                 # [from, to, time] lines to draw (interceptor, tether)
var _tethered := []
var _pad_cd := 0.0


func _ready() -> void:
	z_index = -6
	z_as_relative = false
	add_to_group("zone_device")
	if kind == "stasis":
		add_to_group("stasis_field")
	if kind == "null_lamp":
		for l in get_tree().get_nodes_in_group("light_fixture"):
			if l.has_method("switch_off") and contains(l.zone_center()):
				l.switch_off(life)
	if kind == "tether":
		for n in get_tree().get_nodes_in_group("npc"):
			if n.get("dead") != true and contains(n.global_position):
				n.root_timer = maxf(n.root_timer, life)
				_tethered.append(n)


## Is this floor point inside the circle?
func contains(p: Vector2) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.y * 2.0).length() <= radius


func _process(delta: float) -> void:
	_t += delta
	_tick += delta
	if _t >= life:
		queue_free()
		return
	var p := get_tree().get_first_node_in_group("player")
	var p_in: bool = p != null and p.get("dead") != true and contains(p.global_position)
	match kind:
		"overclock":
			if p_in:
				p.in_overclock = 0.2
		"shield_gen":
			if p_in:
				var ms: float = p.max_shield()
				if p.shield < ms:
					p.shield = minf(ms, p.shield + 25.0 * delta)
				elif p.overshield < 50.0:
					p.add_overshield(25.0 * delta, 2.0)
		"medical":
			if p_in and p.health < p.max_health:
				p.heal(6.0 * delta)
		"scrambler":
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true and contains(n.global_position):
					n.scramble_timer = 0.3
		"stasis":
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("dead") != true and contains(n.global_position):
					n.stasis_timer = 0.2
		"interceptor":
			if _tick >= 0.15:
				_tick = 0.0
				var best: Node2D = null
				var best_d := radius * 1.6
				for b in get_tree().get_nodes_in_group("enemy_bullet") + get_tree().get_nodes_in_group("enemy_grenade"):
					var d: float = b.global_position.distance_to(global_position - Vector2(0, 60))
					if b.is_in_group("enemy_grenade"):
						d = b.to.distance_to(global_position)
					if d < best_d:
						best_d = d
						best = b
				if best:
					var at: Vector2 = best.global_position if best.is_in_group("enemy_bullet") else best.to
					_zaps.append([Vector2(0, -60), at - global_position, 0.15])
					best.queue_free()
		"launchpad":
			_pad_cd = maxf(_pad_cd - delta, 0.0)
			if p_in and _pad_cd <= 0.0 and not p._vaulting and p.global_position.distance_to(global_position) < 55.0:
				_pad_cd = 1.0
				var to: Vector2 = p.aim_point() + Vector2(0, 80.0 + p.height) - p.global_position
				if to.length() > 460.0:
					to = to.normalized() * 460.0
				p.slam_to(p.global_position + to, 0.0, 0.0, null, 0.6, 200.0)
	for z in _zaps:
		z[2] -= delta
	_zaps = _zaps.filter(func(z): return z[2] > 0.0)
	queue_redraw()


func _draw() -> void:
	var fade := clampf((life - _t) / 0.6, 0.0, 1.0) * clampf(_t / 0.2, 0.0, 1.0)
	var blink := 1.0 if life - _t > 2.0 or int(_t * 8.0) % 2 == 0 else 0.4
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	if kind == "null_lamp":
		draw_circle(Vector2.ZERO, radius, Color(0, 0, 0.02, 0.5 * fade))
	elif kind == "stasis":
		draw_circle(Vector2.ZERO, radius, Color(color, 0.12 * fade))
	else:
		draw_circle(Vector2.ZERO, radius, Color(color, 0.06 * fade))
	if kind != "beacon" and kind != "launchpad":
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, Color(color, 0.6 * fade * blink), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the device itself
	match kind:
		"launchpad":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 48.0, Color(0.15, 0.1, 0.08))
			draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 32, Color(color, 0.9 * blink), 4.0)
			draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, Color(color, 0.5), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for k in 3:
				var y := -14.0 - k * 14.0 - fmod(_t * 30.0, 14.0)
				draw_polyline(PackedVector2Array([Vector2(-12, y + 8), Vector2(0, y), Vector2(12, y + 8)]), Color(color, 0.7), 3.0)
		"beacon":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, 40.0 + 6.0 * sin(_t * 4.0), 0.0, TAU, 32, Color(color, 0.9), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_line(Vector2(0, 0), Vector2(0, -50), Color(0.3, 0.25, 0.2), 6.0)
			draw_circle(Vector2(0, -56), 8.0, Color(color, blink))
			draw_rect(Rect2(-4, -600, 8, 550), Color(color, 0.08))
		"tether":
			draw_circle(Vector2(0, -8), 14.0, Color(0.2, 0.14, 0.1))
			draw_circle(Vector2(0, -10), 6.0, Color(color, blink))
			for n in _tethered:
				if is_instance_valid(n) and n.get("dead") != true:
					var to: Vector2 = n.global_position - global_position - Vector2(0, 40)
					draw_line(Vector2(0, -10), to, Color(color, 0.7 * fade), 2.0)
		_:
			draw_rect(Rect2(-14, -44, 28, 40), Color(0.14, 0.12, 0.16))
			draw_rect(Rect2(-14, -44, 28, 40), Color(color, 0.8), false, 2.0)
			draw_circle(Vector2(0, -52), 6.0, Color(color, blink))
			draw_circle(Vector2(0, -52), 14.0, Color(color, 0.3 * blink))
	for z in _zaps:
		draw_line(z[0], z[1], Color(color, 1.0), 2.0)
