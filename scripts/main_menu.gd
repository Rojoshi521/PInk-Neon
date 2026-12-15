extends Control

const GAME_SCENE := "res://scenes/levels/cell_run.tscn"   # a run on a map built from cells (the Alley: scenes/levels/alley.tscn)
# Sign rows in the 1920x1080 menu canvas.
const ITEMS := [
	{"name": "start", "rect": Rect2(1424, 384, 460, 74)},
	{"name": "options", "rect": Rect2(1424, 458, 460, 74)},
	{"name": "mechanics", "rect": Rect2(1424, 532, 460, 74)},
	{"name": "quit", "rect": Rect2(1424, 606, 460, 74)},
]
var selected := 0:
	set(value):
		if selected != value:
			MenuAudio.hover()
		selected = value
var busy := false              # true while fading out, so clicks are ignored
var guide: Control
var roster := preload("res://scripts/metro_roster.gd").new()

@onready var train = $Train
@onready var music: AudioStreamPlayer = $Music
@onready var fade: ColorRect = $Fade
@onready var options_panel: Control = $OptionsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	add_child(roster)
	move_child(roster,options_panel.get_index())
	roster.training_button.pressed.connect(choose.bind("training"))
	roster.skill_button.pressed.connect(_skills)
	roster.locker_button.pressed.connect(_locker)
	options_panel.visible = false
	options_panel.closed.connect(func(): busy = false)
	Settings.menu_music_changed.connect(_sync_music)
	_sync_music()
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.8)


func _sync_music() -> void:
	if Settings.menu_music:
		music.volume_db = -8. + linear_to_db(Settings.music_volume*.01)
		if not music.playing: music.play()
	else:
		music.stop()


func _process(_delta: float) -> void:
	train.board.set_shader_parameter("selected", selected)
	train.board.set_shader_parameter("locked", roster.chosen.is_empty())


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if key == KEY_C and roster.chosen:
			roster.focus_panel.cycle()
			return
		if key == KEY_T:
			choose("training")
			return
		if key == KEY_L:
			_locker()
			return
		if key == KEY_P:
			_skills()
			return
		if key >= KEY_1 and key <= KEY_6:
			roster.focus_seat(roster.SEATS[key-KEY_1],true)
			selected = 0
			return
	if event is InputEventMouseMotion:
		var point: Vector2 = get_global_transform().affine_inverse() * event.position
		roster.focus_seat(roster.seat_at(point))
		var hit := item_at(point)
		if hit != -1:
			selected = hit
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_global_transform().affine_inverse() * event.position
		var rider := roster.seat_at(point)
		if rider:
			roster.focus_seat(rider,true)
			selected = 0
			return
		var hit := item_at(point)
		if hit != -1:
			selected = hit
			choose(ITEMS[hit].name)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		selected = (selected + 1) % ITEMS.size()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		selected = (selected - 1 + ITEMS.size()) % ITEMS.size()
	elif event.is_action_pressed("ui_accept"):
		choose(ITEMS[selected].name)


## Which menu item is under this screen point (-1 = none). Click areas are a bit
## bigger than the words so they're easy to hit.
func item_at(point: Vector2) -> int:
	for i in ITEMS.size():
		if ITEMS[i].rect.has_point(point):
			return i
	return -1


func _locker():
	if busy or not roster.chosen:
		MenuAudio.play("denied")
		return
	busy = true
	var locker = preload("res://scripts/run/mastery_locker.gd").new()
	locker.hero = roster.chosen
	locker.closed.connect(func():
		busy = false
		roster.refresh_points()
		MenuAudio.play("back"))
	add_child(locker)

func _skills() -> void:
	if busy or not roster.chosen:
		MenuAudio.play("denied")
		return
	busy = true
	var tree = preload("res://scripts/run/skill_tree.gd").new()
	tree.hero = roster.chosen
	tree.closed.connect(func():
		busy = false
		roster.refresh_points()
		MenuAudio.play("back"))
	add_child(tree)


func choose(item: String) -> void:
	match item:
		"start","training":
			if busy or roster.chosen.is_empty():
				MenuAudio.play("denied")
				return
			MenuAudio.play("start")
			busy = true
			var tween := create_tween()
			tween.tween_property(fade, "color:a", 1.0, 0.5)
			tween.parallel().tween_property(music, "volume_db", -60.0, 0.5)
			tween.tween_callback(music.stop)
			var focus: String = roster.focus_panel.selected if item=="start" else ""
			tween.tween_callback(Run.new_run.bind(roster.chosen,focus))
			var destination := "res://scenes/levels/training.tscn" if item=="training" else GAME_SCENE
			tween.tween_callback(get_tree().change_scene_to_file.bind(destination))
		"options":
			busy = true
			options_panel.open()
		"mechanics":
			MenuAudio.play("open")
			busy = true
			guide = load("res://scripts/run/mechanics_guide.gd").new()
			guide.closed.connect(func():
				MenuAudio.play("back")
				guide.queue_free()
				guide = null
				busy = false)
			add_child(guide)
		"quit":
			MenuAudio.play("back")
			busy = true
			var tween := create_tween()
			tween.tween_property(fade, "color:a", 1.0, 0.3)
			tween.parallel().tween_property(music, "volume_db", -60.0, 0.3)
			tween.tween_callback(music.stop)
			tween.tween_interval(0.1)
			tween.tween_callback(func(): get_tree().quit())
