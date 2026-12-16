extends CanvasLayer
## The gallery is read-only. Only the Rampage reward can commit a choice.
signal closed
const DB = preload("res://scripts/run/prestige_db.gd")
# Use the same joints and action transitions as the rider on the street.
class Model extends AnimatedSprite2D:
	var rig := preload("res://scripts/rider_motion.gd").new()
	var sprite: AnimatedSprite2D
	var velocity := Vector2.ZERO
	var facing := "s"
	var build: Dictionary
	var aiming := false
	func weapon():
		if build.prestige in rig.ILLUSTRATIONS and not aiming: return ""
		return "pistol" if rig.hero=="protagonist" else "rifle"

const Metro = preload("res://scripts/metro_ui.gd")
const SOFT := Color("c6bdd8")
const GOLD := Color("ffda74")
var hero := ""
var reward := false
var practice := false
var live := false
var prior_pause := false
var stage := Control.new()
var cards := []
var sprites := []
var layers := []
var choice := -1
var time := 0.
var elapsed := 0.
var closing := false
var details: Control

func _ready():
	layer = 57
	process_mode = Node.PROCESS_MODE_ALWAYS
	prior_pause = get_tree().paused
	if reward:
		get_tree().paused = true
		live = true
	var dim := ColorRect.new()
	add_child(dim)
	dim.color = Color("080611f7")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(stage)
	stage.size = Vector2(1920,1080)
	stage.draw.connect(_paint)
	get_viewport().size_changed.connect(_fit)
	_fit()
	if not reward:
		var back := Button.new()
		back.position = Vector2(1580,65)
		back.size = Vector2(225,58)
		back.text = "BACK  /  ESC"
		Metro.button(back,0,19)
		MenuAudio.watch(back)
		back.pressed.connect(_back)
		stage.add_child(back)
		for f in [-1,1]:
			var arrow := Button.new()
			arrow.position = Vector2(927+f*243,134)
			arrow.size = Vector2(66,42)
			arrow.text = "‹" if f<0 else "›"
			arrow.add_theme_font_size_override("font_size",25)
			arrow.add_theme_stylebox_override("normal",Metro.box(Metro.GLASS,Color("734261")))
			MenuAudio.watch(arrow)
			arrow.pressed.connect(_browse.bind(f))
			stage.add_child(arrow)
	_build()
	MenuAudio.play("reward" if reward else "open")

func _fit():
	var view := get_viewport().get_visible_rect().size
	stage.scale = Vector2.ONE*minf(view.x/1920.,view.y/1080.)
	stage.position = (view-stage.size*stage.scale)*.5

func _browse(delta: int):
	if reward or closing: return
	if details:
		choose(posmod(choice+delta,3))
		return
	var riders := DB.PATHS.keys()
	hero = riders[posmod(riders.find(hero)+delta,riders.size())]
	MenuAudio.play("page")
	_build()

func _build():
	for b in cards:
		b.hide()
		b.queue_free()
	sprites.clear()
	layers.clear()
	cards.clear()
	choice = -1
	var frames: SpriteFrames = load(Run.CHARACTERS[hero].frames)
	for i in 3:
		var id: String = DB.PATHS[hero][i]
		var b := Control.new()
		b.size = Vector2(494,704)
		b.position = Vector2(171+i*542,213)
		b.pivot_offset = b.size*.5
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.mouse_entered.connect(_highlight.bind(i))
		b.gui_input.connect(_click.bind(i))
		b.draw.connect(_paint_card.bind(b,i))
		stage.add_child(b)
		cards.append(b)
		var a := Model.new()
		a.sprite = a
		a.build = {"prestige":id,"transcendent":_lit(id)}
		a.sprite_frames = frames
		a.position = Vector2(247,389)
		a.scale = Vector2.ONE*.64
		a.offset = Vector2(0,-210)
		a.play("idle_s")
		b.add_child(a)
		sprites.append(a)
		a.rig.scale = Vector2.ONE*2
		a.add_child(a.rig)
		a.rig.configure(hero,frames)
		a.rig.step(a,0.,"idle",Vector2.DOWN,-1.)
		layers.append(a.rig.costume)
	stage.queue_redraw()

func _lit(id: String) -> bool:
	return live and hero==Run.character and DB.attuned(id,Run)

func _highlight(i: int):
	if choice==i or closing or details: return
	choice = i
	elapsed = 0.
	MenuAudio.hover()

func _click(event: InputEvent, i: int):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		choose(i)

func _input(event: InputEvent):
	if not event is InputEventKey or not event.pressed: return
	get_viewport().set_input_as_handled()
	if closing or event.echo: return
	match event.keycode:
		KEY_ESCAPE,KEY_TAB:
			if not reward or practice: _back()
		KEY_1,KEY_2,KEY_3: choose(event.keycode-KEY_1)
		KEY_LEFT,KEY_RIGHT:
			var f := 1 if event.keycode==KEY_RIGHT else -1
			if reward: _highlight(posmod(choice+f,3) if choice>=0 else 0)
			else: _browse(f)
		KEY_ENTER,KEY_KP_ENTER:
			if choice>=0: choose(choice)

func choose(i: int):
	if closing or i<0 or i>=3: return
	_highlight(i)
	elapsed = 0.
	if not reward:
		_inspect(i)
		MenuAudio.play("inspect")
		return
	if not Run.choose_prestige(DB.PATHS[hero][i],practice): return
	closing = true
	MenuAudio.play("gold",.86)
	MenuAudio.after("upgrade",.56)

func _inspect(i: int):
	choice = i
	if not details:
		details = preload("res://scripts/run/prestige_details.gd").new()
		details.position = Vector2(713,213)
		stage.add_child(details)
	for k in cards.size():
		cards[k].visible = k==i
		cards[k].mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards[k].position = Vector2(171,213)
	details.show_form(DB.PATHS[hero][i],live and hero==Run.character)

func _back():
	if not details:
		_finish()
		return
	details.hide()
	details.queue_free()
	details = null
	for i in cards.size():
		cards[i].position = Vector2(171+i*542,213)
		cards[i].mouse_filter = Control.MOUSE_FILTER_STOP
		cards[i].show()
	MenuAudio.play("back")

func _finish():
	if is_queued_for_deletion(): return
	hide()
	if reward: get_tree().paused = prior_pause
	else: MenuAudio.play("back")
	queue_free()
	closed.emit()

func _exit_tree():
	if reward and visible: get_tree().paused = prior_pause

func _process(delta: float):
	time += delta
	elapsed += delta
	for i in 3:
		var a: Model = sprites[i]
		var suit = layers[i]
		var selected := i==choice
		var u := fmod(elapsed,3.2)
		var action := selected and not closing
		if action:
			for beat in [.38,.82]:
				if u>=beat and u-delta<beat: a.rig.fire(.28)
			if u>=1.54 and u-delta<1.54: a.rig.signature()
		var turn := action and u>.26 and u<1.25
		a.aiming = turn
		if a.build.prestige in a.rig.ILLUSTRATIONS: turn = true
		a.facing = "se" if turn else "s"
		a.rig.step(a,delta,"idle",Vector2(1,1).normalized() if turn else Vector2.DOWN,-1.)
		var b: Control = cards[i]
		var dst := Vector2(171,213) if details else Vector2(171+i*542,213-(10 if selected else 0))
		if closing:
			if selected:
				dst = Vector2(713,190)
				suit.pulse = sin(clampf(elapsed/.98,0.,1.)*PI)
				a.scale = Vector2.ONE*(.64+suit.pulse*.07)
				a.modulate = Color.WHITE*(1.+suit.pulse*1.8)
				a.modulate.a = 1.
			else:
				b.modulate.a = maxf(0.,1.-elapsed*5)
				dst.y += 90.
		b.position = b.position.lerp(dst,1.-exp(-delta*14))
		b.queue_redraw()
	stage.queue_redraw()
	if closing and elapsed>=1.25: _finish()

func _text(c: Control, s: String, x: float, y: float, w: float, px: int, color: Color, led:=true, align:=HORIZONTAL_ALIGNMENT_CENTER):
	var font: Font = Metro.font() if led else ThemeDB.fallback_font
	c.draw_string(font,Vector2(x,y),s,align,w,px,color)

func _paint():
	var tint: Color = Run.CHARACTERS[hero].accent
	for i in 13:
		var y := i*92+fposmod(time*14,92)
		stage.draw_line(Vector2(0,y),Vector2(1920,y),Color(tint,.035),1.)
	for f in [-1,1]:
		for i in (5 if reward else 3):
			var x: float = 960+f*(509+i*47)
			stage.draw_line(Vector2(x,65),Vector2(x+f*20,104),Color(tint,.85-i*.14),13)
	_text(stage,"PRESTIGE DETAILS" if details else "PRESTIGES" if not closing else "PRESTIGE ONLINE",0,106,1920,58,Metro.WHITE)
	_text(stage,hero_name(),0,166,1920,29,tint)
	if details:
		_text(stage,"LEFT / RIGHT    CHANGE PRESTIGE      1 / 2 / 3    VIEW PATH      ESC    BACK TO CARDS",0,994,1920,21,Metro.WHITE)
		return
	if closing:
		_text(stage,"TRANSFORMATION COMPLETE",0,1017,1920,24,tint)
		return
	_text(stage,"TRAINING    /    TRY A PRESTIGE    /    1   2   3    /    ESC CANCEL" if practice else "ROUND 10 CLEARED    /    CHOOSE A PRESTIGE    /    1   2   3" if reward else "HOVER TO PREVIEW    /    CLICK A PRESTIGE TO SEE ALL BONUSES",0,987,1920,22,Metro.WHITE)
	_text(stage,"Transcendence boosts both bonuses by %d%% while both colors have %d or more synergy points." % [roundi((DB.TRANSCENDENCE_MULT-1.)*100),DB.POINTS],0,1036,1920,24,SOFT,false)

func hero_name() -> String:
	return Run.CHARACTERS[hero].name.to_upper()

func _paint_card(c: Control, i: int):
	var id: String = DB.PATHS[hero][i]
	var data: Array = DB.FORMS[id]
	var color := Color(data[2])
	var tint: Color = Run.CHARACTERS[hero].accent
	var focus := choice==i
	var active := live and Run.prestige==id
	var lit := _lit(id)
	var frame := Rect2(Vector2.ZERO,c.size)
	Metro.frame(c,frame,16)
	c.draw_rect(frame.grow(-4),Color(color,1. if focus else .25),false,4)
	var back := Rect2(13,13,468,399)
	c.draw_rect(back,Color("121022"))
	for j in range(11,0,-1):
		c.draw_circle(Vector2(247,219),j*17,Color(color,.027 if focus else .017))
	for j in 9:
		var y := 383.-j*j*4.6
		c.draw_line(Vector2(30,y),Vector2(464,y),Color(tint,.115),1)
	for f in [-1.,1.]:
		for j in 6:
			var x: float = 247.+f*(160.+j*9)
			c.draw_line(Vector2(x,351),Vector2(x+f*6,334),Color(color,.3),3)
		for j in 3:
			var angle: float = j*TAU/3+time*.18*f
			c.draw_arc(Vector2(247,221),177+f*6,angle,angle+1.09,32,Color(color,.3),2,true)
	for j in 24:
		var k := fposmod(time*.16+j*.382,1.)
		c.draw_rect(Rect2(26+posmod(j*113,435),387-k*329,4,4),Color(color,.58*sin(k*PI)))
	c.draw_set_transform(Vector2(247,387),0,Vector2(1,.125))
	c.draw_circle(Vector2.ZERO,130,Color(color,.18))
	c.draw_arc(Vector2.ZERO,130,0,TAU,64,color,6)
	c.draw_set_transform(Vector2.ZERO)
	_text(c,"0%d" % (i+1),30,54,65,27,color)
	_text(c,"ACTIVE" if active else data[1].to_upper(),87,52,365,18,SOFT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(13,413,468,65),color if focus else color.darkened(.73))
	_text(c,data[0].to_upper(),15,460,464,32,Metro.INK if focus else Metro.WHITE)
	var index := 0
	for stat in data[5]:
		var value := DB.format_bonus(stat,DB.bonus(id,stat,lit))
		var y := 519+index*37
		Metro.stop(c,Vector2(45,y-9),color,7)
		_text(c,DB.STATS[stat],67,y,275,24,Metro.WHITE,false,HORIZONTAL_ALIGNMENT_LEFT)
		_text(c,value,315,y,134,24,color,false,HORIZONTAL_ALIGNMENT_RIGHT)
		index += 1
	c.draw_line(Vector2(35,577),Vector2(459,577),Color(color,.3),2)
	_text(c,"TRANSCENDENT" if lit else "TRANSCENDENCE",0,612,494,19,GOLD if lit else SOFT)
	for j in 2:
		var hue: String = data[3+j]
		var ink := Run.ChipDB.ink(hue)
		var x := 30+222*j
		c.draw_rect(Rect2(x,631,211,47),ink.darkened(.81))
		Metro.stop(c,Vector2(x+20,654),ink,8)
		var points := (str(Run.synergy_points(hue))+"/" if live and hero==Run.character else "")+str(DB.POINTS)
		_text(c,hue.to_upper()+" "+points,x+31,662,176,17,ink)

