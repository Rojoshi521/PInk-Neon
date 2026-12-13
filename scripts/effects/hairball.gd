extends "res://scripts/effects/bullet.gd"
const SHEET := preload("res://art/cat/cat.png")


var launch_level := 0.0
var target: CharacterBody2D


func _ready() -> void:
	super._ready()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	height_rate = 0
	launch_level = info.attacker.height
	target = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	# The shared bullet ray runs on the floor. Ignore off-level feet only for this step.
	var count := exclude.size()
	if is_instance_valid(target) and absf(target.height-launch_level)>36:
		exclude.append(target.get_rid())
		exclude.append(target.get_node("FeetHitbox").get_rid())
	super._physics_process(delta)
	exclude.resize(count)


func _draw() -> void:
	var tail := minf(76,_tail)
	for i in 3:
		var y := (i-1)*8.0
		draw_line(Vector2(-tail*(1-.22*i),y),Vector2(0,y),Color(color,.63),4,true)
	draw_set_transform(Vector2.ZERO,_traveled*.046,Vector2.ONE)
	draw_texture_rect_region(SHEET,Rect2(-22,-20,44,40),Rect2(959,717,295,266))
