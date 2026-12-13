extends "res://scripts/effects/neon_paint.gd"
## A gadget placed on the floor that does something inside its circle until its time runs out.
## kind:
##   medical     - heals you while you stand in it
##   scrambler   - enemies in it shoot wildly and don't call each other over
##   interceptor - shoots down enemy bullets and grenades flying near it
##   launchpad   - step on it to be launched toward the mouse
##   beacon      - Extraction Beacon (the player's abilities teleport you back to it)
##   stasis      - enemies and their bullets in it slow to a crawl


var kind := "medical"
var radius := 180.0
var life := 10.0
var color := Color(0.4, 1.0, 0.45)
var _t := 0.0
var _tick := 0.0
var _zaps := []                 # [from, to, time] lines to draw (interceptor)
var _pad_cd := 0.0
var _floor := Node2D.new()
var surface: Node
var mount_height := 0.0


func _ready() -> void:
	# Keep the device visible at the player's feet. Only the footprint goes under actors.
	z_index = -6 if kind == "launchpad" else 2
	z_as_relative = false
	_floor.z_index = -6
	if mount_height > 0:
		z_index = 1
		_floor.z_index = 1
		_floor.position.y = -mount_height
	_floor.z_as_relative = false
	_floor.draw.connect(_draw_field)
	add_child(_floor)
	add_to_group("zone_device")
	if kind == "stasis":
		add_to_group("stasis_field")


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
			if p_in and absf(p.height - mount_height) < 26.0 and _pad_cd <= 0.0 and not p._vaulting and p.global_position.distance_to(global_position) < 55.0:
				_pad_cd = 1.0
				_launch(p)
	for z in _zaps:
		z[2] -= delta
	_zaps = _zaps.filter(func(z): return z[2] > 0.0)
	_floor.queue_redraw()
	queue_redraw()


func _launch(p: Node) -> void:
	# Resolve the visible deck under the cursor back to its floor coordinates.
	var cursor: Vector2 = p.aim_point()
	var target := cursor
	var deck: Node = null
	for w in get_tree().get_nodes_in_group("walkable"):
		var foot: Vector2 = cursor + Vector2.DOWN * w.height
		if w.height_at(foot) == w.height and (deck == null or w.height > deck.height):
			if foot.distance_to(p.global_position) <= 460.0:
				target = foot
				deck = w
	var travel: Vector2 = (target - p.global_position).limit_length(460.0)
	p.slam_to(p.global_position + travel, 0.0, 0.0, null, 0.6, 200.0, deck)


func _draw_field() -> void:
	var blink := 1.0 if life - _t > 2.0 or int(_t * 8) % 2 == 0 else 0.45
	# Keep the outer edge at the gameplay radius, even during deployment.
	_floor.draw_set_transform(Vector2.ZERO, 0, ISO)
	var wash := Color(color, 0.1 if kind == "stasis" else 0.06)
	_floor.draw_circle(Vector2.ZERO, radius, wash)
	if kind != "beacon" and kind != "launchpad":
		_floor.draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(color, 0.63 * blink), 3, true)
		for i in 6:
			var a := i * PI / 3.0 + _t * 0.42
			_floor.draw_arc(Vector2.ZERO, radius - 6, a, a + 0.18, 6, Color(color, blink), 5, true)
		var sweep := fmod(_t * 0.62, 1.0)
		var r := radius * sweep
		_floor.draw_arc(Vector2.ZERO, r, 0, TAU, 54, Color(color, 0.33 * sin(sweep * PI)), 5, true)


func _draw() -> void:
	var fade := clampf((life - _t) / 0.6, 0, 1)
	var blink := 1.0 if life - _t > 2.0 or int(_t * 8) % 2 == 0 else 0.45
	var pulse := 0.5 + 0.5 * sin(_t * 5)
	modulate.a = fade
	# A small visual offset places the housing on the near side of its base.
	var offset := Vector2(0, 0 if kind in ["launchpad", "stasis"] else minf(26, radius * 0.25))
	offset.y -= mount_height
	draw_set_transform(offset, 0, Vector2.ONE)
	_glow(Vector2(0, -16), 72, Color(color, 0.28 * blink))
	_foot(47 if kind == "launchpad" else 32, color, offset)
	match kind:
		"launchpad":
			var kick := maxf(0, _pad_cd - 0.7) * 115
			for i in 3:
				var k := fmod(_t * 1.4 + i / 3.0, 1)
				var tip := Vector2(0, -10 - 33 * k - kick)
				for side in [-1, 1]:
					_beam(tip, tip + Vector2(17 * side, 9), Color(GOLD, 1 - k * k), 6)
		"beacon":
			draw_rect(Rect2(-9, -460, 18, 400), Color(GOLD, 0.1))
			_plate(Vector2(0, -41), Vector2(34, 68))
			_beam(Vector2(0, -14), Vector2(0, -62), GOLD, 12)
			for i in 3:
				var k := fmod(_t + i / 3.0, 1)
				draw_set_transform(offset + Vector2(0, -15 - k * 49), 0.0, ISO)
				draw_arc(Vector2.ZERO, 24 + 6 * sin(k * PI), 0, TAU, 36, Color(GOLD, 1 - k * k), 5, true)
			draw_set_transform(offset, 0, Vector2.ONE)
			_plate(Vector2(0, -68), Vector2(42, 16), PINK_HI)
		"interceptor":
			for i in 3:
				var a := _t * 2.4 + TAU * i / 3
				var pos := Vector2(cos(a) * 27, -55 + sin(a) * 15)
				_strut(Vector2(0, -10), pos, 10, PINK_LOW)
				_lens(pos, 9, ICE)
			_plate(Vector2(0, -17), Vector2(30, 22))
		"stasis":
			for side in [-1, 1]:
				_strut(Vector2(25 * side, -7), Vector2(side * 18, -63), 7, PINK_LOW)
				var y: int = -35 + side * 21
				draw_colored_polygon([Vector2(-14, y), Vector2(14, y), Vector2(0, -35)], VIOLET)
				_plate(Vector2(0, y + 6 * side), Vector2(45, 14))
			_beam(Vector2(0, -48), Vector2(0, -22), VIOLET, 3)
			_star(Vector2(0, -51 + fmod(_t, 1) * 32), 10, Color.WHITE)
		_:
			_station(pulse, offset)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for z in _zaps:
		_beam(z[0] + offset, z[1], ICE, 5)
		_star(z[1], 16, Color.WHITE)


func _station(pulse: float, offset: Vector2) -> void:
	var center := Vector2(0, -34)
	for side in [-1, 1]:
		var pos := Vector2(29 * side, -27)
		_plate(pos, Vector2(15, 34), SHELL)
		_beam(pos + Vector2(0, 9), pos - Vector2(0, 8), color, 5)
	_plate(Vector2(0, -32), Vector2(55, 58))
	_plate(center, Vector2(42, 34), INK)
	_glow(center, 34, Color(color, 0.45))
	match kind:
		"medical":
			_plus(center, 11 + pulse * 3, MINT)
			_plus(center, 8, Color.WHITE)
			for i in 3:
				var k := fmod(_t * 0.8 + i / 3.0, 1)
				_plus(Vector2(19 * sin(5 * k + i), -52 - k * 44), 6, Color(MINT, sin(PI * k)))
		"scrambler":
			for i in 6:
				var h := 3.0 + 9 * absf(sin(_t * 8 + i))
				draw_rect(Rect2(-17 + i * 6, -34 - h, 4, 2 * h), VIOLET)
			_dish(offset + Vector2(0, -67), 0.65 * sin(_t * 2), _t, VIOLET)
