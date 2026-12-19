extends CanvasLayer
## Pause only the current level. Existing pickers and submenus own Escape first.
const Metro = preload("res://scripts/metro_ui.gd")
const LABELS := ["RESUME","OPTIONS","MECHANICS","MAIN MENU","QUIT"]
var board := Control.new()
var buttons: Array[Button] = []
var page: Control
var selected := 0
var leaving := false


static func open(level: Node) -> void:
	if level.get_tree().paused or level.has_node("PauseMenu"): return
	var player := level.get_node_or_null("Player")
	if player and player.get("dead")==true: return
	level.get_viewport().set_input_as_handled()
	level.add_child(new())


func _ready():
	name = "PauseMenu"
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	MenuAudio.play("open")
	var cover := ColorRect.new()
	cover.color = Color("080516bc")
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(board)
	board.size = Vector2(560,690)
	board.draw.connect(_draw_board)
	cover.resized.connect(_resize)
	_resize()
	for i in LABELS.size():
		var b := Button.new()
		b.name = LABELS[i].to_pascal_case()
		b.text = LABELS[i]
		board.add_child(b)
		b.position = Vector2(72,151+i*88)
		b.size = Vector2(416,73)
		Metro.button(b,i,28)
		MenuAudio.watch(b)
		b.pressed.connect(_choose.bind(i))
		buttons.append(b)
	buttons[0].grab_focus()


func _resize():
	var size := get_viewport().get_visible_rect().size
	board.position = (size-board.size)*.5
	if page: page.position = (size-Vector2(1920,1080))*.5


func _draw_board():
	Metro.frame(board,Rect2(Vector2.ZERO,board.size),25)
	var title := "ROUND %02d" % Run.round_num if get_parent().has_node("CellDirector") else "TRAINING"
	board.draw_string(Metro.font(),Vector2(0,70),"PINK NEON   /   "+title,HORIZONTAL_ALIGNMENT_CENTER,560,20,Metro.PINK)
	board.draw_string(Metro.font(),Vector2(0,123),"PAUSED",HORIZONTAL_ALIGNMENT_CENTER,560,48,Metro.WHITE)
	board.draw_string(Metro.font(),Vector2(0,633),"[ESC]  RESUME",HORIZONTAL_ALIGNMENT_CENTER,560,19,Metro.ROUTE[1])


func _choose(i: int):
	if page or leaving: return
	selected = i
	match LABELS[i]:
		"RESUME": _resume()
		"OPTIONS":
			_show_page(preload("res://scenes/options_panel.tscn").instantiate())
			page.open()
		"MECHANICS":
			MenuAudio.play("open")
			var guide := preload("res://scripts/run/mechanics_guide.gd").new()
			guide.live = true
			guide.from_pause = true
			_show_page(guide)
		"MAIN MENU":
			leaving = true
			MenuAudio.play("back")
			Engine.time_scale = 1.
			if get_parent().has_node("CellDirector") and not Run.training.active:
				Run.archives.finish(get_parent().get_node("CellDirector"),"Abandoned")
				Run.training.remember_run()
				Run.new_run()
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		"QUIT":
			leaving = true
			if get_parent().has_node("CellDirector") and not Run.training.active:
				Run.archives.finish(get_parent().get_node("CellDirector"),"Abandoned")
			get_tree().quit()


func _show_page(control: Control):
	board.hide()
	page = control
	page.closed.connect(_back)
	add_child(page)
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.size = Vector2(1920,1080)
	_resize()


func _back():
	page.queue_free()
	page = null
	board.show()
	buttons[selected].grab_focus()


func _unhandled_input(event: InputEvent):
	if not page and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_resume()


func _resume():
	if leaving: return
	leaving = true
	MenuAudio.play("back")
	hide()
	get_tree().paused = false
	queue_free()


func _exit_tree():
	if not leaving: get_tree().paused = false
