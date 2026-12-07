extends Node2D
## The faint cone that shows where your shots can land. It starts at the barrel, points
## at the crosshair, and is as wide as the gun's current spread: wide when firing from
## the hip, tight while aiming (right click), and it widens briefly during rapid fire.
## Belongs to the player; its settings are in the player's "Aim Cone" section.

var player: Node


func _ready() -> void:
	player = get_parent()


func _process(_delta: float) -> void:
	visible = player.show_aim_cone and player.can_shoot()
	if visible:
		queue_redraw()


func _draw() -> void:
	if not visible or player.weapon() == "":
		return
	var muzzle: Vector2 = player.muzzle_position()
	var target: Vector2 = player.aim_point() - player.global_position
	var dir := target - muzzle
	var dist := dir.length()
	if dist < 40.0:
		dir = player.facing_vector()
		dist = 300.0
	dir = dir.normalized()
	var spread := deg_to_rad(player.current_spread)

	# The cone reaches the crosshair, then fades out a little past it. It never goes
	# past the gun's range, so if the crosshair is out of range the cone stops short.
	var gun_range: float = player.WEAPON_STATS[player.weapon()].range
	var reach := clampf(dist, 120.0, gun_range * 0.85)
	var tail := minf(reach + maxf(90.0, reach * 0.3), gun_range)
	var a: float = player.aim_cone_opacity
	var c: Color = player.aim_cone_color

	var near_arc := _arc(muzzle, dir, spread, reach)
	var far_arc := _arc(muzzle, dir, spread, tail)

	# Main body: barrel to crosshair.
	var body := PackedVector2Array([muzzle])
	var body_colors := PackedColorArray([Color(c, a)])
	for p in near_arc:
		body.append(p)
		body_colors.append(Color(c, a * 0.8))
	draw_polygon(body, body_colors)

	# Tail: fades to nothing past the crosshair.
	var band := PackedVector2Array()
	var band_colors := PackedColorArray()
	for p in near_arc:
		band.append(p)
		band_colors.append(Color(c, a * 0.8))
	for i in range(far_arc.size() - 1, -1, -1):
		band.append(far_arc[i])
		band_colors.append(Color(c, 0.0))
	draw_polygon(band, band_colors)

	# Slightly stronger edges so the width reads clearly.
	for side in [-1.0, 1.0]:
		var edge_dir: Vector2 = dir.rotated(spread * side)
		draw_polyline_colors(
			PackedVector2Array([muzzle, muzzle + edge_dir * reach, muzzle + edge_dir * tail]),
			PackedColorArray([Color(c, a * 1.5), Color(c, a * 2.5), Color(c, 0.0)]), 1.5, true)


## Points along a curved edge, from one side of the cone to the other.
func _arc(origin: Vector2, dir: Vector2, spread: float, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 10
	for i in steps + 1:
		var ang := lerpf(-spread, spread, float(i) / steps)
		pts.append(origin + dir.rotated(ang) * radius)
	return pts
