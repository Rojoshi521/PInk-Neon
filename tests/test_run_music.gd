extends SceneTree
## --headless --audio-driver Dummy without --fixed-fps
func _initialize():
	call_deferred("_run")


func _run():
	var run = root.get_node("Run")
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.run_volume = 100
	settings.boss_volume = 100
	var music = load("res://scripts/run/run_music.gd").new()
	music.silent_simulation = false
	root.add_child(music)
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 4.
	AudioServer.add_bus_effect(0,meter)
	music.fight()
	for i in 5:
		run.combat_seconds = music.Clock.STAGES[i][0]
		await create_timer(.34).timeout
		assert(music.stage == i)
		var time: float = music.layers[0].get_playback_position()
		for j in 5:
			var v = music.layers[j]
			assert(absf(v.get_playback_position()-time) < .04)
			assert((v.volume_db > -30) == (j <= i))
	_check(meter,"layers")
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	p.flow.drive = 8.
	await create_timer(.4).timeout
	assert(music.drive.playing and music.drive.volume_db > -20)
	p.flow.drive = 0.
	await create_timer(1.3).timeout
	assert(not music.drive.playing)
	for id in ["rampage","prism","rgb01"]:
		music.fight(id)
		p.flow.drive = 8.
		await create_timer(.68).timeout
		assert(music.drive.playing and is_equal_approx(music.drive.pitch_scale,{"rampage":1.,"prism":138./144.,"rgb01":168./144.}[id]))
		p.flow.drive = 0.
		assert(music.boss.stream == music.bank.clips[id])
		assert(music.layers[0].volume_db < -43)
		music.boss.seek(music.boss.stream.get_length()-.22)
		await create_timer(.49).timeout
		assert(music.boss.playing and music.boss.get_playback_position() < 1.)
		_check(meter,id)
		music.impact_cut()
		assert(music.boss.volume_db<=-79. and music.drive.volume_db<=-79.)
		await create_timer(.17).timeout
		assert(music.boss.volume_db<=-79.)
		await create_timer(.56).timeout
		assert(music.boss.volume_db> -30. and music.boss.playing)
		music.clear()
		await create_timer(1.24).timeout
		assert(not music.boss.playing)
		meter.clear_buffer()
	music.fight()
	await create_timer(.77).timeout
	paused = true
	await create_timer(.65).timeout
	assert(music.layers[0].volume_db < -16)
	paused = false
	music.clear(true)
	await create_timer(1.8).timeout
	assert(music.layers[0].volume_db < -50)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	music.queue_free()
	p.queue_free()
	await create_timer(.4).timeout
	print("Score OK")
	quit()


func _check(meter: AudioEffectCapture, label: String):
	var peak := 0.
	for frame in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	print(label," peak ",peak)
	assert(peak > .06 and peak < .8)

