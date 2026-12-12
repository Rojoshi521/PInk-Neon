extends Node2D
## The cone replaces the pointer during play. Its color follows the character
## and its width follows the current spread. Menus use the system pointer.

var player: Node


func _ready() -> void:
	player = get_parent()
	hide()


func _notification(what: int) -> void:
	# Paused nodes stop processing, so restore the pointer as the menu opens.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _playing() -> bool:
	if player.dead:
		return false
	# Keep the workshop's tools clickable alongside the embedded playtest.
	var container := get_viewport().get_parent()
	if container is SubViewportContainer:
		return container.get_viewport().gui_get_hovered_control() == container
	# Between consecutive pickers the tree can briefly be unpaused.
	var director := get_tree().get_first_node_in_group("run_director")
	if director and "phase" in director:
		return director.phase in [director.Phase.FIGHT, director.Phase.CHEST]
	return true


func _process(_delta: float) -> void:
	var playing := _playing()
	var mode := Input.MOUSE_MODE_HIDDEN if playing else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	visible = playing and player.show_aim_cone and player.can_shoot()
	if visible:
		queue_redraw()


# Snapshot uses the very same world-space sector, including the faded tail.
static func sector(player: Node) -> Dictionary:
	var muzzle: Vector2 = player.muzzle_position()
	var target: Vector2 = player.aim_point() - player.global_position
	var dir := target - muzzle
	var dist := dir.length()
	if dist < 40.0:
		dir = player.facing_vector()
		dist = 300.0
	dir = dir.normalized()
	var spread := deg_to_rad(player.current_spread)

	# Fade just past the aim point, capped at the current range.
	var gun_range: float = player.WEAPON_STATS[player.weapon()].range
	var reach := clampf(dist, 120.0, gun_range * 0.85)
	var tail := minf(reach + maxf(90.0, reach * 0.3), gun_range)
	return {"origin": player.global_position + muzzle, "dir": dir, "spread": spread, "reach": reach, "tail": tail}


func _draw() -> void:
	if not visible or player.weapon() == "":
		return
	var cone := sector(player)
	var muzzle: Vector2 = cone.origin - player.global_position
	var dir: Vector2 = cone.dir
	var spread: float = cone.spread
	var reach: float = cone.reach
	var tail: float = cone.tail
	var a: float = player.aim_cone_opacity
	var c: Color = player.aim_cone_color

	var near_arc := _arc(muzzle, dir, spread, reach)
	var far_arc := _arc(muzzle, dir, spread, tail)

	# Main body up to the aim point.
	var body := PackedVector2Array([muzzle])
	var body_colors := PackedColorArray([Color(c, a)])
	for p in near_arc:
		body.append(p)
		body_colors.append(Color(c, a * 0.8))
	draw_polygon(body, body_colors)

	# Tail fades to nothing past the aim point.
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
