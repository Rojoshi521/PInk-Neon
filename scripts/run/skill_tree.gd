extends Control
## A single board shared by the train and paused inventory.
signal closed
const Metro = preload("res://scripts/metro_ui.gd")
const Icons = preload("res://scripts/run/passive_icons.gd")
const BASE := Vector2(1510,926)
const BUY := Rect2(1120,731,325,82)
const RESET := Rect2(63,864,266,46)
const CANCEL := Rect2(392,515,324,66)
const CONFIRM := Rect2(759,515,365,66)
const RESET_ID := 14
const CANCEL_ID := 15
const CONFIRM_ID := 16
const BACK := Rect2(1240,47,205,60)
const DIM := Color("ada3be")
const MINT := Color("69ffca")
var confirming := false
var refunded := 0
var hero := ""
var selected := 0
var page := 0
var hover := -1
var board := Control.new()
var branches: Array
var accent: Color


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	branches = Run.CHARACTERS[hero].passives
	accent = Run.CHARACTERS[hero].accent.lightened(.18)
	board.size = BASE
	board.draw.connect(_paint)
	board.gui_input.connect(_interact)
	board.mouse_exited.connect(func(): _hover(-1))
	add_child(board)
	resized.connect(_fit)
	_fit()
	MenuAudio.play("open")


func _fit() -> void:
	var factor := minf(1.13,minf(size.x/(BASE.x+88),size.y/(BASE.y+88)))
	board.scale = Vector2.ONE*factor
	board.position = (size-BASE*factor)*.5


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("060311eb"))


func _rect(i: int) -> Rect2:
	if i == 0:
		return Rect2(546,211,418,78)
	if i < 3:
		return Rect2(225+700*(i-1),325,360,78)
	if i < 7:
		return Rect2(80+350*(i-3),451,300,82)
	return Rect2(213+700*(i-7),581,384,78)


func _tab(i: int) -> Rect2:
	return Rect2(65+466*i,124,448,58)


func _page(i: int) -> void:
	page = posmod(i,3)
	_select(0)


func _hover(i: int) -> void:
	if hover == i:
		return
	hover = i
	board.mouse_default_cursor_shape = CURSOR_POINTING_HAND if i >= 0 else CURSOR_ARROW
	if i >= 0:
		MenuAudio.hover()
	board.queue_redraw()


func _interact(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var i := -1
	if confirming:
		if CONFIRM.has_point(event.position):
			i = CONFIRM_ID
		elif CANCEL.has_point(event.position):
			i = CANCEL_ID
		_hover(i)
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			board.accept_event()
			if i == CONFIRM_ID or i == CANCEL_ID:
				_finish_reset(i == CONFIRM_ID)
		return
	if RESET.has_point(event.position) and not Run.skills.learned.get(hero,[]).is_empty():
		i = RESET_ID
	for j in 9:
		if _rect(j).has_point(event.position):
			i = j
	for j in 3:
		if _tab(j).has_point(event.position):
			i = 11+j
	if BUY.has_point(event.position):
		i = 9
	if BACK.has_point(event.position):
		i = 10
	_hover(i)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		board.accept_event()
		if i == RESET_ID:
			_request_reset()
		elif i >= 11:
			_page(i-11)
		elif i == 10:
			_close()
		elif i == 9:
			_buy()
		elif i >= 0:
			_select(i)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode if event.keycode else event.physical_keycode
	if confirming:
		if key in [KEY_ESCAPE,KEY_P,KEY_TAB,KEY_N]:
			_finish_reset(false)
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_Y]:
			_finish_reset(true)
	elif key == KEY_R:
		_request_reset()
	elif key in [KEY_ESCAPE,KEY_P,KEY_TAB]:
		_close()
	elif key in [KEY_Q,KEY_E]:
		_page(page+(-1 if key == KEY_Q else 1))
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		_buy()
	elif key >= KEY_1 and key <= KEY_9:
		_select(key-KEY_1)
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var step := 1 if key in [KEY_RIGHT,KEY_DOWN] else -1
		_select(posmod(selected+step,9))
	else:
		return
	get_viewport().set_input_as_handled()


func _request_reset() -> void:
	if Run.skills.learned.get(hero,[]).is_empty():
		MenuAudio.play("denied")
		return
	confirming = true
	_hover(-1)
	MenuAudio.play("open")
	board.queue_redraw()


func _finish_reset(confirm: bool) -> void:
	confirming = false
	_hover(-1)
	if confirm:
		refunded = Run.reset_skills(hero)
		if refunded > 0:
			selected = 0
		MenuAudio.play("reroll" if refunded else "denied")
	else:
		MenuAudio.play("back")
	board.queue_redraw()


func _close() -> void:
	hide()
	queue_free()
	closed.emit()


func _select(i: int) -> void:
	selected = i
	MenuAudio.play("page")
	board.queue_redraw()


func _buy() -> void:
	refunded = 0
	var ok := Run.learn(hero,branches[page],selected)
	MenuAudio.play("upgrade" if ok else "denied")
	board.queue_redraw()


func _text(value: String, x: float, y: float, w: float, px: int, tint: Color, led := true, center := false) -> void:
	var font := Metro.font() if led else ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	while px > 14 and font.get_string_size(value,align,-1,px).x > w:
		px -= 1
	board.draw_string(font,Vector2(x,y),value,align,w,px,tint)


func _wire(a: int, b: int, tint: Color) -> void:
	var start := _rect(a).get_center()
	var end := _rect(b).get_center()
	start.y = _rect(a).end.y
	end.y = _rect(b).position.y
	var mid := (start.y+end.y)*.5
	board.draw_polyline(PackedVector2Array([start,Vector2(start.x,mid),Vector2(end.x,mid),end]),tint,4)
	Metro.stop(board,Vector2(end.x,mid),tint,6)


func _paint() -> void:
	var profile = Run.skills
	var points: int = profile.available(hero)
	var learned: Array = profile.learned.get(hero,[])
	Metro.frame(board,Rect2(Vector2.ZERO,BASE),21)
	_text(Run.CHARACTERS[hero].name.to_upper(),63,87,350,35,accent)
	_text("PASSIVE TREE",425,86,345,28,Metro.WHITE)
	_text("%d %s   /   %d OF 27" % [points,"POINT" if points == 1 else "POINTS",learned.size()],807,86,398,23,MINT)
	board.draw_rect(BACK,Metro.PINK if hover == 10 else Color("35152d"))
	_text("ESC  BACK",BACK.position.x,86,BACK.size.x,21,Metro.INK if hover == 10 else Metro.WHITE,true,true)
	for j in 3:
		var tab := _tab(j)
		var c: Color = Metro.ROUTE[j]
		var pos := tab.position
		var count := 0
		for k in 9:
			if profile.owns(hero,branches[j],k):
				count += 1
		board.draw_rect(tab,Color(c,.22 if j == page else .045))
		board.draw_rect(tab,Metro.WHITE if hover == j+11 else Color(c,1. if j == page else .34),false,3)
		Icons.draw(board,branches[j],pos+Vector2(36,29),44,c)
		_text(profile.title(branches[j],0).to_upper(),pos.x+75,pos.y+38,277,22,c if j == page else Metro.WHITE)
		_text("%d/9" % count,pos.x+367,pos.y+38,69,19,c)
	var id: String = branches[page]
	var tint: Color = Metro.ROUTE[page]
	for i in range(1,9):
		for parent in profile.PARENTS[i]:
			_wire(parent,i,tint if profile.owns(hero,id,parent) else Color("584460"))
	for i in 9:
		var box := _rect(i)
		var pos := box.position
		var owned: bool = profile.owns(hero,id,i)
		var locked: bool = not profile.ready(hero,id,i)
		var color := MINT if owned else (DIM if locked else tint)
		board.draw_rect(box,Color(color,.16 if owned or selected == i else .05))
		board.draw_rect(box,Metro.WHITE if selected == i else (tint if hover == i else Color(color,.6)),false,4 if selected == i else 2)
		var w := box.size.x-40
		var status := "OWNED" if owned else ("LOCKED" if locked else "1 PT")
		_text("%02d   /   " % (i+1)+("CAPSTONE   /   " if i>=7 else "")+status,pos.x+20,pos.y+28,w,16,color)
		_text(profile.title(id,i).to_upper(),pos.x+20,pos.y+62,w,22,DIM if locked else Metro.WHITE)
	var bought: bool = profile.owns(hero,id,selected)
	var gated: bool = not profile.ready(hero,id,selected)
	var active := not bought and not gated and points > 0
	var status := "OWNED" if bought else ("LOCKED" if gated else ("UNLOCK  1 PT" if active else "NEED  1 PT"))
	board.draw_rect(Rect2(53,686,1404,166),Color("22142f"))
	Icons.draw(board,id,Vector2(145,770),106,tint)
	_text(profile.title(id,selected).to_upper(),232,736,825,27,Metro.WHITE)
	_text(profile.description(id,selected),232,779,843,23,Metro.WHITE,false)
	var note := "Saved for this rider. Stacks with chips."
	if gated:
		var names := PackedStringArray()
		for parent in profile.PARENTS[selected]:
			names.append(profile.title(id,parent))
		note = "Unlock "+" or ".join(names)+" first."
	_text(note,232,821,830,20,accent,false)
	board.draw_rect(BUY,Metro.PINK if active else Color("42334c"))
	board.draw_rect(BUY,Metro.WHITE if hover == 9 else Color(accent,.55),false,2)
	_text(status,BUY.position.x,BUY.position.y+52,BUY.size.x,23,Metro.INK if active else DIM,true,true)
	var hint := "1 point per boss     /     Q E  Branch     /     1-9  Select     /     Enter  Unlock     /     P  Close"
	if refunded:
		hint = "%d %s returned. Choose a new build." % [refunded,"point" if refunded == 1 else "points"]
	if profile.save_error:
		hint = "Save failed. Progress may only last this session."
	_text(hint,350,896,1095,21,Color("ff8877") if profile.save_error else (MINT if refunded else DIM),false,true)
	_button(RESET,"R  RESET TREE",RESET_ID,Metro.PINK if learned else DIM)
	if confirming:
		_draw_confirmation(learned.size(),points)


func _button(rect: Rect2, label: String, id: int, tint: Color) -> void:
	board.draw_rect(rect,tint if hover == id else Metro.GLASS)
	board.draw_rect(rect,tint,false,2)
	_text(label,rect.position.x,rect.get_center().y+8,rect.size.x,20,Metro.INK if hover == id else tint,true,true)


func _draw_confirmation(spent: int, available: int) -> void:
	board.draw_rect(Rect2(Vector2.ZERO,BASE),Color("060311df"))
	Metro.frame(board,Rect2(330,282,850,360),17)
	_text("RESET "+Run.CHARACTERS[hero].name.to_upper()+"?",390,361,730,32,accent,true,true)
	var label := "Refund %d %s across all three branches." % [spent,"point" if spent == 1 else "points"]
	_text(label,390,414,730,25,Metro.WHITE,false,true)
	_text("Available points    %d   /   %d after reset" % [available,available+spent],390,461,730,23,MINT,false,true)
	_button(CANCEL,"ESC  CANCEL",CANCEL_ID,DIM)
	_button(CONFIRM,"ENTER  RESET",CONFIRM_ID,Metro.PINK)
