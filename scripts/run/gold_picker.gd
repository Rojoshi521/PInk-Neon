extends CanvasLayer
## Gold rewards are resolved before returning control to the chest or station.
signal done
const Metro = preload("res://scripts/metro_ui.gd")
const DB = preload("res://scripts/run/gold_db.gd")
const GOLD = DB.COLOR
const Jackpot = preload("res://scripts/run/jackpot_show.gd")
var choices := []
var title := "LEGENDARY CHIP"
var trade := []
var incoming := ""
var panel := Control.new()
var hovered := -1
var clock := 0.
var was_paused := false
var closed := false


static func offer(parent: Node, ids: Array, heading: String, sacrifice := []):
	var reward = load("res://scripts/run/gold_picker.gd").new()
	reward.choices = ids
	reward.title = heading
	reward.trade = sacrifice
	parent.add_child(reward)
	return reward


func _ready():
	layer = 62
	process_mode = Node.PROCESS_MODE_ALWAYS
	was_paused = get_tree().paused
	get_tree().paused = true
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_mouse)
	if title!="JACKPOT":
		MenuAudio.play("gold")
		MenuAudio.after("reveal",.27)


func _process(delta: float):
	if title=="JACKPOT" and clock<Jackpot.REVEAL:
		Jackpot.cues(clock,clock+delta)
	clock += delta
	panel.queue_redraw()


func _cards() -> Array:
	return choices if incoming.is_empty() else Run.gold


func _box(i: int) -> Rect2:
	var count := _cards().size()
	var step := minf(410.,(panel.size.x-90)/count)
	return Rect2(panel.size.x*.5+(i-count*.5)*step+20,panel.size.y*.5-230,step-40,490)


func _scrap() -> Rect2:
	return Rect2(panel.size.x*.5-273,panel.size.y*.5+310,546,64)


func _mouse(event: InputEvent):
	if not event is InputEventMouse or (title=="JACKPOT" and clock<Jackpot.REVEAL):
		return
	var i := -1
	for j in _cards().size():
		if _box(j).has_point(event.position):
			i = j
	if not incoming.is_empty() and _scrap().has_point(event.position):
		i = 9
	if hovered != i:
		hovered = i
		if i >= 0:
			MenuAudio.hover()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and i >= 0:
		panel.accept_event()
		choose(i)


func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if title=="JACKPOT" and clock<Jackpot.REVEAL:
			return
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			choose(event.keycode-KEY_1)
		elif event.keycode == KEY_D:
			choose(9)


func choose(i: int):
	if closed:
		return
	if i == 9 and not incoming.is_empty():
		Run.scrap += DB.SALVAGE
		MenuAudio.play("sell")
	elif i < 0 or i >= _cards().size():
		return
	else:
		var id: String = _cards()[i]
		if incoming.is_empty() and Run.gold.size() >= DB.CAP and trade.is_empty():
			incoming = id
			hovered = -1
			MenuAudio.play("page")
			return
		var ok := Run.install_gold(id,trade) if incoming.is_empty() else Run.install_gold(incoming,[id])
		if not ok:
			MenuAudio.play("denied")
			return
		MenuAudio.play("upgrade")
	closed = true
	get_tree().paused = was_paused
	queue_free()
	done.emit()


# Each row is a nine-pixel mask for the etched core.
const CORE := {
	"bullet_heaven":[0x010,0x092,0x054,0x000,0x1bb,0x000,0x054,0x092,0x010],
	"overkill":[0x018,0x030,0x060,0x0fe,0x07c,0x018,0x030,0x060,0x040],
	"gold_chain":[0x000,0x00e,0x011,0x015,0x07c,0x150,0x110,0x0e0,0x000],
	"black_hole":[0x038,0x044,0x082,0x1f1,0x101,0x11f,0x082,0x044,0x038],
	"satellite":[0x060,0x0e0,0x1c2,0x088,0x010,0x022,0x087,0x00e,0x00c],
	"time_debt":[0x1ff,0x082,0x044,0x028,0x010,0x028,0x054,0x0ba,0x1ff],
	"mirror_universe":[0x010,0x038,0x06c,0x0d6,0x196,0x0d6,0x06c,0x038,0x010],
	"vampire_lord":[0x0c6,0x1ef,0x1ff,0x1ff,0x0fe,0x0ba,0x054,0x054,0x000],
	"parasite":[0x044,0x028,0x0fe,0x155,0x0fe,0x1ff,0x0fe,0x155,0x044],
	"gold_afterimage":[0x000,0x088,0x0cc,0x066,0x033,0x066,0x0cc,0x088,0x000],
	"digital_twin":[0x000,0x0cc,0x1ce,0x1ce,0x0cc,0x000,0x0cc,0x1ef,0x1ef],
	"copy_paste":[0x07f,0x041,0x1fd,0x105,0x105,0x107,0x104,0x104,0x1fc],
	"neon_god":[0x010,0x092,0x038,0x07c,0x1ff,0x07c,0x038,0x092,0x010],
	"gambler":[0x0fe,0x101,0x1c1,0x1c1,0x111,0x107,0x107,0x101,0x0fe],
	"corruption_king":[0x010,0x111,0x139,0x1ff,0x1ef,0x0fe,0x0fe,0x000,0x0fe],
}

static func icon(c: Control, id: String, at: Vector2, size: float, t: float):
	var pulse := .5+.5*sin(t*3.)
	c.draw_set_transform(at,0,Vector2.ONE*size/200.)
	for i in 5:
		c.draw_circle(Vector2.ZERO,85+i*6,Color(GOLD,.04+pulse*.024))
	for i in 4:
		var axis := Vector2.RIGHT.rotated(i*PI/2.)
		for j in range(-3,4):
			var start := axis*61+axis.orthogonal()*j*16
			c.draw_line(start,start+axis*19,GOLD,7)
	c.draw_rect(Rect2(-63,-63,126,126),Color("39220a"))
	c.draw_rect(Rect2(-63,-63,126,126),GOLD,false,4)
	c.draw_rect(Rect2(-48,-48,96,96),Color("100c19"))
	for side in [-1,1]:
		for n in 4:
			var start := Vector2(59*side,n*24-36)
			var end := Vector2(47*side,n*20-30)
			c.draw_line(start,end,Color(GOLD,.8),2)
			c.draw_circle(start.lerp(end,fmod(t*.8+n*.23,1.)),3,Color.WHITE)
	for y in 9:
		var shade := GOLD.lerp(Color.WHITE,clampf(1.-y*.13+pulse*.2,0.,1.))
		for x in 9:
			if CORE[id][y] & (1<<x):
				c.draw_rect(Rect2(x*9-40,y*9-40,9,9),shade)
	c.draw_set_transform(Vector2.ZERO)


static func card(c: Control, id: String, box: Rect2, index: int, hot: bool, t: float):
	var data: Array = DB.ITEMS[id]
	Metro.frame(c,box,12)
	var x := box.position.x
	var y := box.position.y
	var w := box.size.x
	c.draw_rect(box.grow(-6),Color(GOLD,.16 if hot else .04))
	c.draw_rect(box.grow(-6),Color.WHITE if hot else GOLD,false,3)
	c.draw_string(Metro.font(),Vector2(x,y+48),"%02d / GOLD" % (index+1),HORIZONTAL_ALIGNMENT_CENTER,w,22,GOLD)
	icon(c,id,Vector2(x+w*.5,y+166),200,t)
	var px := mini(28,int((w-36)/(.75*data[0].length())))
	c.draw_string(Metro.font(),Vector2(x,y+310),data[0].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,w,px,GOLD)
	c.draw_multiline_string(ThemeDB.fallback_font,Vector2(x+23,y+364),data[2],HORIZONTAL_ALIGNMENT_CENTER,w-46,21,-1,Metro.WHITE)


func _draw_panel():
	var center := panel.size*.5
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color("070412f8"))
	var jackpot := title=="JACKPOT" and incoming.is_empty()
	if jackpot:
		Jackpot.draw(panel,clock)
		if clock<Jackpot.REVEAL:
			return
	var heading: String = title if incoming.is_empty() else "REPLACE A CHIP FOR "+DB.ITEMS[incoming][0].to_upper()
	if not jackpot:
		panel.draw_string(Metro.font(),Vector2(0,center.y-337),heading,HORIZONTAL_ALIGNMENT_CENTER,panel.size.x,36,GOLD)
	var sub := "Click a chip or press its number   /   %d of 3 slots used" % Run.gold.size()
	if jackpot:
		sub = "Legendary chip won    /    Click the card or press 1 to claim"
	if not incoming.is_empty():
		sub = "Select an equipped legendary to replace, or dismantle the new chip."
		Metro.frame(panel,_scrap(),9)
		panel.draw_string(Metro.font(),_scrap().position+Vector2(0,40),"D  DISMANTLE  /  +%d SCRAP" % DB.SALVAGE,HORIZONTAL_ALIGNMENT_CENTER,_scrap().size.x,22,Color.WHITE if hovered == 9 else GOLD)
	panel.draw_string(ThemeDB.fallback_font,Vector2(0,center.y-283),sub,HORIZONTAL_ALIGNMENT_CENTER,panel.size.x,22,Metro.WHITE)
	for i in _cards().size():
		card(panel,_cards()[i],_box(i),i,hovered == i,clock)
