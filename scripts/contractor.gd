extends "res://scripts/deploying_enemy.gd"


func _init() -> void:
	unit_scene = preload("res://scenes/characters/robot_dog.tscn")


func _find_spot() -> bool:
	return player.is_in_group("player") and super._find_spot()
