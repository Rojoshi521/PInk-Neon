extends Control
## Optional menu choice. The run copies it only when Start Game is confirmed.
const Metro = preload("res://scripts/metro_ui.gd")
var selected := ""
var buttons := {}


func _ready() -> void:
	size = Vector2(478,284)
	Metro.panel(self,13)
	_add_option("",Rect2(316,10,148,40))
	var i := 0
	for hue in Run.Synergies.SYNERGIES:
		_add_option(hue,Rect2(14+(i%2)*229,60+(i/2)*57,221,51))
		i += 1


func _add_option(hue: String, bounds: Rect2) -> void:
	var b := Button.new()
	b.position = bounds.position
	b.size = bounds.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.flat = true
	b.accessibility_name = hue.capitalize()+" chip focus" if hue else "No chip focus"
	b.pressed.connect(select.bind(hue))
	b.draw.connect(_draw_option.bind(b,hue))
	MenuAudio.watch(b)
	buttons[hue] = b
	add_child(b)


func cycle() -> void:
	var choices := buttons.keys()
	select(choices[(choices.find(selected)+1)%choices.size()])


func select(hue: String, sound := true) -> void:
	selected = hue
	if sound: MenuAudio.play("inspect")
	for b in buttons.values(): b.queue_redraw()
	queue_redraw()


func _draw_option(b: Button,hue: String) -> void:
	var col := Run.ChipDB.ink(hue) if hue else Metro.WHITE
	var active := selected==hue
	var ink := Metro.INK if active else col
	var frame := Rect2(Vector2.ZERO,b.size)
	b.draw_rect(frame,col if active else Metro.GLASS)
	b.draw_rect(frame,Metro.WHITE if b.is_hovered() else Color(col,.48),false,3 if b.is_hovered() else 1)
	if hue:
		Metro.stop(b,Vector2(20,25),col,10)
		b.draw_string(Metro.font(),Vector2(42,22),hue.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,175,18,ink)
		var group: String = Run.ChipDB.GROUP_NAMES[hue]
		b.draw_string(ThemeDB.fallback_font,Vector2(42,42),group.capitalize(),HORIZONTAL_ALIGNMENT_LEFT,175,15,Metro.INK if active else Metro.WHITE)
	else:
		b.draw_string(Metro.font(),Vector2(0,26),"NO FOCUS",HORIZONTAL_ALIGNMENT_CENTER,b.size.x,16,ink)


func _draw() -> void:
	draw_string(Metro.font(),Vector2(16,38),"[C] CHIP FOCUS",HORIZONTAL_ALIGNMENT_LEFT,297,22,Metro.PINK)
	var msg := "Pick a color to see it more often this run."
	if selected:
		msg = "%s chips get %dx draw weight this run." % [selected.capitalize(),Run.FOCUS_WEIGHT]
	draw_string(ThemeDB.fallback_font,Vector2(0,249),msg,HORIZONTAL_ALIGNMENT_CENTER,size.x,19,Metro.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(0,273),"Gold and corrupted odds stay the same.",HORIZONTAL_ALIGNMENT_CENTER,size.x,16,Color("cdb4d4"))
