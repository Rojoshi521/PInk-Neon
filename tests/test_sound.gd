extends SceneTree

func _initialize():
	call_deferred("_run")


func _key(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


func _click(control: Control, at: Vector2):
	var event := InputEventMouseButton.new()
	event.position = control.get_global_transform_with_canvas()*at
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


func _snap(id: String):
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/sound_"+id+".png")


func drag(slider: HSlider, target: int):
	var start := Vector2(16+slider.ratio*(slider.size.x-32),slider.size.y*.5)
	var end := Vector2(16+target*.01*(slider.size.x-32),start.y)
	var transform := slider.get_global_transform_with_canvas()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = transform*start
	click.pressed = true
	root.push_input(click,true)
	for step in 5:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = transform*start.lerp(end,(step+1)*.2)
		motion.relative = transform.basis_xform((end-start)*.2)
		root.push_input(motion,true)
	click = click.duplicate()
	click.position = transform*end
	click.pressed = false
	root.push_input(click,true)

func _run():
	var prefs = root.get_node("Settings")
	var file := "res://tests/results/mix_test.cfg"
	var old := ConfigFile.new()
	old.set_value("audio","menu_music",false)
	old.set_value("audio","run_volume",37)
	old.set_value("audio","city_volume",0)
	assert(old.save(file)==OK)
	prefs.load_settings(file)
	assert(prefs.boss_volume==37 and prefs.music_volume==0 and prefs.master_volume==100 and prefs.city_volume==0)
	prefs.loading = true
	prefs.music_volume = 79
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 55: await process_frame
	menu.choose("options")
	await process_frame
	var panel = menu.options_panel
	await _snap("options")
	var button = panel.get_node("%SoundButton")
	_click(button,button.size*.5)
	for i in 4: await process_frame
	assert(panel.sound.visible and panel.sliders.size()==8)
	assert(panel.sound.get_rect().end.y<=1080)
	var expected := {}
	var values := [83,64,72,90,41,79,58,33]
	for key in panel.MIX:
		var slider = panel.sliders[key]
		_click(slider,slider.size*.5)
		assert(prefs.get(key)==50,key)
		drag(slider,0)
		assert(prefs.get(key)==0,key)
		if key=="master_volume": assert(AudioServer.is_bus_mute(0))
		if key=="music_volume": assert(not menu.music.playing)
		drag(slider,100)
		assert(prefs.get(key)==100,key)
		if key=="master_volume": assert(not AudioServer.is_bus_mute(0))
		if key=="music_volume": assert(menu.music.playing)
		var target = values[expected.size()]
		drag(slider,target)
		assert(prefs.get(key)==target and panel.levels[key].text==str(target)+"%",key)
		expected[key] = target
		await process_frame
	await _snap("mix")
	_key(KEY_ESCAPE)
	assert(panel.visible and not panel.sound.visible and menu.busy)
	_key(KEY_ESCAPE)
	assert(not panel.visible and not menu.busy)
	prefs.loading = false
	prefs.save(file)
	prefs.loading = true
	for key in expected: prefs.set(key,0)
	prefs.load_settings(file)
	for key in expected: assert(prefs.get(key)==expected[key])
	menu.queue_free()
	await create_timer(1.1).timeout
	print("Sound menu, drag, mute, back, old settings and persistence OK")
	quit()
