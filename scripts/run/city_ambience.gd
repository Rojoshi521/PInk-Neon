extends Node
## Lives with the run director, independently of the soundtrack's volume.
const FLYBYS := ["skimmer","courier","hauler"]
const DISTANT := ["wail","patrol","horn","skyrail","platform"]
var silent_simulation := DisplayServer.get_name() == "headless"
var rng := RandomNumberGenerator.new()
var bank
var bed: AudioStreamPlayer
var overhead: AudioStreamPlayer
var skyline: AudioStreamPlayer
var fly_in := 0.
var distant_in := 0.
var last_flyby := ""
var last_distant := ""
var level := 0.
var score


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if silent_simulation or Settings.city_volume == 0:
		set_process(false)
		return
	score = get_parent().music
	bank = load("res://art/audio/city.res")
	bed = _voice()
	overhead = _voice()
	skyline = _voice()
	bed.stream = bank.clips.traffic
	bed.play(rng.randf()*bed.stream.get_length())
	fly_in = rng.randf_range(1.8,4.2)
	distant_in = rng.randf_range(5.5,9.5)


func _voice() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.volume_db = -80
	add_child(voice)
	return voice


func _emit(voice: AudioStreamPlayer, options: Array, last: String) -> String:
	var choices := options.duplicate()
	choices.erase(last)
	# Keep consecutive sirens apart and leave gameplay RNG untouched.
	if last in ["wail","patrol"]:
		choices.erase("wail")
		choices.erase("patrol")
	var id: String = choices[rng.randi_range(0,choices.size()-1)]
	voice.stream = bank.clips[id]
	voice.pitch_scale = rng.randf_range(.91,1.07)
	voice.play()
	return id


func _process(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")
	var ended: bool = score.finished or (player != null and player.dead)
	var in_arena: bool = not score.theme.is_empty()
	var target := Settings.city_volume*.01
	if ended or score.theme=="district":
		target = 0.
	elif get_tree().paused or in_arena:
		target *= .24
	elif score.fighting:
		target *= .78
	level = lerpf(level,target,1.-exp(-delta*(3.8 if target < level else 1.5)))
	bed.volume_db = linear_to_db(maxf(.0001,level*.21))
	overhead.volume_db = linear_to_db(maxf(.0001,level*.32))
	skyline.volume_db = linear_to_db(maxf(.0001,level*.175))
	if ended or get_tree().paused or in_arena or target == 0.:
		return
	fly_in -= delta
	distant_in -= delta
	if fly_in <= 0 and not overhead.playing:
		last_flyby = _emit(overhead,FLYBYS,last_flyby)
		fly_in = rng.randf_range(10.,20.)
		distant_in = maxf(distant_in,3.5)
	elif distant_in <= 0 and not skyline.playing:
		last_distant = _emit(skyline,DISTANT,last_distant)
		distant_in = rng.randf_range(14.,26.)
		fly_in = maxf(fly_in,4.)

