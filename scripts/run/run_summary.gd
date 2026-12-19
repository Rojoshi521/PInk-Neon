extends CanvasLayer
## Freeze the city while the player reviews the final combat ledger.
const Metro = preload("res://scripts/metro_ui.gd")
const COLORS := {"WEAPON":"4de9fa","ABILITY":"ff65bc","EQUIPMENT":"ffcf67","EFFECT":"c2a0ff","CHIP":"91f6b4","TERRAIN":"ff985e"}
const MUTED := Color("c2b4d1")
const WHITE := Metro.WHITE
var rows := []
var scroll: ScrollContainer
var leaving := false
var board: Control


func _ready():
	name = "RunSummary"
	layer = 112
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	rows = Run.damage_rows.values()
	rows.sort_custom(func(a,b): return a.damage>b.damage)
	var cover := ColorRect.new()
	cover.color = Color("080512ed")
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board = Control.new()
	board.size = Vector2(1360,820)
	cover.add_child(board)
	cover.resized.connect(_resize)
	_resize()
	board.draw.connect(_draw_board)
	scroll = ScrollContainer.new()
	scroll.position = Vector2(394,195)
	scroll.size = Vector2(925,521)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board.add_child(scroll)
	var list := Control.new()
	list.custom_minimum_size = Vector2(900,maxf(518.,rows.size()*65.))
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.draw.connect(_draw_rows.bind(list))
	scroll.add_child(list)
	var back := Button.new()
	back.name = "MainMenu"
	board.add_child(back)
	back.position = Vector2(52,704)
	back.size = Vector2(290,65)
	back.text = "MAIN MENU"
	Metro.button(back,0,26)
	MenuAudio.watch(back)
	back.pressed.connect(_leave)


func _resize():
	var view := get_viewport().get_visible_rect().size
	board.scale = Vector2.ONE*minf(1.,minf(view.x/1450.,view.y/900.))
	board.position = (view-board.size*board.scale)*.5


func _text(c: Control,at: Vector2,s: String,px: int,col: Color,width := -1.,align := HORIZONTAL_ALIGNMENT_LEFT,pixel := true):
	var face: Font = Metro.font() if pixel else ThemeDB.fallback_font
	if width>0.:
		while px>15 and face.get_string_size(s,0,-1,px).x>width:
			px -= 1
	c.draw_string(face,at,s,align,width,px,col)


func _number(n: float) -> String:
	if n<1. and n>0.: return "%.2f" % n
	return String.num(n,1)


func _draw_board():
	var pink := Metro.PINK
	Metro.frame(board,Rect2(Vector2.ZERO,board.size),19)
	board.draw_rect(Rect2(25,24,331,771),Color("21122e"))
	board.draw_rect(Rect2(25,24,331,6),pink)
	_text(board,Vector2(52,81),"RUN OVER",38,pink)
	_text(board,Vector2(52,125),Run.CHARACTERS[Run.character].name.to_upper(),28,WHITE,280)
	var mastery = Run.mastery
	if mastery.session.run_id==Run.set_run and mastery.session.hero==Run.character:
		var earned: int = mastery.points.get(Run.character,0)-mastery.session.starting_xp
		var rank: int = mastery.rank(Run.character)
		var gain := "MAX" if rank==mastery.MAX_RANK and earned==0 else "+%d XP"%earned
		_text(board,Vector2(52,157),"MASTERY %02d   /   %s"%[rank,gain],18,Run.CHARACTERS[Run.character].accent.lightened(.25),280)
	var seconds := int(Run.combat_seconds)
	var stats := [["ROUND",str(Run.round_num)],["ELIMINATIONS",str(Run.kills)],["COMBAT TIME","%02d:%02d"%[seconds/60,seconds%60]],["TOTAL DAMAGE",_number(Run.damage_total)]]
	for i in stats.size():
		var y := 203.+i*119.
		Metro.stop(board,Vector2(69,y-6),Metro.ROUTE[i],8.)
		if i<3: board.draw_line(Vector2(69,y+6),Vector2(69,y+101),Color(MUTED,.27),2.)
		_text(board,Vector2(99,y),stats[i][0],20,MUTED,225)
		_text(board,Vector2(99,y+52),stats[i][1],37,WHITE,224)
	_text(board,Vector2(52,652),"TERRAIN   %d KILLS" % Run.environment_kills,18,Color(COLORS.TERRAIN),280)
	_text(board,Vector2(52,678),_number(Run.environment_damage)+" DAMAGE",18,WHITE,280)
	if Run.archives.last_records:
		_text(board,Vector2(52,721),"%d PERSONAL BESTS"%Run.archives.last_records.size(),17,Metro.ROUTE[1],280)
	if Run.archives.last_awards:
		_text(board,Vector2(52,755),"%d ARCHIVE AWARDS"%Run.archives.last_awards.size(),17,Metro.ROUTE[2],280)
	_text(board,Vector2(396,89),"DAMAGE BREAKDOWN",43,WHITE)
	_text(board,Vector2(397,129),"Enemy health removed after armor and shields",22,MUTED,-1.,HORIZONTAL_ALIGNMENT_LEFT,false)
	for item in [[398,"SOURCE"],[584,"NAME"],[930,"SHARE"],[1194,"DAMAGE"]]:
		_text(board,Vector2(item[0],181),item[1],19,MUTED)
	board.draw_line(Vector2(397,192),Vector2(1304,192),Color(MUTED,.45),2.)
	_text(board,Vector2(397,767),"SCROLL FOR MORE" if rows.size()>8 else "RUN SUMMARY",18,MUTED)
	_text(board,Vector2(852,767),"[ENTER]  MAIN MENU",19,WHITE,450,HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_rows(c: Control):
	if rows.is_empty():
		_text(c,Vector2(0,140),"No enemy damage dealt this run.",26,MUTED,900,HORIZONTAL_ALIGNMENT_CENTER,false)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := i*65.
		var tint := Color(COLORS[row.category])
		var fraction: float = row.damage/Run.damage_total
		if i%2==0: c.draw_rect(Rect2(0,y,900,64),Color(WHITE,.034))
		c.draw_rect(Rect2(4,y+15,165,34),Color(tint,.12))
		_text(c,Vector2(4,y+39),row.category,17,tint,165,HORIZONTAL_ALIGNMENT_CENTER)
		_text(c,Vector2(190,y+40),row.label.to_upper(),22,WHITE,320)
		c.draw_rect(Rect2(536,y+26,140,13),Color(tint,.13))
		c.draw_rect(Rect2(536,y+26,maxf(2.,fraction*140.),13),tint)
		_text(c,Vector2(682,y+40),"%.1f%%"%[fraction*100],21,tint,86,HORIZONTAL_ALIGNMENT_RIGHT,false)
		_text(c,Vector2(775,y+40),_number(row.damage),23,WHITE,122,HORIZONTAL_ALIGNMENT_RIGHT,false)


func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE: _leave()
			KEY_UP,KEY_PAGEUP: scroll.scroll_vertical -= 195
			KEY_DOWN,KEY_PAGEDOWN: scroll.scroll_vertical += 195


func _leave():
	if leaving: return
	leaving = true
	MenuAudio.play("back")
	get_tree().paused = false
	Run.new_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
