extends SceneTree
## Run after node tools/run_music.js --flow.
func _initialize():
	var bank := preload("res://scripts/player_audio_bank.gd").new()
	for id in ["rank","activate","flow","steel","circuit"]:
		var sample := AudioStreamWAV.load_from_file("res://tests/results/score/"+id+".wav",{"compress/mode":2})
		if not sample:
			quit(1)
			return
		if id not in ["rank","activate"]:
			sample.loop_begin = 0
			sample.loop_end = roundi(sample.get_length()*sample.mix_rate)
			sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		bank.clips[id] = sample
	quit(ResourceSaver.save(bank,"res://art/audio/neon_flow.res"))
