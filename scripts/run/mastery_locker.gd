extends Control
signal closed
const Metro = preload("res://scripts/metro_ui.gd")
const BASE := Vector2(1500,924)
const DIM := Color("aeabc9")
const BACK := Rect2(1264,37,184,58)
const APPLY := Rect2(626,718,819,70)
var hero := ""
var board := Control.new()
var model := AnimatedSprite2D.new()
var aura := preload("res://scripts/effects/mastery_aura.gd").new()
var ghosts := []
var slot := 0
var selected := 0
var hover := -1
var t := 0.
var profile = Run.mastery
var accent: Color

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	accent = Run.CHARACTERS[hero].accent
	board.size = BASE
	board.draw.connect(_paint)
	board.gui_input.connect(_interact)
	board.mouse_exited.connect(_hover.bind(-1))
	add_child(board)
	model.sprite_frames = load(Run.CHARACTERS[hero].frames)
	model.material = ShaderMaterial.new()
	model.material.shader = preload("res://scripts/shaders/rider.gdshader")
	model.offset = Vector2(0,-210)
	model.scale = Vector2.ONE*.83
	model.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 4:
		var ghost := Sprite2D.new()
		ghost.offset = model.offset
		ghost.scale = model.scale
		ghost.texture_filter = model.texture_filter
		board.add_child(ghost)
		ghosts.append(ghost)
	board.add_child(model)
	board.add_child(aura)
	aura.scale = model.scale/.4
	resized.connect(_fit)
	_fit()
	_tab(0)
	MenuAudio.play("open")

func _fit():
	var factor := minf(size.x/(BASE.x+94),size.y/(BASE.y+94))
	board.scale = Vector2.ONE*factor
	board.position = (size-BASE*factor)*.5

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("060311eb"))

func _process(dt: float):
	t += dt
	var travel := fposmod(t,2.)
	var running := slot==1 and travel<.9
	var x := 312.
	if slot==1: x = 176.+272.*smoothstep(.12,.9,travel)-272.*smoothstep(1.45,2.,travel)
	model.position = Vector2(x,681)
	aura.position = model.position
	var anim := "walk_e" if running else "idle_s"
	if model.sprite_frames.has_animation(anim): model.play(anim)
	else: model.play("idle_s")
	for i in ghosts.size():
		var g = ghosts[i]
		g.visible = slot==1 and travel>.12 and travel<1.25
		if g.visible:
			g.texture = model.sprite_frames.get_frame_texture(model.animation,model.frame)
			g.position = model.position-Vector2(minf(x-176.,(i+1)*42.),0)
			g.modulate = profile.trail(hero,selected,t-i*.08)
			g.modulate.a *= (1.-i*.21)*(1.-smoothstep(.9,1.25,travel))

func _tab(index: int):
	slot = posmod(index,3)
	t = 0.
	_select(profile.worn(hero,slot))

func _select(id: int):
	selected = id
	profile.style(model.material,hero,selected if slot==0 else profile.worn(hero,0))
	aura.configure(hero,selected if slot==2 else profile.worn(hero,2))
	model.scale = Vector2.ONE*(.70 if aura.style==9 else .83)
	aura.scale = model.scale/.4
	for ghost in ghosts: ghost.scale = model.scale
	board.queue_redraw()

func _equip():
	if selected==profile.worn(hero,slot): return
	var ok: bool = profile.equip(hero,slot,selected)
	MenuAudio.play("upgrade" if ok else "denied")
	board.queue_redraw()

func _close():
	hide()
	queue_free()
	closed.emit()

func _input(event: InputEvent):
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.keycode if event.keycode else event.physical_keycode
	var ids: Array = profile.TRACKS[slot]
	match key:
		KEY_ESCAPE,KEY_TAB,KEY_L: _close()
		KEY_LEFT,KEY_Q: _tab(slot-1)
		KEY_RIGHT,KEY_E: _tab(slot+1)
		KEY_UP,KEY_DOWN: _select(ids[posmod(ids.find(selected)+(1 if key==KEY_DOWN else -1),ids.size())])
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _equip()
		_: return
	get_viewport().set_input_as_handled()

func _tab_rect(i: int) -> Rect2:
	return Rect2(626+i*277,252,265,62)

func _row(i: int) -> Rect2:
	return Rect2(626,330+i*75,819,65)

func _hover(n: int):
	if hover==n: return
	hover = n
	board.mouse_default_cursor_shape = CURSOR_POINTING_HAND if n>=0 else CURSOR_ARROW
	if n>=0: MenuAudio.hover()
	board.queue_redraw()

func _interact(event: InputEvent):
	if not (event is InputEventMouseButton or event is InputEventMouseMotion): return
	var at: Vector2 = event.position
	var hit := -1
	if BACK.has_point(at): hit = 10
	if APPLY.has_point(at): hit = 11
	for i in 3:
		if _tab_rect(i).has_point(at): hit = 5+i
	for i in profile.TRACKS[slot].size():
		if _row(i).has_point(at): hit = i
	_hover(hit)
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if hit==10: _close()
	elif hit==11: _equip()
	elif hit>=5: _tab(hit-5)
	elif hit>=0: _select(profile.TRACKS[slot][hit])
	if hit>=0 and hit<10: MenuAudio.play("page")

func _text(label: String,x: float,y: float,w: float,px: int,col: Color,center := false,led := true):
	var font := Metro.font() if led else ThemeDB.fallback_font
	while px>14 and font.get_string_size(label,0,-1,px).x>w: px -= 1
	board.draw_string(font,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,col)

func _paint():
	var rank: int = profile.rank(hero)
	var xp: int = profile.points.get(hero,0)
	var next: int = mini(10,rank+1)
	Metro.frame(board,Rect2(Vector2.ZERO,BASE),18)
	Metro.stop(board,Vector2(61,67),accent,15)
	_text("MASTERY   /   "+Run.CHARACTERS[hero].name.to_upper(),98,82,870,39,Metro.WHITE)
	board.draw_rect(BACK,Metro.PINK if hover==10 else Color("412239"))
	_text("ESC  BACK",1264,75,184,21,Metro.WHITE,true)
	_text("RANK  %02d" % rank,1005,79,224,29,accent.lightened(.24),true)
	var left := 69.
	var step := 135.
	var fraction: float = 0. if rank==10 else float(xp-profile.XP[rank])/(profile.XP[next]-profile.XP[rank])
	board.draw_line(Vector2(left,143),Vector2(left+10*step,143),Color("473749"),6)
	board.draw_line(Vector2(left,143),Vector2(left+(rank+fraction)*step,143),accent,6)
	for i in 11:
		var x := left+i*step
		var tint := accent if i<=rank else Color("745772")
		Metro.stop(board,Vector2(x,143),tint,15 if i==rank else 10)
		_text("%02d" % i,x-31,182,62,17,Metro.WHITE if i<=rank else DIM,true)
	_text("%d XP   /   MAX RANK" % xp if rank==10 else "%d / %d XP" % [xp,profile.XP[next]],51,220,421,23,accent.lightened(.25))
	var reward := "ALL REWARDS UNLOCKED" if rank==10 else "NEXT   /   "+profile.title(hero,0,next).to_upper()+"   %d XP TO GO" % (profile.XP[next]-xp)
	_text(reward,626,220,816,22,Metro.WHITE)
	Metro.frame(board,Rect2(56,253,515,532),11)
	for i in range(14,0,-1):
		board.draw_circle(Vector2(313,502),i*17,Color(accent,.013))
	for i in 9:
		var y := 639.+i*i*1.3
		board.draw_line(Vector2(72,y),Vector2(556,y),Color(accent,.18),2)
	board.draw_set_transform(Vector2(313,679),0,Vector2(1,.22))
	board.draw_circle(Vector2.ZERO,161,Color(accent,.12))
	board.draw_arc(Vector2.ZERO,161,0,TAU,80,accent,6)
	board.draw_set_transform(Vector2.ZERO)
	_text("LIVE PREVIEW",64,297,500,20,DIM,true)
	_text(profile.title(hero,slot,selected).to_upper(),70,761,489,26,Metro.WHITE,true)
	for i in 3:
		var rect := _tab_rect(i)
		board.draw_rect(rect,accent if i==slot else Color("352039"))
		if hover==5+i: board.draw_rect(rect,Color.WHITE,false,2)
		_text(profile.SLOTS[i],rect.position.x,293,rect.size.x,23,Metro.INK if i==slot else Metro.WHITE,true)
	for i in profile.TRACKS[slot].size():
		var id: int = profile.TRACKS[slot][i]
		var rect := _row(i)
		var worn: bool = profile.worn(hero,slot)==id
		var color: Color = profile.hue(hero,id)
		board.draw_rect(rect,Color("36213d") if selected==id else Color("201425"))
		if hover==i or id==selected: board.draw_rect(rect,Color.WHITE if hover==i else accent,false,2)
		Metro.stop(board,rect.position+Vector2(35,33),color,12)
		var y := rect.position.y+41
		_text(profile.title(hero,slot,id).to_upper(),692,y,456,24,Metro.WHITE if id<=rank else DIM)
		var status := "EQUIPPED" if worn else ("OWNED" if id<=rank else "RANK %02d" % id)
		_text(status,1188,y,242,19,Color("69ffca") if worn else DIM,true)
	var locked := selected>rank
	var current: bool = profile.worn(hero,slot)==selected
	board.draw_rect(APPLY,Color("35273e") if locked or current else Metro.PINK)
	if hover==11: board.draw_rect(APPLY,Color.WHITE,false,2)
	var action := "UNLOCKS AT RANK %02d" % selected if locked else ("EQUIPPED" if current else "ENTER   /   EQUIP")
	_text(action,626,764,819,25,DIM if locked or current else Metro.INK,true)
	_text("Kills +5    /    Round clears +25    /    Rivals +50    /    Districts +75    /    Bosses +150 XP",45,845,1410,25,Metro.WHITE,true,false)
	var hint := "Left / right   Category       Up / down   Preview       Enter   Equip       Esc   Back"
	if profile.save_error: hint = "Save unavailable. Progress is temporary."
	_text(hint,45,889,1410,21,Color("ff7979") if profile.save_error else DIM,true,false)
