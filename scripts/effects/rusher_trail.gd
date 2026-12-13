extends "res://scripts/effects/portable_light.gd"
## One fixture per dash. Save floor height along the path so it also works on stairs.
var runner: Node2D
var points := PackedVector2Array()
var lifts := PackedFloat32Array()
var disabled := 0.
var captured := 0.
var mount_lift := 0.


func _ready() -> void:
	colour = "orange"
	life = 4.
	radius = 44.
	super._ready()
	z_as_relative = true
	z_index = -1 if mount_lift < 1 else 1
	_light.texture_scale = 1.45


func extend_to(point: Vector2, lift: float) -> void:
	var local := to_local(point)
	if not points.is_empty() and local.distance_to(points[-1]) < 3:
		return
	points.append(local)
	lifts.append(lift)
	_light.position = local-Vector2.DOWN*lift
	_t = 0.


func _process(delta: float) -> void:
	disabled = maxf(0.,disabled-delta)
	captured = maxf(0.,captured-delta)
	super._process(delta)
	_light.enabled = is_lit()


func is_lit() -> bool:
	return disabled <= 0 and points.size() > 1 and _t < life


func is_friendly() -> bool:
	return captured > 0


func set_friendly(seconds: float) -> void:
	captured = seconds


func switch_off(seconds: float) -> void:
	disabled = seconds


func covers(point: Vector2, lift := 0.) -> bool:
	var p := to_local(point)/ISO
	if p.length() > 850:
		return false
	for i in range(1,points.size()):
		if absf(lifts[i]-lift) < 35 and p.distance_to(Geometry2D.get_closest_point_to_segment(p,points[i-1]/ISO,points[i]/ISO)) <= radius:
			return true
	return false


func zone_center() -> Vector2:
	return global_position if points.is_empty() else to_global(points[points.size()/2])


func zone_points() -> Array:
	return [zone_center()]


func projected_center() -> Vector2:
	return zone_center()-Vector2.DOWN*mount_lift


func _draw() -> void:
	if not is_lit():
		return
	var path := PackedVector2Array()
	for i in points.size():
		path.append((points[i]-Vector2.DOWN*lifts[i])/ISO)
	var fade := clampf((life-_t)*1.7,0.,1.)
	draw_set_transform(Vector2.ZERO,0,ISO)
	draw_polyline(path,Color(COLS[colour],.21*fade),radius*2,true)
	draw_polyline(path,Color(COLS[colour],.85*fade),12.,true)
	draw_polyline(path,Color(1.,.95,.62,fade),3.,true)
	for i in range(0,path.size(),3):
		draw_circle(path[i]+Vector2(sin(i)*20,-fmod(55*_t+i*17.,54.)),3.,Color(COLS[colour],fade))
