extends "res://scripts/encore_sprite.gd"

func _ready() -> void:
	bind_skin(1,preload("res://art/encore/rummage.jpg"),Vector2(613,728),.38,146)

func _pose(pose:Transform2D,power:float) -> Transform2D:
	var fan := .21*power if action=="fan" else 0.
	var grab := power*(.19 if action=="magnet" else -.13)
	var toss := -.34*power if action in ["garbage","lid","dive"] else 0.
	ink.set_shader_parameter("joints",Vector4(fan,grab,toss,power))
	pose.origin.y+=hidden_depth*161.
	if action=="hop" and hidden_depth==0.: pose.origin.y-=power*45.
	return pose
