extends "res://scripts/effects/bullet.gd"


func _draw() -> void:
	var r := 12+sin(_traveled*.095)*2
	for i in 3:
		var path := PackedVector2Array()
		for j in 12:
			var x := _tail*j/12.0
			path.append(Vector2(-x,sin((_traveled-x)*.09+i*TAU/3)*r*(1-j*.06)))
		draw_polyline(path,Color(color,.8),4,true)
	draw_circle(Vector2.ZERO,r*2,Color(color,.19))
	draw_circle(Vector2.ZERO,r,color)
	draw_circle(Vector2.ZERO,r*.6,Color.WHITE)
