extends CanvasLayer
signal chosen(place: Dictionary)
var destinations := []
var index := 0
var panel := Control.new()


func _ready():
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.draw.connect(_draw_map)


func _input(event: InputEvent):
	if not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	match event.physical_keycode:
		KEY_LEFT,KEY_A,KEY_UP,KEY_W:
			index = posmod(index-1,destinations.size())
		KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S:
			index = (index+1)%destinations.size()
		KEY_ESCAPE,KEY_V,KEY_ENTER,KEY_KP_ENTER:
			get_tree().paused = false
			if event.physical_keycode!=KEY_ESCAPE:
				chosen.emit(destinations[index])
			queue_free()
	panel.queue_redraw()


func line(text: String, y: int, size: int, tint: Color):
	panel.draw_string(ThemeDB.fallback_font,panel.size*.5+Vector2(-350,y),text,HORIZONTAL_ALIGNMENT_CENTER,700,size,tint)


func _draw_map():
	var gold := Color("ffdf67")
	var center := panel.size*.5
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color("060716",.74))
	var card := Rect2(center-Vector2(350,166),Vector2(700,332))
	panel.draw_rect(card,Color("16152a"))
	panel.draw_rect(card,gold,false,2.)
	line("PINK NEON    /    SUBWAY",-108,21,gold)
	var stop: Dictionary = destinations[index]
	line("STATION  M%02d" % stop.id,-35,43,Color.WHITE)
	var grid := Vector2i(((preload("res://scripts/map/cell_builder.gd").tile_of(stop.pos)+Vector2(.5,.5))/7.).floor())
	line("BLOCK  %d, %d      /      LEVEL  %d" % [grid.x,grid.y,roundi(stop.lift/54.)],7,19,Color("bfbedc"))
	panel.draw_line(center+Vector2(-280,54),center+Vector2(280,54),Color("635a79"),4,true)
	for i in destinations.size():
		var x := 0. if destinations.size()==1 else lerpf(-280,280,float(i)/(destinations.size()-1))
		panel.draw_circle(center+Vector2(x,54),10 if i==index else 6,gold if i==index else Color("817a96"))
	line("A / D   Select       V   Travel       Esc   Cancel",124,19,Color.WHITE)
