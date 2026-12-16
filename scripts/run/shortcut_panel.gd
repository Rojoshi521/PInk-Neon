extends StaticBody2D
## A cracked kit panel retains the original footprint and damage hitbox.
var durability := 24.
var director


func mark(owner_node: Node):
	director = owner_node
	add_to_group("shortcut_panel")
	var paint := Node2D.new()
	paint.position.y = -get_meta("floor_lift",0.)-get_node("Sprite").lift
	paint.z_index = 1
	add_child(paint)
	paint.draw.connect(func():
		var line := PackedVector2Array([Vector2(-38,-15),Vector2(3,0),Vector2(-16,20),Vector2(19,24),Vector2(8,58)])
		paint.draw_polyline(line,Color("16132c"),11,true)
		paint.draw_polyline(line,Color("ff8e35"),5,true)
		paint.draw_string_outline(ThemeDB.fallback_font,Vector2(-60,-25),"BREAK",HORIZONTAL_ALIGNMENT_CENTER,120,16,5,Color.BLACK)
		paint.draw_string(ThemeDB.fallback_font,Vector2(-60,-25),"BREAK",HORIZONTAL_ALIGNMENT_CENTER,120,16,Color("ffca64")))


func hit(amount: float, _point: Vector2, _dir: Vector2, info := {}):
	if not info.get("player",false) or durability<=0:
		return
	durability -= amount
	if durability>0:
		modulate = Color("ff9557")
		return
	var at := global_position-Vector2.DOWN*float(get_meta("floor_lift",0.))
	preload("res://scripts/effects/explosion.gd").blast(get_parent(),at,104.,0.,Color("ffbf63"))
	director.life.debris(global_position,get_meta("floor_lift",0.))
	director.routes.refresh_navigation()
	queue_free()
