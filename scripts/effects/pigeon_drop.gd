extends "res://scripts/effects/bullet.gd"


func _ready() -> void:
	super._ready()
	material = shared_material(true)


func _draw() -> void:
	for i in 3:
		var t := minf(_tail,18.0*(i+1))
		draw_circle(Vector2(-t,sin(_traveled*.06+i)*4),5-i,Color(1,1,.86,.8))
	draw_set_transform(Vector2.ZERO,_traveled*.024,Vector2.ONE)
	draw_texture_rect_region(preload("res://art/pigeon/pigeon.png"),Rect2(-20,-17,40,34),Rect2(1344,790,181,161))
