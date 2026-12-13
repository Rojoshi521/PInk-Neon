extends "res://scripts/deploying_enemy.gd"
var turret: Node2D:
	get:
		return unit


func _init() -> void:
	unit_scene = preload("res://scenes/characters/mercenary_turret.tscn")


func _shot_directions(dir: Vector2) -> Array[Vector2]:
	var volley: Array[Vector2] = []
	for i in range(-2,3):
		volley.append(dir.rotated(deg_to_rad(i*6.0)))
	return volley
