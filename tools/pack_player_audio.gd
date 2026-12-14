extends SceneTree
## Run after node tools/player_audio.js, enemy_audio.js with -- enemy or ui_audio.js with -- ui.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var family := args[0] if not args.is_empty() and args[0] in ["enemy","ui"] else "player"
	var source := "res://tests/results/%s_audio/" % family
	var bank := preload("res://scripts/player_audio_bank.gd").new()
	for file in DirAccess.get_files_at(source):
		if not file.ends_with(".wav"):
			continue
		var sound := AudioStreamWAV.load_from_file(source + file)
		if sound == null or sound.get_length() <= 0:
			push_error(file)
			quit(1)
			return
		bank.clips[file.get_basename()] = sound
	print("Packed ",bank.clips.size()," ",family," sounds")
	if bank.clips.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://art/audio")
	quit(ResourceSaver.save(bank,"res://art/audio/%s.res" % family,ResourceSaver.FLAG_COMPRESS))
