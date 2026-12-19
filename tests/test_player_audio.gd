extends SceneTree
## Real-time mix check. Run --headless --audio-driver Dummy without --fixed-fps.
const Aug = preload("res://scripts/run/augment_db.gd")
const Eq = preload("res://scripts/run/equipment_db.gd")

func _initialize():
	call_deferred("_run")

func _run():
	var run = root.get_node("Run")
	var prefs = root.get_node("Settings")
	prefs.loading = true # Keep the user's saved volume intact.
	prefs.player_volume = 100
	var sound = load("res://scripts/player_audio.gd").new()
	sound.silent_simulation = false
	root.add_child(sound)
	var clips: Dictionary = sound.BANK.clips
	for rank in range(1,7):
		sound.flow_rank(rank)
		var voice = sound.pools[sound.Lane.TRAIT][(rank-1)%4]
		assert(voice.stream==sound.FLOW.clips["activate" if rank==6 else "rank"])
		await create_timer(.06).timeout
	var hashes := {}
	for id in clips:
		var data = clips[id].data
		assert(data.size() > 512 and not hashes.has(hash(data)),id)
		hashes[hash(data)] = true
	for profile in Aug.AUGMENTS + Eq.EQUIPMENT:
		assert(clips.has(profile.id),profile.id)
	for hero in run.CHARACTERS:
		assert(clips.has("dash_"+hero))
		for passive in run.CHARACTERS[hero].passives:
			assert(clips.has(passive),passive)
		for weapon in run.CHARACTERS[hero].weapons:
			assert(clips.has(weapon if hero == "protagonist" else hero))
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 3.0
	var bus := AudioServer.get_bus_index(sound.BUS)
	AudioServer.add_bus_effect(bus,meter)
	for i in 12:
		sound.attack("volt","rifle",0,.042)
		if i % 3 == 0:
			sound.cast("singularity")
			sound.cue("short_circuit",0)
		await create_timer(.042).timeout
	await create_timer(.25).timeout
	var peak := 0.0
	for pair in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,absf(pair.x))
	print(clips.size()," distinct cues, peak ",peak)
	assert(peak > .1 and peak < 1)
	for lane in sound.pools:
		assert(lane.size() == 4)
	var world := Node2D.new()
	root.add_child(world)
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.sfx.silent_simulation = false
	p.aim_override = p.position + Vector2(900,-110)
	var target = load("res://scenes/characters/guard_h1.tscn").instantiate()
	world.add_child(target)
	target.set_physics_process(false)
	target.shield = 10.
	target.hit(10.,Vector2.ZERO,Vector2.RIGHT,{"player":true,"crit":true})
	target.hit(5.,Vector2.ZERO,Vector2.RIGHT,{"player":true})
	assert(not p.sfx.last_frame.has("critical_hit"))
	for i in 3:
		target.hit(5.,Vector2.ZERO,Vector2.RIGHT,{"player":true,"crit":true})
	var crit_voice = p.sfx.pools[1].filter(func(voice): return voice.stream==clips.critical_hit)
	assert(crit_voice.size()==1 and crit_voice[0].playing,"Simultaneous crits should chime once")
	var crits = world.get_children().filter(func(child): return "critical" in child and child.critical)
	assert(crits.size()==1 and crits[0].amount==15 and crits[0].color==Color("ff389f"),"Merge the three simultaneous critical hits")
	target.free()
	for hero in run.CHARACTERS:
		run.character = hero
		for weapon in run.CHARACTERS[hero].weapons:
			p.weapon_index = p.weapon_slots.find(weapon)
			p.fire(p.weapon_stats[weapon])
			var lane = p.sfx.pools[0]
			var voice = lane[(p.sfx.next_voice[0]+3)%4]
			assert(voice.playing and voice.stream == clips[weapon if hero == "protagonist" else hero])
			await create_timer(.08).timeout
	run.augments = ["execution","spectral_pulse"]
	run.equipment = "sentry_turret"
	p.abilities.refresh()
	p.abilities.use(0)
	assert(p.sfx.pools[2].is_empty(),"No target should be silent")
	p.abilities.use(1)
	p.abilities.use_equipment()
	assert(p.sfx.pools[2][0].stream == clips.spectral_pulse)
	assert(p.sfx.pools[2][1].stream == clips.sentry_turret)
	world.queue_free()
	prefs.player_volume = 0
	var before = sound.next_voice.duplicate()
	sound.cast("blink")
	sound.cue("critical_hit")
	assert(before == sound.next_voice)
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	prefs.menu_music = false
	root.add_child(menu)
	menu.choose("options")
	menu.options_panel.open_sound()
	var slider = menu.options_panel.sliders.player_volume
	for expected in [13,52,75,100,0]:
		slider.value = expected
		assert(prefs.player_volume == expected)
		assert(menu.options_panel.levels.player_volume.text==str(expected)+"%")
	menu.queue_free()
	sound.queue_free()
	await create_timer(.4).timeout
	print("Player mix OK")
	quit()
