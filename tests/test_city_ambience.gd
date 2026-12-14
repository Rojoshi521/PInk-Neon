extends SceneTree
## Real-time capture with --headless --audio-driver Dummy, no --fixed-fps.
class Director extends Node:
	var music = load("res://scripts/run/run_music.gd").new()

func _initialize():
	call_deferred("_run")


func _run():
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.run_volume = 0
	settings.city_volume = 100
	var director := Director.new()
	root.add_child(director)
	director.add_child(director.music)
	director.music.fight()
	var city = load("res://scripts/run/city_ambience.gd").new()
	city.silent_simulation = false
	director.add_child(city)
	for id in city.FLYBYS+city.DISTANT:
		var clip = city.bank.clips[id]
		assert(clip.stereo and clip.loop_mode == AudioStreamWAV.LOOP_DISABLED,id)
	assert(city.bed.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	city.bed.seek(city.bed.stream.get_length()-.25)
	city.fly_in = .4
	city.distant_in = 10.
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 3.
	AudioServer.add_bus_effect(0,meter)
	await create_timer(1.55).timeout
	assert(city.bed.playing and city.bed.get_playback_position() < 2.)
	assert(city.overhead.playing and city.last_flyby in city.FLYBYS)
	var peak := 0.
	var side := 0.
	for frame in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
		side = maxf(side,absf(frame.x-frame.y))
	assert(peak > .025 and peak < .5 and side > .015)
	city.distant_in = 0.
	paused = true
	await create_timer(.75).timeout
	assert(city.level < .32 and not city.skyline.playing)
	paused = false
	director.music.fight("rampage")
	await create_timer(.25).timeout
	assert(city.level < .32 and not city.skyline.playing)
	director.music.clear()
	await create_timer(.3).timeout
	assert(city.skyline.playing and city.last_distant in city.DISTANT)
	director.music.clear(true)
	await create_timer(1.4).timeout
	assert(city.level < .01)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	director.queue_free()
	await create_timer(.45).timeout
	print("Ambience OK, peak ",peak,", stereo difference ",side)
	quit()
