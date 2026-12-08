extends Control
## The main menu. The background is the looping rain video (as an image sequence); the
## words START GAME / OPTIONS / QUIT are part of that video, so this script puts invisible
## click areas on top of them and draws a glowing highlight around the selected one.
##
## Mouse: hover + click.  Keyboard: W/S or arrow keys, Enter/Space to choose.

const GAME_SCENE := "res://scenes/levels/cell_run.tscn"   # a run on a map built from cells (the Alley: scenes/levels/alley.tscn)
const FRAMES_PATH := "res://art/ui/menu_bg/menu_%03d.jpg"
const FPS := 24.0

# Where each word sits on the 1920x1080 screen (measured from the video).
const ITEMS := [
	{"name": "start", "rect": Rect2(752, 818, 412, 61), "baked_box": true},
	{"name": "options", "rect": Rect2(870, 898, 184, 28), "baked_box": false},
	{"name": "quit", "rect": Rect2(909, 954, 104, 29), "baked_box": false},
]

var frames: Array[Texture2D] = []
var frame_time := 0.0
var selected := 0
var busy := false              # true while fading out, so clicks are ignored

@onready var background: TextureRect = $Background
@onready var highlight: Control = $Highlight
@onready var fade: ColorRect = $Fade
@onready var options_panel: Control = $OptionsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Load every frame of the background loop (stops at the first missing number).
	var i := 0
	while ResourceLoader.exists(FRAMES_PATH % i):
		frames.append(load(FRAMES_PATH % i))
		i += 1
	if not frames.is_empty():
		background.texture = frames[0]
	options_panel.visible = false
	options_panel.closed.connect(func(): busy = false)
	# Fade in from black.
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.8)


func _process(delta: float) -> void:
	if frames.size() > 1:
		frame_time += delta
		background.texture = frames[int(frame_time * FPS) % frames.size()]
	highlight.selected_rect = ITEMS[selected].rect
	highlight.baked_box = ITEMS[selected].baked_box
	highlight.visible = not options_panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event is InputEventMouseMotion:
		var hit := item_at(event.position)
		if hit != -1:
			selected = hit
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := item_at(event.position)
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
		if ITEMS[i].rect.grow_individual(30, 8, 30, 8).has_point(point):
			return i
	return -1


func choose(item: String) -> void:
	match item:
		"start":
			busy = true
			var tween := create_tween()
			tween.tween_property(fade, "color:a", 1.0, 0.5)
			tween.tween_callback(Run.new_run)    # always a fresh run: round 1, new loadout
			tween.tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))
		"options":
			busy = true
			options_panel.open()
		"quit":
			busy = true
			var tween := create_tween()
			tween.tween_property(fade, "color:a", 1.0, 0.3)
			tween.tween_callback(func(): get_tree().quit())
