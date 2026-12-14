extends SceneTree
## Real-time check, --headless --audio-driver Dummy without --fixed-fps.
func _initialize():
	call_deferred("_run")


func _run():
	var sound = root.get_node("MenuAudio")
	var prefs = root.get_node("Settings")
	var run = root.get_node("Run")
	prefs.loading = true
	prefs.menu_music = false
	prefs.menu_volume = 100
	sound.silent_simulation = false
	var clips: Dictionary = sound.BANK.clips
	var hashes := {}
	for id in clips:
		var data = clips[id].data
		assert(data.size() > 512 and not hashes.has(hash(data)),id)
		hashes[hash(data)] = true
	for kind in load("res://scripts/run/station_db.gd").ITEMS:
		assert(clips.has("station_"+kind),kind)
	for id in run.CHARACTERS:
		assert(clips.has("hero_"+id),id)
	for color in run.ChipDB.COLORS:
		assert(clips.has("chip_"+color),color)

	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	menu.choose("start")
	assert(sound.next_cue.has("denied") and not menu.busy)
	for hero in run.CHARACTERS:
		menu.roster.focus_seat(hero,true)
		assert(sound.next_cue.has("hero_"+hero))
	menu.choose("options")
	await process_frame
	var panel = menu.options_panel
	assert(panel.get_node("Panel").get_rect().end.y <= 1080)
	var run_music = panel.get_node("%RunButton")
	prefs.run_volume = 100
	run_music.pressed.emit()
	assert(prefs.run_volume == 0 and run_music.text.ends_with("0%"))
	run_music.pressed.emit()
	assert(prefs.run_volume == 25 and run_music.text.ends_with("25%"))
	var city = panel.get_node("%CityButton")
	prefs.city_volume = 100
	city.pressed.emit()
	assert(prefs.city_volume == 0 and not panel.get_node("Preview").playing)
	city.pressed.emit()
	assert(prefs.city_volume == 25 and panel.get_node("Preview").playing)
	var volume = panel.get_node("%MenuButton")
	volume.pressed.emit()
	assert(prefs.menu_volume == 0)
	sound.play("reward")
	assert(not sound.next_cue.has("reward"))
	volume.pressed.emit()
	assert(prefs.menu_volume == 25)
	panel.close()
	menu.queue_free()
	await create_timer(.45).timeout
	prefs.menu_volume = 100
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 2.
	AudioServer.add_bus_effect(0,meter)
	var picker = load("res://scripts/run/chip_picker.gd").new()
	var pair := []
	for color in ["corrupted","green"]:
		for chip in run.ChipDB.CHIPS:
			if chip.color == color and chip.id != "capacitor":
				pair.append(chip.id)
				break
	picker.choices = pair
	picker._reveal = true
	root.add_child(picker)
	assert(paused)
	await create_timer(.25).timeout
	var peak := 0.
	for sample in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,absf(sample.x))
	assert(peak > .05 and peak < .6)
	picker.choose(0)
	assert(not paused and sound.next_cue.has("chip_corrupted"))
	await create_timer(.32).timeout
	assert(sound.next_cue.has("chip_green"))
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	await create_timer(.65).timeout
	print(clips.size()," distinct UI sounds. Paused peak ",peak,". Menu audio OK")
	quit()
