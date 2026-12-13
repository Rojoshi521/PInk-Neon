extends "res://scripts/effects/bullet.gd"

var bounced := false


func _bounce_wall(normal: Vector2, distance: float, impact_height: float) -> bool:
	if bounced or normal.is_zero_approx():
		return false
	bounced = true
	_traveled += distance
	height = impact_height
	direction = direction.bounce(normal)
	global_position += normal*2
	rotation = (direction - Vector2(0,height_rate)).angle()
	_tail = 0
	return true


func _draw() -> void:
	for i in 4:
		var tint := Color.from_hsv(fmod(.84+i*.18,1.),.75,1.)
		draw_line(Vector2(-_tail,0),Vector2(0,i*3-4.5),Color(tint,.65),2.7,true)
	draw_colored_polygon([Vector2(-13,-7),Vector2(16,0),Vector2(-6,0)],Color("ff52ac"))
	draw_colored_polygon([Vector2(-6,0),Vector2(16,0),Vector2(-13,7)],Color("72fcff"))
	draw_line(Vector2(-9,0),Vector2(15,0),Color.WHITE,2,true)
