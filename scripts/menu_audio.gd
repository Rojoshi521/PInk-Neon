extends Node
## Non-spatial feedback survives paused menus and scene transitions.
const BANK = preload("res://art/audio/ui.res")
var silent_simulation := DisplayServer.get_name() == "headless"
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
var next_hover := 0
var next_cue := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)


func watch(button: BaseButton) -> void:
	button.mouse_entered.connect(hover)
	button.focus_entered.connect(hover)


func hover() -> void:
	if Time.get_ticks_msec() >= next_hover:
		play("hover")


func play(id: String, pitch := 1.0) -> void:
	if not BANK.clips.has(id):
		push_warning("Unknown menu sound: "+id)
		return
	if silent_simulation or Settings.menu_volume == 0:
		return
	var now := Time.get_ticks_msec()
	if now < next_cue.get(id,0):
		return
	next_cue[id] = now + 34
	next_hover = now + (60 if id == "hover" else 115)
	# Reserve the first voice for navigation so rapid browsing never cuts a reward short.
	var voice := voices[0] if id == "hover" else voices[1+cursor]
	if id != "hover":
		cursor = (cursor+1) % (voices.size()-1)
	voice.stop()
	voice.stream = BANK.clips[id]
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(Settings.menu_volume*.01)-8.
	voice.play()


func after(id: String, delay: float) -> void:
	if not silent_simulation and Settings.menu_volume > 0:
		get_tree().create_timer(delay,true,false,true).timeout.connect(play.bind(id))


func chips(ids: Array, delay := 0.) -> void:
	if silent_simulation:
		return
	for id in ids:
		var sound: String = "chip_"+Run.ChipDB.get_chip(id).color
		if delay > 0:
			after(sound,delay)
		else:
			play(sound)
		delay += .18


func preview_volume() -> void:
	for voice in voices:
		voice.stop()
	play("open")
