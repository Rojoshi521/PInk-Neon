extends Node2D
## A thrown grenade: arcs through the air to where you were standing, lands, shows a red
## warning ring on the floor while its light blinks faster and faster, then explodes.
## Anyone (the player) inside the ring when it goes off gets hurt - so get out of the ring.

const Sparks = preload("res://scripts/effects/sparks.gd")

var from := Vector2.ZERO        ## floor point it's thrown from
var from_height := 150.0        ## how high above that floor point it leaves his hand
var to := Vector2.ZERO          ## floor point it lands on
var to_height := 0.0            ## the floor's height there (you up on stairs or a landing)
var flight_time := 0.7
var arc_height := 170.0         ## how high it loops up on the way
var fuse := 0.9                 ## seconds on the floor before it goes off
var radius := 120.0             ## blast size (the ring)
var damage := 40.0
var detonation_sound := "h3_blast"
var source_name := "Unknown"
var thrower: Node = null        ## Source of the hit for player effects.
var fire_time := 2.5            ## leaves the ground burning this long (0 = no fire)

var _t := 0.0
var _boom_t := -1.0


func _ready() -> void:
	if is_instance_valid(thrower) and thrower.get("display_name"):
		source_name = str(thrower.display_name)
	flight_time /= Run.Pace.PROJECTILE # Leave the fuse and burning time alone.
	z_index = 25
	z_as_relative = false
	global_position = Vector2.ZERO
	add_to_group("enemy_grenade")


func _process(delta: float) -> void:
	delta *= Run.enemy_time       # Time Fracture
	_t += delta
	if _boom_t < 0.0 and _t >= flight_time + fuse:
		_explode()
	if _boom_t >= 0.0:
		_boom_t += delta
		if _boom_t >= 0.45:
			queue_free()
			return
	queue_redraw()


func floor_position() -> Vector2:
	return from.lerp(to, clampf(_t / maxf(flight_time, 0.001), 0.0, 1.0))


func _damage_barrels(element := "blast") -> void:
	var chain := {}
	var street := get_tree().get_first_node_in_group("street_terrain")
	if street and street.get_world_2d()==get_world_2d() and street.reactions.combat():
		chain = street.reactions.begin(street.world_key(to),false)
		if element=="toxic":
			street.reactions.add_field(to,to_height,"toxic",radius,3.,chain)
		street.reactions.area(to,to_height,radius+80.,element,chain)
	preload("res://scripts/effects/barrel_burst.gd").damage_barrels(self,to,radius,to_height,damage,false,chain)


func _explode() -> void:
	EnemyAudio.at(self,to,detonation_sound)
	remove_from_group("enemy_grenade")
	_boom_t = 0.0
	var centre := to
	_damage_barrels("fire" if fire_time>0. else "blast")
	var city = get_tree().get_first_node_in_group("city_life")
	if city and damage>0:
		city.blast(centre,radius,to_height)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("dead") != true:
		var d: Vector2 = player.global_position - centre
		var inside := Vector2(d.x, d.y * 2.0).length() <= radius   # the ring is an ellipse on the floor
		var level_ok := absf(float(player.get("height")) - to_height) < 70.0
		if inside and level_ok:
			player.hit(damage * Run.enemy_damage_mult(), player.global_position - Vector2(0, 100.0 + to_height), d.normalized(), {"kind": "explosive", "attacker": thrower if is_instance_valid(thrower) else null, "source_name": source_name, "knockback": 280.0})
	for i in 4:
		var s := Sparks.take(Sparks) as Sparks
		s.global_position = centre - Vector2(0, to_height + 10.0)
		s.direction = Vector2.UP.rotated(i * PI / 2.0 + 0.4)
		s.color = [Color(1, 0.55, 0.15), Color(1, 0.85, 0.3), Color(1, 0.3, 0.5), Color(1, 0.7, 0.2)][i]
		s.count = 12
		s.life = 0.4
		get_parent().add_child(s)
	# the ground keeps burning for a moment (an environmental hazard)
	if fire_time > 0.0:
		var f = load("res://scripts/effects/damage_field.gd").new()
		f.radius = radius * 0.6
		f.dps = 14.0 * Run.enemy_damage_mult()
		f.duration = fire_time
		f.color = Color(1.0, 0.45, 0.1)
		f.hurts_player = true
		f.info = {"kind": "hazard", "source_name": source_name}
		get_parent().add_child(f)
		f.global_position = centre - Vector2(0, to_height)
		var street := get_tree().get_first_node_in_group("street_terrain")
		if street and street.get_world_2d()==get_world_2d() and street.reactions.combat():
			f.floor_lift = to_height
			street.reactions.add_field(centre,to_height,"fire",f.radius,fire_time,street.reactions.begin(street.world_key(to),false),f)
	# loud: henchmen come to look
	for h in get_tree().get_nodes_in_group("npc"):
		if player:
			h.heard_gunshot(player.global_position)


func _ellipse(centre: Vector2, r: float, col: Color, filled: bool, width := 2.0) -> void:
	draw_set_transform(centre, 0.0, Vector2(1.0, 0.5))
	if filled:
		draw_circle(Vector2.ZERO, r, col)
	else:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, col, width * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	var ground := to - Vector2(0, to_height)
	if _boom_t >= 0.0:
		var k := _boom_t / 0.45
		var r := radius * (0.5 + 0.7 * k)
		_ellipse(ground, r, Color(1, 0.6, 0.2, 0.55 * (1.0 - k)), true)
		_ellipse(ground, r * 0.55, Color(1, 0.95, 0.7, 0.8 * (1.0 - k)), true)
		draw_circle(ground - Vector2(0, 30.0 * k), 55.0 * (1.0 - k) + 10.0, Color(1, 0.8, 0.4, 0.7 * (1.0 - k)))
		return
	if _t < flight_time:
		var p := _t / flight_time
		var floor_pt := floor_position()
		var floor_h := lerpf(0.0, to_height, p)
		var h := lerpf(from_height, to_height, p) + arc_height * 4.0 * p * (1.0 - p)
		_ellipse(floor_pt - Vector2(0, floor_h), 7.0, Color(0, 0, 0, 0.35), true)
		_draw_grenade(floor_pt - Vector2(0, h), 0.15)
		return
	# on the floor: warning ring, filling up as the fuse burns
	var f := (_t - flight_time) / fuse
	_ellipse(ground, radius, Color(1, 0.15, 0.25, 0.12 + 0.18 * f), true)
	_ellipse(ground, radius * f, Color(1, 0.2, 0.3, 0.25), true)
	_ellipse(ground, radius, Color(1, 0.25, 0.35, 0.85), false, 1.5)
	_draw_grenade(ground - Vector2(0, 5), lerpf(0.18, 0.05, f))


func _draw_grenade(at: Vector2, blink_every: float) -> void:
	draw_circle(at, 7.0, Color(0.12, 0.12, 0.13))
	draw_circle(at + Vector2(-2, -2), 2.5, Color(0.35, 0.35, 0.38))
	if fmod(_t, blink_every * 2.0) < blink_every:
		draw_circle(at + Vector2(0, -6), 3.0, Color(1, 0.2, 0.45))
		draw_circle(at + Vector2(0, -6), 8.0, Color(1, 0.2, 0.45, 0.3))
