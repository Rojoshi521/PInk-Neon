extends Node
## Game-wide settings, available from any script as "Settings" (it's an Autoload:
## Project > Project Settings > Globals). Saved to disk so they stick between sessions.

signal menu_music_changed

const Graphics = preload("res://scripts/graphics.gd")

var loading := false
var adjusting_sound := false
var master_volume := 100:
	set(value):
		master_volume = clampi(value,0,100)
		AudioServer.set_bus_mute(0,master_volume==0)
		AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,master_volume*.01)))
		save()

var music_volume := 100:
	set(value):
		music_volume = clampi(value,0,100)
		menu_music_changed.emit()
		save()

var boss_volume := 75:
	set(value):
		boss_volume = clampi(value,0,100)
		save()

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

# Keep the existing on/off API for menu callers and older save files.
var menu_music: bool:
	get: return music_volume>0
	set(value):
		if not value: music_volume = 0
		elif music_volume==0: music_volume = 100

const SAVE_PATH := "user://settings.cfg"

# Percentages are independent of the graphics preset and the camera master switch.
const FEEDBACK := {"kick_strength":"CAMERA KICK","hitstop":"HITSTOP + SLOW MOTION","hit_flash":"HIT FLASH"}
var kick_strength := 75
var hitstop := 100
var hit_flash := 85

var screen_shake := true:
	set(value):
		screen_shake = value
		save()


func _ready() -> void:
	load_settings(SAVE_PATH)


func load_settings(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		loading = true
		city_volume = cfg.get_value("audio","city_volume",75)
		run_volume = cfg.get_value("audio","run_volume",75)
		menu_volume = cfg.get_value("audio","menu_volume",75)
		enemy_volume = cfg.get_value("audio","enemy_volume",75)
		player_volume = cfg.get_value("audio","player_volume",75)
		master_volume = cfg.get_value("audio","master_volume",100)
		music_volume = cfg.get_value("audio","music_volume",100 if cfg.get_value("audio","menu_music",true) else 0)
		boss_volume = cfg.get_value("audio","boss_volume",run_volume)
		for key in Graphics.TITLES:
			Graphics.set_level(key,int(cfg.get_value("graphics",key,2)))
		screen_shake = cfg.get_value("game", "screen_shake", true)
		for key in FEEDBACK:
			set(key,clampi(int(cfg.get_value("game",key,get(key))),0,100))
		loading = false


func save(path := SAVE_PATH) -> void:
	if loading or adjusting_sound:
		return
	var cfg := ConfigFile.new()
	for key in Graphics.TITLES:
		cfg.set_value("graphics",key,Graphics.level(key))
	cfg.set_value("game", "screen_shake", screen_shake)
	for key in FEEDBACK: cfg.set_value("game",key,get(key))
	cfg.set_value("audio", "menu_music", menu_music)
	cfg.set_value("audio","master_volume",master_volume)
	cfg.set_value("audio","music_volume",music_volume)
	cfg.set_value("audio","boss_volume",boss_volume)
	cfg.set_value("audio","city_volume",city_volume)
	cfg.set_value("audio","run_volume",run_volume)
	cfg.set_value("audio","menu_volume",menu_volume)
	cfg.set_value("audio","enemy_volume",enemy_volume)
	cfg.set_value("audio","player_volume",player_volume)
	if cfg.save(path)!=OK: push_warning("Could not save settings")
