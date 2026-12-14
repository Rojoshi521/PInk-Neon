extends Control
const Metro = preload("res://scripts/metro_ui.gd")
## Main menu options.


signal closed

@onready var fullscreen_button: Button = %FullscreenButton
@onready var shake_button: Button = %ShakeButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	Metro.panel($Panel,20)
	$Panel/List/Title.add_theme_font_override("font",Metro.font())
	var rows := [fullscreen_button,shake_button,%MusicButton,%RunButton,%CityButton,%EffectsButton,%EnemyButton,%MenuButton,back_button]
	for i in rows.size():
		Metro.button(rows[i],i,29)
		MenuAudio.watch(rows[i])
	fullscreen_button.pressed.connect(_toggle_fullscreen)
	shake_button.pressed.connect(_toggle_shake)
	%MusicButton.pressed.connect(func():
		Settings.menu_music = not Settings.menu_music
		MenuAudio.play("on" if Settings.menu_music else "off")
		_refresh())
	%RunButton.pressed.connect(func():
		Settings.run_volume = (Settings.run_volume + 25) % 125
		_refresh()
		MenuAudio.play("on" if Settings.run_volume else "off"))
	%CityButton.pressed.connect(func():
		Settings.city_volume = (Settings.city_volume + 25) % 125
		_refresh()
		_preview(load("res://art/audio/city.res").clips.courier,Settings.city_volume,-10.0))
	%EffectsButton.pressed.connect(func():
		Settings.player_volume = (Settings.player_volume + 25) % 125
		_refresh()
		_preview(preload("res://art/audio/player.res").clips.highscore,Settings.player_volume,-3.0))
	%EnemyButton.pressed.connect(func():
		Settings.enemy_volume = (Settings.enemy_volume + 25) % 125
		_refresh()
		_preview(EnemyAudio.BANK.clips.rat_shock,Settings.enemy_volume,-4.5))
	%MenuButton.pressed.connect(func():
		Settings.menu_volume = (Settings.menu_volume + 25) % 125
		_refresh()
		MenuAudio.preview_volume())
	back_button.pressed.connect(close)


func _preview(sound: AudioStream, level: int, gain: float) -> void:
	$Preview.stop()
	if level > 0:
		$Preview.stream = sound
		$Preview.volume_db = linear_to_db(level*.01) + gain
		$Preview.play()


func open() -> void:
	MenuAudio.play("open")
	visible = true
	_refresh()
	fullscreen_button.grab_focus()


func close() -> void:
	$Preview.stop()
	MenuAudio.play("back")
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	MenuAudio.play("off" if full else "on")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh()


func _toggle_shake() -> void:
	Settings.screen_shake = not Settings.screen_shake
	MenuAudio.play("on" if Settings.screen_shake else "off")
	_refresh()


func _refresh() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_button.text = "FULLSCREEN:  " + ("ON" if full else "OFF")
	shake_button.text = "SCREEN SHAKE:  " + ("ON" if Settings.screen_shake else "OFF")
	%CityButton.text = "CITY AMBIENCE:  %d%%" % Settings.city_volume
	%RunButton.text = "RUN MUSIC:  %d%%" % Settings.run_volume
	%MenuButton.text = "MENU SFX:  %d%%" % Settings.menu_volume
	%EnemyButton.text = "ENEMY SFX:  %d%%" % Settings.enemy_volume
	%EffectsButton.text = "PLAYER SFX:  %d%%" % Settings.player_volume
	%MusicButton.text = "MENU MUSIC:  " + ("ON" if Settings.menu_music else "OFF")
