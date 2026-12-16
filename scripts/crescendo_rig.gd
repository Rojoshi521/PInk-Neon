extends "res://scripts/encore_sprite.gd"

func _ready() -> void:
	bind_skin(2,preload("res://art/encore/crescendo.jpg"),Vector2(604,700),.424,162)

func _pose(pose:Transform2D,power:float) -> Transform2D:
	var tempo := sin(clock*6.)
	var casting := action not in ["walk","idle","stun","defeat"]
	var baton := .10*tempo
	var glove := .075*tempo
	if casting:
		baton+=.41*power-.14
		glove+=power*(-.28 if action in ["duet","chord","cross"] else .29)
		if action in ["gliss","sweep"]: glove+=sin(elapsed*11.)*.13
	ink.set_shader_parameter("joints",Vector4(baton,glove,-.075*power,0.))
	return pose
