extends "res://scripts/effects/bullet.gd"
const PINK := Color("ff349a")


func _ready() -> void:
	super._ready()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


static func star(canvas: Node2D, at: Vector2, angle: float) -> void:
	canvas.draw_set_transform(at,angle,Vector2.ONE)
	var points := PackedVector2Array()
	for i in 4:
		points.append(Vector2(19,-6).rotated(i*PI/2))
		points.append(Vector2(5,4).rotated(i*PI/2))
	canvas.draw_colored_polygon(points,Color("d4b4d7"))
	for i in 4:
		var a := points[2*i]
		canvas.draw_line(a,points[2*i+1],PINK,3,true)
	canvas.draw_circle(Vector2.ZERO,5,Color("30182f"))
	canvas.draw_circle(Vector2.ZERO,2,PINK)
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _draw() -> void:
	var tail := clampf(_tail,1,60)
	draw_colored_polygon([Vector2(-tail,0),Vector2(0,9),Vector2(0,-9)],Color(PINK,.46))
	star(self,Vector2.ZERO,_traveled*.047)
