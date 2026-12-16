extends "res://scripts/encore_sprite.gd"

func _ready() -> void:
	bind_skin(0,preload("res://art/encore/sold_out.jpg"),Vector2(488,1126),.39,139)

func _pose(pose:Transform2D,power:float) -> Transform2D:
	var recoil := power*.18 if action in ["cannon","jet","syrup","coins","surge"] else 0.
	var open := sin(PI*vending)
	ink.set_shader_parameter("joints",Vector4(recoil if action!="cannon" else 0.,recoil,open,0.))
	var down := maxf(prone,fall)
	if down>0:
		var side := -1. if reach.x<0 else 1.
		var angle := side*(PI*.5+atan2(reach.y,absf(reach.x)))
		return Transform2D(angle*down,Vector2(1.-.36*down,1.+.48*down),0.,Vector2(0,-26*down))
	if action=="tip": pose = pose.rotated(-.14*signf(reach.x)*smoothstep(.3,1.46,elapsed))
	return pose

func _extras() -> void:
	if action not in ["cannon","jet","syrup","coins","surge"]: return
	for mouth in [Vector2(169,224),Vector2(831,379)]:
		if action=="cannon" and mouth.x<300: continue
		for j in 6:
			var f := fmod(elapsed*2+j*.17,1.)
			var p: Vector2 = mouth+Vector2((j-3)*42*f,-f*(120+245*pulse(.5)))
			overlay.draw_circle(p,20*(1.-f),Color("ffbb42"))
			overlay.draw_circle(p-Vector2(3,4),13*(1.-f),WHITE)
