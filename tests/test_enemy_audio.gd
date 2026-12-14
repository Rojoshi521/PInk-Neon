extends SceneTree
## Run --headless --audio-driver Dummy without --fixed-fps.
func _initialize():
	call_deferred("_run")

func _run():
	var audio = root.get_node("EnemyAudio")
	var prefs = root.get_node("Settings")
	prefs.loading = true
	prefs.enemy_volume = 100
	var clips: Dictionary = audio.BANK.clips
	var hashes := {}
	for id in clips:
		var data = clips[id].data
		assert(data.size() > 512 and not hashes.has(hash(data)),id)
		hashes[hash(data)] = true
	var bosses = load("res://scripts/run/arena_boss.gd")
	for boss in bosses.ROTATIONS:
		for move in bosses.ROTATIONS[boss]:
			assert(clips.has(boss+"_"+move),move)
	for beat in bosses.BEATS.values():
		assert(clips.has(beat[0]),beat[0])
	var scenes = load("res://scripts/run/cell_director.gd").ENEMY_SCENES
	for key in scenes:
		var unit = load(scenes[key]).instantiate()
		root.add_child(unit)
		if key in ["h1","h2","hacker","mercenary","contractor","billionaire","ruffian","shinobi","gearhead","surge","cat","pigeon","overseer","mirror","lamplighter","rusher"]:
			assert(clips.has(unit._shot_sound()),key)
		unit.free()
	var source := Node2D.new()
	root.add_child(source)
	source.position = root.get_visible_rect().size*.5
	root.audio_listener_enable_2d = true
	audio.silent_simulation = false
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 2.
	var bus := AudioServer.get_bus_index(audio.BUS)
	AudioServer.add_bus_effect(bus,meter)
	prefs.enemy_volume = 0
	audio.play(source,"h1",0)
	assert(audio.pools[0].is_empty())
	prefs.enemy_volume = 100
	audio.play(source,"h1",0)
	audio.play(source,"h1",0)
	assert(audio.pools[0].size() == 1)
	for lane in 3:
		for i in 15:
			audio.play(source,clips.keys()[lane*15+i],lane,0.)
		assert(audio.pools[lane].size() == audio.LIMITS[lane])
	source.queue_free()
	await create_timer(.42).timeout
	var peak := 0.
	for pair in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,absf(pair.x))
	print(scenes.size()," enemies, ",clips.size()," distinct cues, peak ",peak)
	assert(peak > .1 and peak < .52)
	audio.clear()
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	await create_timer(.45).timeout
	quit()
