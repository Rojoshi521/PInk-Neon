extends "res://scripts/encore_sprite.gd"

func _ready() -> void:
	bind_skin(3,preload("res://art/encore/toxolotl.jpg"),Vector2(623,684),.36,168)

func _pose(pose:Transform2D,power:float) -> Transform2D:
	var flick := -.18*power if action=="tail" else 0.
	var spit := power if action in ["acid","mine","undertow"] else 0.
	var flare := .12*power if action!="regen" else sin(clock*8.)*.10
	ink.set_shader_parameter("joints",Vector4(flick,flare,spit,0.))
	if action=="breach": pose.origin.y-=sin(PI*clampf(elapsed/1.5,0.,1.))*87.
	return pose

func _extras() -> void:
	if action not in ["regen","acid","mine"]: return
	for i in 6:
		var t := fmod(clock*.96+i*.17,1.)
		var p := Vector2(382.+i*93.,375.-t*267.)
		if action!="regen": p=Vector2(818.+(i-3)*t*55.,588.-t*102.)
		var r := (1.-t)*25.
		overlay.draw_circle(p,r,Color("daff34"))
		overlay.draw_circle(p-Vector2.ONE*r*.28,r*.29,WHITE)
