extends Control
const Metro = preload("res://scripts/metro_ui.gd")

# Left to right seat order, in the 1920x1080 menu canvas.
const SEATS := ["swarm","photographer","protagonist","volt","hotwire","highscore"]
const EDGES := [42,320,486,687,861,1074,1316]
var focus_panel := preload("res://scripts/run/chip_focus.gd").new()
var training_button := Button.new()
var locker_button := Button.new()
var skill_button := Button.new()
var chosen := ""
var hover := ""
var preview := preload("res://scripts/run/passive_strip.gd").new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(focus_panel)
	focus_panel.position = Vector2(1398,736)
	focus_panel.hide()
	add_child(training_button)
	training_button.position = Vector2(365,956)
	training_button.size = Vector2(630,62)
	training_button.focus_mode = Control.FOCUS_NONE
	training_button.visible = false
	Metro.button(training_button,1,21)
	MenuAudio.watch(training_button)
	add_child(locker_button)
	locker_button.position = Vector2(42,956)
	locker_button.size = Vector2(300,62)
	locker_button.focus_mode = Control.FOCUS_NONE
	locker_button.visible = false
	Metro.button(locker_button,3,18)
	MenuAudio.watch(locker_button)
	add_child(skill_button)
	skill_button.position = Vector2(1024,956)
	skill_button.size = Vector2(292,62)
	skill_button.focus_mode = Control.FOCUS_NONE
	skill_button.visible = false
	Metro.button(skill_button,1,18)
	MenuAudio.watch(skill_button)
	add_child(preview)
	preview.position = Vector2(48,27)
	preview.size = Vector2(1264,367)
	preview.show_hero("")


func seat_at(point: Vector2) -> String:
	if point.y < 385 or point.y > 934:
		return ""
	for i in SEATS.size():
		if point.x >= EDGES[i] and point.x < EDGES[i+1]:
			return SEATS[i]
	return ""


func focus_seat(id: String, confirm := false) -> void:
	if not confirm and id == hover:
		return
	hover = id
	if confirm:
		if chosen!=id: focus_panel.select("",false)
		focus_panel.visible = not id.is_empty()
		chosen = id
		refresh_points()
		MenuAudio.play("hero_"+id)
	elif id:
		MenuAudio.hover()
	preview.show_hero(hover if hover else chosen)
	queue_redraw()


func refresh_points() -> void:
	training_button.visible = chosen != ""
	if chosen:
		training_button.text = "T  TRAINING  /  "+Run.CHARACTERS[chosen].name.to_upper()
	locker_button.visible = chosen != ""
	locker_button.text = "L  MASTERY  /  %02d" % Run.mastery.rank(chosen)
	skill_button.visible = chosen != ""
	skill_button.text = "P  SKILLS  /  %d PT" % Run.skills.available(chosen)
	preview.queue_redraw()


func _draw() -> void:
	var font := Metro.font()
	Metro.frame(self,Rect2(42,861,1274,71),13)
	draw_line(Vector2(65,896),Vector2(1296,896),Color("8c3b66"),3)
	for i in SEATS.size():
		var id: String = SEATS[i]
		var data: Dictionary = Run.CHARACTERS[id]
		var col: Color = data.accent
		var rect := Rect2(EDGES[i]+5,870,EDGES[i+1]-EDGES[i]-10,52)
		var dark := Metro.INK
		Metro.stop(self,Vector2(rect.position.x+14,896),col,10)
		rect.position.x += 32
		rect.size.x -= 32
		draw_rect(rect,Metro.PINK if chosen == id else Metro.INK)
		if hover == id:
			draw_rect(rect.grow(4),Color.WHITE,false,2)
		var text := "%d %s" % [i+1,data.name.to_upper()]
		draw_string(font,rect.position+Vector2(0,34),text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,mini(21,int(rect.size.x/(text.length()*.75))),dark if chosen == id else Color.WHITE)
		if chosen == id:
			var tip := Vector2(rect.get_center().x,rect.position.y-24)
			draw_colored_polygon([tip,tip+Vector2(-14,16),tip+Vector2(14,16)],col)
	var hint := "SELECT A RIDER    /    CLICK OR PRESS 1-6"
	if chosen: return
	var tint := Color("ff8ec4")
	Metro.frame(self,Rect2(365,960,630,54),9)
	draw_string(font,Vector2(365,994),hint,HORIZONTAL_ALIGNMENT_CENTER,630,22,tint)
