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
	var contacts: Dictionary = audio.IMPACTS.clips
	assert(contacts.size()==21)
	for clip in clips.values()+contacts.values():
		var data = clip.data
		assert(data.size() > 512 and not hashes.has(hash(data)))
		hashes[hash(data)] = true
	var bosses = load("res://scripts/run/arena_boss.gd")
	# Arcade and encore attacks map moves to shared boss sounds.
	var arcade = load("res://scripts/run/arcade_attacks.gd")
	var encore = load("res://scripts/run/encore_fight.gd")
	for boss in bosses.ROTATIONS:
		for move in bosses.ROTATIONS[boss]:
			var cue: String = boss+"_"+move
			if boss in bosses.ENCOUNTERS:
				cue = encore.MOVES[move][3]
			elif boss in ["pinch","madame_static"]:
				cue = arcade.MOVES[move][4]
			assert(clips.has(cue),cue)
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
	for id in contacts: audio.play(source,id,audio.Lane.CONTACT,0.)
	assert(audio.pools[audio.Lane.CONTACT].size() == audio.LIMITS[audio.Lane.CONTACT])
	source.queue_free()
	await create_timer(.42).timeout
	var peak := 0.
	for pair in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,absf(pair.x))
	print(scenes.size()," enemies, ",clips.size()," cues and ",contacts.size()," impacts, peak ",peak)
	assert(peak > .1 and peak < .52)
	audio.clear()
	await create_timer(.45).timeout
	meter.clear_buffer()
	# Event vehicles are created outside ENEMY_SCENES. Trigger the same
	# inherited burst that previously requested a missing clip in combat.
	var gridlock = load("res://scenes/characters/event_vehicle.tscn").instantiate()
	gridlock.configure(false,Vector2.ZERO)
	gridlock.position = root.get_visible_rect().size*.5
	root.add_child(gridlock)
	gridlock.set_physics_process(false)
	var target := Node2D.new()
	target.position = gridlock.position+Vector2(160,0)
	root.add_child(target)
	gridlock.player = target
	gridlock._burst_left = 1
	gridlock._burst_timer = 0.
	gridlock._update_light_buffs(.016)
	assert(gridlock._burst_left==0 and audio.recent.has(gridlock._shot_sound()),"Missing Gridlock burst")
	await create_timer(.28).timeout
	peak = 0.
	for pair in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,maxf(absf(pair.x),absf(pair.y)))
	print("Gridlock burst peak ",peak)
	assert(peak>.01 and peak<.52,"Silent or clipped Gridlock burst")
	audio.clear()
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	quit()
