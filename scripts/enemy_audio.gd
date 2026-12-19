extends Node
## Audio outlives the unit that emitted it, including kamikaze attacks.
## Use the source viewport's world so previews and the workshop pan correctly.
const BANK = preload("res://art/audio/enemy.res")
const IMPACTS = preload("res://art/audio/impacts.res")
const BUS := &"Enemy SFX"
enum Lane { ATTACK, SPECIAL, BOSS, CONTACT }
const LIMITS := [10, 6, 5, 8]
const LEVELS := [-6.5, -4.5, -2.0, -8.0]
var pools := [[], [], [], []]
var cursor := [0, 0, 0, 0]
var recent := {}
var variation := RandomNumberGenerator.new()
var silent_simulation := DisplayServer.get_name() == "headless"


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		var idx := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(idx,BUS)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -6.5
		AudioServer.add_bus_effect(idx,limiter)
	get_tree().scene_changed.connect(clear)


func clear() -> void:
	for pool in pools:
		for speaker in pool:
			if is_instance_valid(speaker):
				speaker.stop()
	recent.clear()


func play(source: Node2D, id: String, lane := Lane.SPECIAL, gap := .065, pitch := 1.0) -> void:
	at(source,source.global_position,id,lane,gap,pitch)


func at(source: Node2D, point: Vector2, id: String, lane := Lane.SPECIAL, gap := .065, pitch := 1.0) -> void:
	var clips: Dictionary = preload("res://art/audio/player.res").clips if id.begins_with("echo/") else BANK.clips
	if lane==Lane.CONTACT: clips = IMPACTS.clips
	var clip := id.trim_prefix("echo/")
	if not clips.has(clip):
		push_warning("Missing enemy sound: " + id)
		return
	if silent_simulation or Settings.enemy_volume == 0 or not source.is_inside_tree():
		return
	var viewport := source.get_viewport()
	var camera := viewport.get_camera_2d()
	var reach := 2400.0 if lane != Lane.BOSS else 3600.0
	if camera and camera.get_screen_center_position().distance_squared_to(point) > reach * reach:
		return
	# Prevent coincident bursts from stacking identical transients.
	var now := Engine.get_physics_frames()
	if recent.has(id) and now - recent[id] < Engine.physics_ticks_per_second * gap:
		return
	recent[id] = now
	var pool: Array = pools[lane]
	var index: int = cursor[lane]
	if index == pool.size():
		pool.append(null)
	var speaker: AudioStreamPlayer2D = pool[index] if is_instance_valid(pool[index]) else null
	if not is_instance_valid(speaker) or speaker.get_viewport() != viewport:
		if is_instance_valid(speaker):
			speaker.queue_free()
		speaker = AudioStreamPlayer2D.new()
		speaker.bus = BUS
		speaker.panning_strength = .78
		speaker.process_mode = Node.PROCESS_MODE_PAUSABLE
		viewport.add_child(speaker)
		pool[index] = speaker
	cursor[lane] = (index+1) % LIMITS[lane]
	speaker.stop()
	speaker.global_position = point
	speaker.max_distance = reach
	speaker.stream = clips[clip]
	speaker.volume_db = LEVELS[lane] + linear_to_db(Settings.enemy_volume*.01)
	speaker.pitch_scale = pitch * (1.0 if lane == Lane.BOSS else variation.randf_range(.96,1.04))
	speaker.play()
