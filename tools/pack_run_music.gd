extends SceneTree
## Run after node tools/run_music.js. Pack stereo loops as QOA in one native resource.
func _initialize() -> void:
	var bank := preload("res://scripts/player_audio_bank.gd").new()
	for id in ["stage0","stage1","stage2","stage3","stage4","rampage","prism","rgb01"]:
		var song := AudioStreamWAV.load_from_file("res://tests/results/score/"+id+".wav",{"compress/mode":2})
		if not song or not song.stereo or song.format != AudioStreamWAV.FORMAT_QOA:
			quit(1)
			return
		song.loop_begin = 0
		song.loop_end = roundi(song.get_length()*song.mix_rate)
		song.loop_mode = AudioStreamWAV.LOOP_FORWARD
		print(id," ",song.loop_end," frames")
		bank.clips[id] = song
	quit(ResourceSaver.save(bank,"res://art/audio/run_music.res"))
