extends Node2D
## A game level. Press Esc to go back to the main menu.

const MENU_SCENE := "res://scenes/main_menu.tscn"

## Size of the level in pixels. When set, the camera stops at the edges of the level
## instead of showing empty space past them. (0, 0) = no limits.
@export var level_size := Vector2.ZERO


func _ready() -> void:
	if level_size != Vector2.ZERO:
		var cam := get_viewport().get_camera_2d()
		if cam == null:
			await get_tree().process_frame
			cam = get_viewport().get_camera_2d()
		if cam != null:
			cam.limit_left = 0
			cam.limit_top = 0
			cam.limit_right = int(level_size.x)
			cam.limit_bottom = int(level_size.y)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuAudio.play("back")
		get_tree().change_scene_to_file(MENU_SCENE)
