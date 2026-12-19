extends Node
## Scene-owned so a reload or return to the train also stops the score.
const Clock = preload("res://scripts/run/combat_clock.gd")
const BOSS_GAIN := {"rampage":.82,"prism":1.0,"rgb01":.82,"district":.94}
const BEAT := 60.0 / 144.0
var silent_simulation := DisplayServer.get_name() == "headless"
var bank
var layers: Array[AudioStreamPlayer] = []
var boss: AudioStreamPlayer
var drive: AudioStreamPlayer
const FLOW = preload("res://art/audio/neon_flow.res")
var theme := ""
var stage := 0
var fighting := false
var finished := false
var cut_left := 0.


func impact_cut():
	if silent_simulation or not is_instance_valid(boss): return
	cut_left = .38
	for voice in layers+[drive,boss]: voice.volume_db = -80.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if silent_simulation or (Settings.run_volume == 0 and Settings.boss_volume == 0):
		set_process(false)
		return
	bank = load("res://art/audio/run_music.res")
	# Keep even the quiet layers running. Their phase follows audio time, including
	# during slow motion, chest choices and the boss crossfade.
	for i in Clock.STAGES.size():
		var voice := _voice()
		voice.stream = bank.clips["stage%d" % i]
		layers.append(voice)
	boss = _voice()
	drive = _voice()
	for voice in layers:
		voice.play()


func _voice() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.volume_db = -80
	add_child(voice)
	return voice


func fight(id := "") -> void:
	id = {"pinch":"rampage","madame_static":"prism","sold_out":"rampage","rummage":"rampage",
		"crescendo":"prism","toxolotl":"rgb01"}.get(id,id)
	fighting = true
	theme = id
	if boss and not id.is_empty():
		boss.stop()
		boss.volume_db = -80
		boss.stream = bank.clips[id]
		boss.play()


func district(track: AudioStreamWAV):
	fighting = true
	theme = "district"
	if boss:
		boss.stop()
		boss.volume_db = -80
		boss.stream = track
		boss.play()


func clear(won := false) -> void:
	fighting = false
	finished = won
	theme = ""


func _process(delta: float) -> void:
	if cut_left>0.:
		cut_left -= delta/maxf(.01,Engine.time_scale)
		return
	stage = Clock.stage(int(Run.combat_seconds),Run.round_num)
	var player = get_tree().get_first_node_in_group("player")
	var ended: bool = finished or (player != null and player.dead)
	var mix_level := .36 * .01
	if ended:
		mix_level = 0.
	elif get_tree().paused or not fighting:
		mix_level *= .37
	var base := mix_level*Settings.run_volume if theme.is_empty() else 0.
	for i in layers.size():
		var target := base if i <= stage else 0.
		# Bring new parts forward over a few beats, duck quickly for menus.
		var rise := BEAT * 2. if i > 0 else .36
		_fade(layers[i],target,delta,rise)
	var volume := Settings.run_volume if theme in ["","district"] else Settings.boss_volume
	var active: bool = fighting and not ended and player and player.get("flow") and player.flow.drive>0.
	if active and not drive.playing:
		# Start at the score's current beat. Boss themes have different tempos.
		var track := boss if boss.playing and theme!="" else layers[0]
		drive.pitch_scale = {"prism":138./144.,"rgb01":168./144.}.get(theme,1.)
		drive.stream = FLOW.clips[{"rampage":"steel","rgb01":"circuit"}.get(theme,"flow")]
		drive.play(fposmod(track.get_playback_position()*drive.pitch_scale,drive.stream.get_length()))
	if drive.playing:
		_fade(drive,mix_level*volume*.86 if active else 0.,delta,.075)
		if not active and drive.volume_db<=-76.: drive.stop()
	if boss.playing:
		volume = Settings.run_volume if theme=="district" else Settings.boss_volume
		_fade(boss,mix_level * volume * BOSS_GAIN.get(theme,0.),delta,.12)
		if theme.is_empty() and boss.volume_db <= -76:
			boss.stop()


func _fade(voice: AudioStreamPlayer, target: float, delta: float, rise: float) -> void:
	var level := db_to_linear(voice.volume_db)
	var duration := rise if target > level else (.38 if finished else .14)
	var value := lerpf(level,target,1.-exp(-delta/duration))
	voice.volume_db = linear_to_db(maxf(.0001,value))
