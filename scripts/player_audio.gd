extends Node
## Local, non-positional feedback. Separate pools keep fast attacks from
## interrupting a cast or masking the start of a passive cue.
const BANK = preload("res://art/audio/player.res")
const FLOW = preload("res://art/audio/neon_flow.res")
const LIMITS := [4, 4, 4]
enum Lane { ATTACK, TRAIT, CAST }
const BUS := &"Player SFX"
# Headless balance runs have no listener. The mix test explicitly enables audio.
var silent_simulation := DisplayServer.get_name() == "headless"
var pools := [[], [], []]
var next_voice := [0, 0, 0]
var last_frame := {}
var variation := RandomNumberGenerator.new()


func _ready() -> void:
	if not silent_simulation and AudioServer.get_bus_index(BUS) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(idx,BUS)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.5
		AudioServer.add_bus_effect(idx,limiter)


func attack(hero: String, weapon: String, heat: int, interval: float) -> void:
	var id := weapon if hero == "protagonist" else hero
	var pitch := 1.0 + heat * .021 if hero == "hotwire" else 1.0
	# Reduce accumulated tails at augmented fire rates.
	var gain := -3.0 + minf(0.0, linear_to_db(sqrt(maxf(.14,interval*8))))
	_play(id, Lane.ATTACK, gain, pitch * variation.randf_range(.963,1.037))


func cue(id: String, gap := .18, pitch := 1.0) -> void:
	# Simultaneous kills, chained marks and swarms can trigger on the same tick.
	var now := Engine.get_physics_frames()
	if last_frame.has(id) and now - last_frame[id] < gap * Engine.physics_ticks_per_second:
		return
	last_frame[id] = now
	_play(id,Lane.TRAIT,-4.5,pitch)


func cast(id: String, repeat := false) -> void:
	_play(id,Lane.CAST,-8.0 if repeat else -2.5,1.09 if repeat else 1.0)


func flow_rank(rank: int):
	var pitch: float = [1.,.75,.89,1.,1.19,1.50,1.][rank]
	_play("activate" if rank==6 else "rank",Lane.TRAIT,-3. if rank==6 else -7.,pitch,FLOW)


func _play(id: String, lane: Lane, gain: float, pitch: float, bank := BANK) -> void:
	if silent_simulation or Settings.player_volume <= 0 or not is_inside_tree():
		return
	if not bank.clips.has(id):
		push_warning("Missing player cue: " + id)
		return
	var pool: Array = pools[lane]
	var index: int = next_voice[lane]
	if pool.size() <= index:
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		add_child(voice)
		pool.append(voice)
	var speaker: AudioStreamPlayer = pool[index]
	next_voice[lane] = (index+1) % LIMITS[lane]
	speaker.stream = bank.clips[id]
	speaker.pitch_scale = pitch
	speaker.volume_db = gain + linear_to_db(Settings.player_volume / 100.0)
	speaker.play()
