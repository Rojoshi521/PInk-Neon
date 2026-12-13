extends "res://scripts/effects/bullet.gd"
const REGION := Rect2(899,707,122,290)
const SHEET := preload("res://art/gearhead/gearhead.png")


func _ready() -> void:
	super._ready()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _draw() -> void:
	var tail := clampf(_tail,1,70)
	draw_colored_polygon([Vector2(-tail,0),Vector2(0,10),Vector2(0,-10)],Color(1,.74,.12,.55))
	draw_set_transform(Vector2.ZERO,_traveled*.033,Vector2(.19,.19))
	draw_texture_rect_region(SHEET,Rect2(-REGION.size*.5,REGION.size),REGION)
