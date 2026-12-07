extends Node
## Game-wide settings, available from any script as "Settings" (it's an Autoload:
## Project > Project Settings > Globals). Saved to disk so they stick between sessions.

const SAVE_PATH := "user://settings.cfg"

var screen_shake := true:
	set(value):
		screen_shake = value
		save()


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		screen_shake = cfg.get_value("game", "screen_shake", true)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "screen_shake", screen_shake)
	cfg.save(SAVE_PATH)
