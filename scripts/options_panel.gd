extends Control
const Metro = preload("res://scripts/metro_ui.gd")
## Main menu options.
const MIX := {
	"master_volume":"MASTER",
	"music_volume":"MENU MUSIC",
	"run_volume":"RUN MUSIC",
	"boss_volume":"BOSS MUSIC",
	"city_volume":"CITY AMBIENCE",
	"player_volume":"PLAYER SFX",
	"enemy_volume":"ENEMY SFX",
	"menu_volume":"MENU SFX",
}
var sliders := {}
var levels := {}
const Graphics = preload("res://scripts/graphics.gd")
var graphics := PanelContainer.new()
var quality_buttons := {}
var graphics_button := Button.new()
var sound := PanelContainer.new()
var preview_timer := Timer.new()
var pending := ""



signal closed

@onready var fullscreen_button: Button = %FullscreenButton
@onready var shake_button: Button = %ShakeButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	Metro.panel($Panel,20)
	$Panel/List/Title.add_theme_font_override("font",Metro.font())
	graphics_button.name = "GraphicsButton"
	graphics_button.text = "GRAPHICS"
	$Panel/List.add_child(graphics_button)
	$Panel/List.move_child(graphics_button,%SoundButton.get_index())
	graphics_button.pressed.connect(open_graphics)
	_build_graphics()
	var rows := [fullscreen_button,shake_button,graphics_button,%SoundButton,back_button]
	for i in rows.size():
		Metro.button(rows[i],i,29)
		MenuAudio.watch(rows[i])
	fullscreen_button.pressed.connect(_toggle_fullscreen)
	shake_button.pressed.connect(_toggle_shake)
	%SoundButton.pressed.connect(open_sound)
	_build_sound()
	back_button.pressed.connect(close)


func _build_graphics():
	graphics.name = "Graphics"
	graphics.position = Vector2(380,97)
	graphics.size = Vector2(1160,886)
	graphics.add_theme_stylebox_override("panel",$Panel.get_theme_stylebox("panel"))
	add_child(graphics)
	Metro.panel(graphics,20)
	graphics.hide()
	var list := VBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation",17)
	graphics.add_child(list)
	var title := _label("GRAPHICS",46,Metro.PINK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	for key in Graphics.TITLES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		list.add_child(row)
		var tint: Color = Metro.ROUTE[quality_buttons.size()]
		var label := _label(Graphics.TITLES[key],26,tint)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		quality_buttons[key] = []
		for i in Graphics.LABELS.size():
			var button := Button.new()
			button.text = Graphics.LABELS[i]
			button.custom_minimum_size = Vector2(192,70)
			button.add_theme_font_override("font",Metro.font())
			button.add_theme_font_size_override("font_size",24)
			button.add_theme_stylebox_override("hover", Metro.box(Metro.GLASS,tint,8))
			button.add_theme_stylebox_override("focus", Metro.box(Color.TRANSPARENT,Color.WHITE,8))
			button.add_theme_color_override("font_hover_color",Metro.WHITE)
			button.pressed.connect(_set_quality.bind(key,i))
			MenuAudio.watch(button)
			quality_buttons[key].append(button)
			row.add_child(button)
	for key in Settings.FEEDBACK:
		_feedback_row(list,key)
	var hint := _label("SAVES AUTOMATICALLY    /    LIGHT HAZARDS STAY VISIBLE",18,Metro.WHITE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(hint)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size.y = 64
	Metro.button(back,0,26)
	MenuAudio.watch(back)
	back.pressed.connect(_back_to_options)
	list.add_child(back)


func _feedback_row(list: VBoxContainer,key: String):
	var row := HBoxContainer.new()
	list.add_child(row)
	var col: Color = Metro.ROUTE[Settings.FEEDBACK.keys().find(key)+1]
	var label := _label(Settings.FEEDBACK[key],21,col)
	label.custom_minimum_size = Vector2(452,46)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = key
	slider.scrollable = false
	slider.step = 5.
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var thumb := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	for icon in ["grabber","grabber_highlight"]: slider.add_theme_icon_override(icon,thumb)
	for style in ["slider","grabber_area","grabber_area_highlight","focus"]:
		slider.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	slider.draw.connect(_rail.bind(slider,col))
	row.add_child(slider)
	var value := _label("",22,col)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 116
	row.add_child(value)
	var refresh := func():
		slider.set_value_no_signal(Settings.get(key))
		value.text = "%d%%" % slider.value if slider.value else "OFF"
	graphics.visibility_changed.connect(refresh)
	refresh.call()
	slider.value_changed.connect(func(level):
		Settings.set(key,int(level))
		refresh.call()
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): Settings.save())
	slider.drag_ended.connect(func(changed):
		if changed: Settings.save())


func open_graphics():
	$Panel.hide()
	graphics.show()
	_refresh_quality()
	quality_buttons.effects[Graphics.effects].grab_focus()
	MenuAudio.play("open")


func _set_quality(key: String, level: int):
	Graphics.set_level(key,level)
	Settings.save()
	_refresh_quality()
	MenuAudio.play("on")


func _refresh_quality():
	for key in quality_buttons:
		var tint: Color = Metro.ROUTE[Graphics.TITLES.keys().find(key)]
		for i in Graphics.LABELS.size():
			var b: Button = quality_buttons[key][i]
			var selected := Graphics.level(key)==i
			var box := Metro.box(tint if selected else Metro.GLASS,tint if selected else Color("532447"),8)
			b.add_theme_stylebox_override("normal",box)
			b.add_theme_stylebox_override("hover",box if selected else Metro.box(Metro.GLASS,tint,8))
			for state in ["font_color","font_focus_color","font_hover_color"]:
				b.add_theme_color_override(state,Metro.INK if selected else Metro.WHITE)


func _build_sound():
	sound.name = "Sound"
	sound.position = Vector2(372,76)
	sound.size = Vector2(1176,928)
	sound.add_theme_stylebox_override("panel",$Panel.get_theme_stylebox("panel"))
	add_child(sound)
	Metro.panel(sound,20)
	sound.hide()
	var list := VBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation",15)
	sound.add_child(list)
	var title := _label("SOUND",46,Metro.PINK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	for key in MIX:
		_add_channel(list,key)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size.y = 68
	Metro.button(back,0,27)
	MenuAudio.watch(back)
	back.pressed.connect(_back_to_options)
	list.add_child(back)
	preview_timer.one_shot = true
	preview_timer.timeout.connect(_stop_preview)
	add_child(preview_timer)


func _label(text: String, px: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font",Metro.font())
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	return label


func _add_channel(list: VBoxContainer, key: String):
	var tint: Color = Metro.ROUTE[sliders.size()%Metro.ROUTE.size()]
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 72
	row.add_theme_constant_override("separation",20)
	list.add_child(row)
	var label := _label("     "+MIX[key],25,Metro.WHITE)
	label.custom_minimum_size.x = 328
	label.draw.connect(func(): Metro.stop(label,Vector2(14,label.size.y*.5),tint,10))
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.scrollable = false
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Native slider input provides drag capture, keyboard steps and endpoint clamping.
	slider.size_flags_vertical = Control.SIZE_FILL
	var thumb := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	for icon in ["grabber","grabber_highlight"]: slider.add_theme_icon_override(icon,thumb)
	for style in ["slider","grabber_area","grabber_area_highlight","focus"]:
		slider.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	row.add_child(slider)
	sliders[key] = slider
	var value := _label("",26,tint)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 106
	row.add_child(value)
	levels[key] = value
	slider.draw.connect(_rail.bind(slider,tint))
	slider.value_changed.connect(_adjust.bind(key))
	slider.drag_ended.connect(func(_changed): _commit())
	slider.focus_entered.connect(slider.queue_redraw)
	slider.focus_exited.connect(slider.queue_redraw)


func _rail(slider: HSlider,tint: Color):
	var start := Vector2(16,slider.size.y*.5)
	var end := Vector2(slider.size.x-16,start.y)
	var at := start.lerp(end,slider.ratio)
	slider.draw_line(start,end,Color("482c48"),12)
	slider.draw_line(start,at,tint,12)
	for i in 11:
		var point := start.lerp(end,i*.1)
		slider.draw_line(point-Vector2(0,6),point+Vector2(0,6),Metro.INK,2)
	if slider.has_focus(): slider.draw_circle(at,21,Color(tint,.28))
	Metro.stop(slider,at,Color.WHITE if slider.has_focus() else tint,15)


func open_sound():
	$Panel.hide()
	for key in MIX:
		var level: int = Settings.get(key)
		sliders[key].set_value_no_signal(level)
		levels[key].text = "%d%%" % level
	sound.show()
	sliders.master_volume.grab_focus()
	MenuAudio.play("open")


func _adjust(level: float,key: String):
	levels[key].text = "%d%%" % int(level)
	Settings.adjusting_sound = true
	Settings.set(key,int(level))
	Settings.adjusting_sound = false
	pending = key
	_stop_preview()
	# Keyboard edits have no drag_ended signal.
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _commit()


func _commit():
	if pending=="": return
	var key := pending
	pending = ""
	Settings.save()
	var level: int = Settings.get(key)
	match key:
		"run_volume","boss_volume":
			var clips: Dictionary = load("res://art/audio/run_music.res").clips
			_preview(clips.stage0 if key=="run_volume" else clips.prism,level,linear_to_db(.36))
		"city_volume": _preview(load("res://art/audio/city.res").clips.courier,level,-10.)
		"player_volume": _preview(preload("res://art/audio/player.res").clips.highscore,level,-3.)
		"enemy_volume": _preview(EnemyAudio.BANK.clips.rat_shock,level,-4.5)
		"menu_volume": MenuAudio.preview_volume()


func _stop_preview():
	preview_timer.stop()
	$Preview.stop()


func _back_to_options():
	_commit()
	_stop_preview()
	var from_graphics := graphics.visible
	sound.hide()
	graphics.hide()
	$Panel.show()
	if from_graphics: graphics_button.grab_focus()
	else: %SoundButton.grab_focus()
	MenuAudio.play("back")


func _preview(clip: AudioStream, level: int, gain: float) -> void:
	$Preview.stop()
	if level > 0:
		$Preview.stream = clip
		$Preview.volume_db = linear_to_db(level*.01) + gain
		$Preview.play()
		preview_timer.start(2.0)


func open() -> void:
	MenuAudio.play("open")
	visible = true
	$Panel.show()
	sound.hide()
	graphics.hide()
	_refresh()
	fullscreen_button.grab_focus()


func close() -> void:
	_commit()
	_stop_preview()
	sound.hide()
	graphics.hide()
	MenuAudio.play("back")
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		if sound.visible or graphics.visible: _back_to_options()
		else: close()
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
