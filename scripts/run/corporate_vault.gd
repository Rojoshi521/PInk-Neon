extends Control
## The challenge uses the existing vault footprint and the same ground pivot.
const ART = preload("res://art/terrain/special/corporate.svg")
const Metro = preload("res://scripts/metro_ui.gd")
const GOLD := Color("ffc860")
const PAPER := Color("fff1ce")
const DIM := Color("b8bbce")
const BASE := Color("111322")
var begin := Button.new()
var back := Button.new()
var error := ""
var clock := 0.


func _ready():
	custom_minimum_size = Vector2(1100,610)
	_button(back,"Back to vault",Rect2(54,500,318,62),DIM)
	_button(begin,"Start challenge",Rect2(444,500,602,62),GOLD)


func _button(b: Button, caption: String, r: Rect2, tint: Color):
	add_child(b)
	b.position = r.position
	b.size = r.size
	b.text = caption
	b.add_theme_font_override("font",Metro.font())
	b.add_theme_font_size_override("font_size",22)
	for state in ["normal","hover","pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = tint if state=="hover" or (b==begin and state=="normal") else BASE
		box.border_color = tint
		box.set_border_width_all(2)
		b.add_theme_stylebox_override(state,box)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",BASE if box.bg_color==tint else tint)
	MenuAudio.watch(b)


func _process(delta: float):
	clock += delta
	queue_redraw()


func _text(s: String,x: float,y: float,px: int,tint: Color,display := true):
	draw_string(Metro.font() if display else ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),BASE)
	draw_rect(Rect2(1,1,size.x-2,size.y-2),GOLD,false,2)
	draw_rect(Rect2(12,12,398,586),Color("201b24"))
	for i in 13:
		draw_line(Vector2(42,85+i*30),Vector2(380,85+i*30),Color("ffcd660d"))
	for i in 3:
		draw_rect(Rect2(54+i*10,48-8*(i%2),6,16+8*(i%2)),GOLD)
	_text("RESTRICTED ACCESS",98,64,19,GOLD)
	draw_texture_rect(ART,Rect2(66,80,292,351),false)
	var scan := 115.+fmod(clock*.45,1.)*299.
	draw_line(Vector2(54,scan),Vector2(370,scan),Color(GOLD,.4),2)
	_text("LEGENDARY REWARD",78,463,21,GOLD)
	_text("Corporate Vault",444,93,43,PAPER)
	_text("Choose one of three legendary chips if you succeed.",445,137,22,DIM,false)
	var rows := [["01","Defeat all three elites"],["02","Stay inside the ring for 60 seconds"],["03","Healing is disabled during the challenge"]]
	for i in rows.size():
		var y := 179+i*73
		draw_line(Vector2(444,y),Vector2(1046,y),Color("393748"),2)
		_text(rows[i][0],445,y+45,20,GOLD)
		_text(rows[i][1],510,y+45,23,PAPER,false)
	_text("Leaving the ring forfeits the reward." if error=="" else error,445,449,21,Color("ff898d"),false)


static func status(c: Control, center: Vector2, held: float, remaining: int):
	var p := center-Vector2(352,27)
	c.draw_rect(Rect2(p,Vector2(704,60)),BASE)
	c.draw_rect(Rect2(p,Vector2(704,60)),GOLD,false,2)
	var label := "CORPORATE VAULT   %02ds   /   %d/3 elites   /   No healing" % [ceili(maxf(60.-held,0.)),3-remaining]
	c.draw_string(Metro.font(),p+Vector2(0,33),label,HORIZONTAL_ALIGNMENT_CENTER,704,19,PAPER)
	c.draw_rect(Rect2(p+Vector2(12,45),Vector2(680,6)),Color("3e3041"))
	c.draw_rect(Rect2(p+Vector2(12,45),Vector2(680*minf(held/60.,1.),6)),GOLD)
