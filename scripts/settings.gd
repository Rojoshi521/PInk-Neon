extends Node
## Game-wide settings, available from any script as "Settings" (it's an Autoload:
## Project > Project Settings > Globals). Saved to disk so they stick between sessions.

signal menu_music_changed

var loading := false
var city_volume := 75:
	set(value):
		city_volume = clampi(value,0,100)
		save()

var run_volume := 75:
	set(value):
		run_volume = clampi(value,0,100)
		save()

var menu_volume := 75:
	set(value):
		menu_volume = clampi(value,0,100)
		save()

var enemy_volume := 75:
	set(value):
		enemy_volume = clampi(value,0,100)
		save()

var player_volume := 75:
	set(value):
		player_volume = clampi(value,0,100)
		save()

var menu_music := true:
	set(value):
		menu_music = value
		menu_music_changed.emit()
		save()

const SAVE_PATH := "user://settings.cfg"

var screen_shake := true:
	set(value):
		screen_shake = value
		save()


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		loading = true
		city_volume = cfg.get_value("audio","city_volume",75)
		run_volume = cfg.get_value("audio","run_volume",75)
		menu_volume = cfg.get_value("audio","menu_volume",75)
		enemy_volume = cfg.get_value("audio","enemy_volume",75)
		player_volume = cfg.get_value("audio","player_volume",75)
		menu_music = cfg.get_value("audio", "menu_music", true)
		screen_shake = cfg.get_value("game", "screen_shake", true)
		loading = false


func save() -> void:
	if loading:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("game", "screen_shake", screen_shake)
	cfg.set_value("audio", "menu_music", menu_music)
	cfg.set_value("audio","city_volume",city_volume)
	cfg.set_value("audio","run_volume",run_volume)
	cfg.set_value("audio","menu_volume",menu_volume)
	cfg.set_value("audio","enemy_volume",enemy_volume)
	cfg.set_value("audio","player_volume",player_volume)
	cfg.save(SAVE_PATH)
