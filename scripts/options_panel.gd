extends Control
## A small options window over the main menu. For now: fullscreen on/off and screen shake.
## More settings (volume, controls) can be added here later.

signal closed

@onready var fullscreen_button: Button = %FullscreenButton
@onready var shake_button: Button = %ShakeButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	fullscreen_button.pressed.connect(_toggle_fullscreen)
	shake_button.pressed.connect(_toggle_shake)
	back_button.pressed.connect(close)


func open() -> void:
	visible = true
	_refresh()
	fullscreen_button.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh()


func _toggle_shake() -> void:
	Settings.screen_shake = not Settings.screen_shake
	_refresh()


func _refresh() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_button.text = "FULLSCREEN:  " + ("ON" if full else "OFF")
	shake_button.text = "SCREEN SHAKE:  " + ("ON" if Settings.screen_shake else "OFF")
