extends "res://scripts/effects/bullet.gd"
const SHEET := preload("res://art/surge/surge.png")
const ARM := Rect2(1258,663,146,330)
var rocket := false


func _ready() -> void:
	super._ready()
	if rocket:
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		info.knockback = 215.0


static func fist(canvas: Node2D, at: Vector2, angle: float) -> void:
	canvas.draw_set_transform(at,angle-PI/2,Vector2(.235,.18))
	canvas.draw_texture_rect_region(SHEET,Rect2(Vector2(-70,-267),ARM.size),ARM)
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _draw() -> void:
	if rocket:
		var tail := 94+12*sin(_traveled*.1)
		draw_colored_polygon([Vector2(-tail,0),Vector2(-41,-13),Vector2(-41,13)],color)
		draw_line(Vector2(-tail+19,0),Vector2(-40,0),Color.WHITE,6,true)
		fist(self,Vector2.ZERO,0)
	else:
		draw_line(Vector2(-minf(_tail,46),0),Vector2.ZERO,color,7,true)
		draw_circle(Vector2.ZERO,16,Color(color,.27))
		draw_circle(Vector2.ZERO,9,color)
		draw_circle(Vector2.ZERO,5,Color.WHITE)
