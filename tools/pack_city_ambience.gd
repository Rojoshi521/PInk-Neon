extends SceneTree
## Run after node tools/city_ambience.js. Only the highway bed repeats.
func _initialize() -> void:
	var bank := preload("res://scripts/player_audio_bank.gd").new()
	for id in ["traffic","skimmer","courier","hauler","wail","patrol","horn","skyrail","platform"]:
		var clip := AudioStreamWAV.load_from_file("res://tests/results/city_audio/"+id+".wav",{"compress/mode":2})
		if not clip or not clip.stereo or clip.format != AudioStreamWAV.FORMAT_QOA:
			quit(1)
			return
		if id == "traffic":
			clip.loop_begin = 0
			clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		bank.clips[id] = clip
	quit(ResourceSaver.save(bank,"res://art/audio/city.res"))
