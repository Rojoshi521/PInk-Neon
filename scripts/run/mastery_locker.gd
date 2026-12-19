extends Control
signal closed
const Metro = preload("res://scripts/metro_ui.gd")
const Card = preload("res://scripts/effects/mastery_card.gd")
const Flair = preload("res://scripts/effects/mastery_fx.gd")
const BASE := Vector2(1610,992)
const DIM := Color("aeabc9")
const MINT := Color("69ffca")
const BACK := Rect2(1380,31,182,54)
const APPLY := Rect2(624,840,941,61)
const PAGES := ["STYLE","COMBAT","AUGMENTS","IDENTITY","CHALLENGES","CAREER"]
const GROUPS := [[0,1,2,3],[4,7,9,10,8],[15,16,17,18,19],[5,6,13,14,11,12]]
const LEFT := 624.
const WIDTH := 941.
var hero := ""
var board := Control.new()
var model := AnimatedSprite2D.new()
var aura := preload("res://scripts/effects/mastery_aura.gd").new()
var look := preload("res://scripts/effects/mastery_look.gd").new()
var fx := Node2D.new()
var card := Node2D.new()
var number := preload("res://scripts/effects/damage_number.gd").new()
var ghosts := []
var page := 0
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
	model.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 4:
		var ghost := Sprite2D.new()
		ghost.offset = model.offset
		ghost.texture_filter = model.texture_filter
		board.add_child(ghost)
		ghosts.append(ghost)
	board.add_child(model)
	look.attach(model)
	board.add_child(aura)
	board.add_child(fx)
	fx.draw.connect(_effect)
	board.add_child(card)
	card.draw.connect(_identity)
	number.process_mode = Node.PROCESS_MODE_DISABLED
	number.amount = 2468
	number.rider = hero
	board.add_child(number)
	resized.connect(_fit)
	_fit()
	_tab(0)
	MenuAudio.play("open")

func _fit():
	var factor := minf(size.x/(BASE.x+72),size.y/(BASE.y+56))
	board.scale = Vector2.ONE*factor
	board.position = (size-BASE*factor)*.5

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("060311ed"))

func _process(dt: float):
	t += dt
	var travel := fposmod(t,2.)
	var running := slot==1 and travel<.9
	var x := 313.
	if slot==1: x = 193.+240.*smoothstep(.12,.9,travel)-240.*smoothstep(1.45,2.,travel)
	model.position = Vector2(x,785)
	aura.position = model.position
	var armed := slot in [3,4]
	var anim := "walk_e" if running else "aim_rifle_e" if armed and look.gun==0 else "idle_e" if armed else "idle_s"
	model.play(anim if model.sprite_frames.has_animation(anim) else "idle_s")
	look.drive(dt,Vector2.RIGHT if armed or running else Vector2.DOWN,Vector2.ZERO,0.,armed,Vector2(76,-78))
	for i in ghosts.size():
		var g = ghosts[i]
		g.visible = slot==1 and travel>.12 and travel<1.25
		if g.visible:
			g.texture = model.sprite_frames.get_frame_texture(model.animation,model.frame)
			g.position = model.position-Vector2(minf(x-193.,(i+1)*38.),0)
			g.modulate = profile.trail(hero,selected,t-i*.08)
			g.modulate.a *= (1.-i*.21)*(1.-smoothstep(.9,1.25,travel))
	var u := fposmod(t,1.3)/1.3
	if number.visible:
		number.position = Vector2(420,537.-u*86.)
		number.modulate.a = 1.-smoothstep(.68,1.,u)
		number._age = t
		number.scale = Vector2.ONE*1.32
		number.queue_redraw()
	if fx.visible:
		fx.position = Vector2(313,600)
		if slot==8: fx.position += Vector2(120.+sin(t*3.)*38.,cos(t*3.)*40.)
		if slot==4: fx.position += Vector2(-132.+u*335.,-95.)
		fx.scale = Vector2.ONE*(2. if slot==8 else 1.75 if slot==4 else 1.18)
		fx.queue_redraw()
	card.queue_redraw()

func _identity():
	Card.paint(card,hero,model.sprite_frames,Vector2(105,285),416.,t,slot,selected)

func _effect():
	if slot==8: Flair.reticle(fx,hero,selected)
	elif slot==4: Flair.shot(fx,hero)
	else: Flair.paint(fx,selected,hero,Vector2.ZERO,Vector2.RIGHT,fposmod(t,1.4)/1.2)

func _open(index: int):
	page = posmod(index,PAGES.size())
	if page<4: _tab(GROUPS[page][0])
	else: _reward(31 if page==4 else 34)

func _tab(index: int):
	slot = index
	_select(profile.worn(hero,slot))

func _reward(id: int):
	slot = profile.RANK_SLOT[id]
	if id<=30:
		for i in GROUPS.size():
			if slot in GROUPS[i]: page = i
	_select(id)

func _select(id: int):
	selected = id
	t = 0.
	var outfit: int = selected if slot==0 else profile.worn(hero,0)
	profile.style(model.material,hero,outfit)
	aura.configure(hero,selected if slot==2 else profile.worn(hero,2))
	look.wear(hero,outfit,selected if slot==3 else profile.worn(hero,3))
	model.scale = Vector2.ONE*(.69 if outfit>=15 or aura.style==9 or slot==1 else .81)
	aura.scale = model.scale/.4
	for ghost in ghosts: ghost.scale = model.scale
	fx.visible = id!=0 and (slot in [4,7,8,9,11,12] or slot>=15)
	number.visible = slot==10
	number.style = selected
	board.queue_redraw()
	card.queue_redraw()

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
	var step := 1 if key in [KEY_DOWN,KEY_RIGHT,KEY_D,KEY_E] else -1
	match key:
		KEY_ESCAPE,KEY_TAB,KEY_L: _close()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _open(key-KEY_1)
		KEY_A,KEY_D: _open(page+step)
		KEY_LEFT,KEY_RIGHT,KEY_Q,KEY_E:
			if page>=4: _open(page+step)
			else:
				var group: Array = GROUPS[page]
				_tab(group[posmod(group.find(slot)+step,group.size())])
		KEY_UP,KEY_DOWN:
			if page==4: _reward(31+posmod(selected-31+step,3))
			elif page==5: _reward(34+posmod(selected-34+step,4))
			else:
				var ids: Array = profile.TRACKS[slot]
				_select(ids[posmod(ids.find(selected)+step,ids.size())])
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _equip()
		_: return
	get_viewport().set_input_as_handled()

func _page_rect(i: int) -> Rect2:
	return Rect2(44+255*i,192,246,56)

func _tab_rect(i: int) -> Rect2:
	if page==0: return Rect2(LEFT+238*i,274,227,44)
	return Rect2(LEFT+317*(i%3),274+int(i/3)*51,307,44)

func _row(i: int) -> Rect2:
	if page==4: return Rect2(LEFT,335+i*164,WIDTH,147)
	if page==5: return Rect2(LEFT,327+i*73,WIDTH,66)
	var many: bool = profile.TRACKS[slot].size()>7
	var y := 331 if page==0 else 389
	var h := mini(45,int((832.-y)/profile.TRACKS[slot].size())) if many else 70
	return Rect2(LEFT,y+i*h,WIDTH,h-6)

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
	if BACK.has_point(at): hit = 20
	if APPLY.has_point(at): hit = 21
	for i in PAGES.size():
		if _page_rect(i).has_point(at): hit = 30+i
	if page<4:
		for i in GROUPS[page].size():
			if _tab_rect(i).has_point(at): hit = 40+i
	var count: int = profile.TRACKS[slot].size() if page<4 else 3 if page==4 else 4
	for i in count:
		if _row(i).has_point(at): hit = i
	if Rect2(38,99,1534,75).has_point(at): hit = 50+clampi(roundi((at.x-55.)/50.),0,30)
	_hover(hit)
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if hit==20: _close()
	elif hit==21: _equip()
	elif hit>=50: _reward(hit-50)
	elif hit>=40: _tab(GROUPS[page][hit-40])
	elif hit>=30: _open(hit-30)
	elif hit>=0:
		if page>=4: _reward((31 if page==4 else 34)+hit)
		else: _select(profile.TRACKS[slot][hit])
	if hit>=0 and hit not in [20,21]: MenuAudio.play("page")

func _text(label: String,x: float,y: float,w: float,px: int,col: Color,center := false,led := true):
	var font := Metro.font() if led else ThemeDB.fallback_font
	while px>14 and font.get_string_size(label,0,-1,px).x>w: px -= 1
	board.draw_string(font,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,col)

func _box(r: Rect2,active: bool,hot: bool):
	board.draw_rect(r,Color("37203f") if active else Color("201425"))
	if active or hot: board.draw_rect(r,Metro.WHITE if hot else accent,false,2.)

func _button(rect: Rect2,label: String,on: bool,hot: bool,px := 20):
	board.draw_rect(rect,accent if on else Color("34213a"))
	if hot: board.draw_rect(rect,Color.WHITE,false,2.)
	_text(label,rect.position.x+5,rect.get_center().y+px*.36,rect.size.x-10,px,Metro.INK if on else Metro.WHITE,true)

func _slot_name(index: int) -> String:
	if index==3: return "WEAPON SKIN"
	if index<15: return profile.SLOTS[index]
	return profile.Augments.get_aug(profile.Augments.BY_RIDER[hero][index-15]).name

func _gate(id: int) -> String:
	if id>=46: return Run.archives.GOALS[id-46][0].to_upper()
	if id>=38: return Run.training.CHALLENGES[id-38][0].to_upper()
	if id<=30: return "RANK %02d"%id
	if id<=33: return profile.GOALS[hero][id-31][0].to_upper()
	if id<=36: return "PRESTIGE "+["I","II","III"][id-34]
	return "MASTER ALL SIX RIDERS"

func _paint():
	Metro.frame(board,Rect2(Vector2.ZERO,BASE),18)
	var rank: int = profile.rank(hero)
	var xp: int = profile.points.get(hero,0)
	var next: int = mini(30,rank+1)
	Metro.stop(board,Vector2(61,59),accent,15)
	_text("MASTERY   /   "+Run.CHARACTERS[hero].name.to_upper(),98,72,626,36,Metro.WHITE)
	_button(BACK,"ESC  BACK",false,hover==20)
	_text("RANK  %02d"%rank,766,68,200,26,accent.lightened(.24))
	var desc := "%d XP   /   MAX RANK"%xp if rank==30 else "%d / %d XP"%[xp,profile.XP[next]]
	if hover>50: desc = "R%02d   /   "%(hover-50)+profile.title(hero,profile.RANK_SLOT[hover-50],hover-50).to_upper()
	_text(desc,975,67,377,22,Metro.WHITE,true)
	var fraction: float = 0. if rank==30 else float(xp-profile.XP[rank])/(profile.XP[next]-profile.XP[rank])
	board.draw_line(Vector2(55,119),Vector2(1555,119),Color("473749"),5)
	board.draw_line(Vector2(55,119),Vector2(55+(rank+fraction)*50.,119),accent,5)
	for i in 31:
		var x := 55.+i*50.
		var tint := accent if i<=rank else Color("745772")
		Metro.stop(board,Vector2(x,119),Metro.WHITE if hover==50+i else tint,13 if i==rank or hover==50+i else 10 if i%5==0 else 7)
		_text("%02d"%i,x-24,162,48,18,Metro.WHITE if i<=rank or i==selected else DIM,true)
	for i in PAGES.size():
		_button(_page_rect(i),str(i+1)+"  "+PAGES[i],page==i,hover==30+i,21)
	Metro.frame(board,Rect2(44,268,536,635),11)
	for i in range(14,0,-1): board.draw_circle(Vector2(313,590),i*17,Color(accent,.013))
	for i in 9:
		var y := 730.+i*i*1.55
		board.draw_line(Vector2(57,y),Vector2(566,y),Color(accent,.18),2)
	board.draw_set_transform(Vector2(313,785),0,Vector2(1,.22))
	board.draw_circle(Vector2.ZERO,161,Color(accent,.12))
	board.draw_arc(Vector2.ZERO,161,0,TAU,80,accent,6)
	board.draw_set_transform(Vector2.ZERO)
	_text(profile.title(hero,slot,selected).to_upper(),65,875,496,26,Metro.WHITE,true)
	if page==4: _challenges()
	elif page==5: _career()
	else: _items()
	var locked: bool = not profile.owns(hero,selected)
	var current: bool = profile.worn(hero,slot)==selected
	board.draw_rect(APPLY,Color("35273e") if locked or current else Metro.PINK)
	if hover==21: board.draw_rect(APPLY,Color.WHITE,false,2)
	var action: String = "LOCKED   /   "+_gate(selected) if locked else ("EQUIPPED" if current else "ENTER   /   EQUIP "+profile.SLOTS[slot])
	_text(action,LEFT,880,WIDTH,24,DIM if locked or current else Metro.INK,true)
	_text("Kills +5    /    Round clears +25    /    Rivals +50    /    Districts +75    /    Bosses +150    /    Challenges +300 XP",45,941,1520,21,Metro.WHITE,true,false)
	var hint := "A / D   Page       Left / right   Category       Up / down   Preview       Enter   Equip       Esc   Back"
	if profile.save_error: hint = "Save unavailable. Progress is temporary."
	_text(hint,45,972,1520,19,Color("ff7979") if profile.save_error else DIM,true,false)

func _items():
	for i in GROUPS[page].size():
		var index: int = GROUPS[page][i]
		_button(_tab_rect(i),_slot_name(index),slot==index,hover==40+i,19)
	var ids: Array = profile.TRACKS[slot]
	for i in ids.size():
		var id: int = ids[i]
		var r := _row(i)
		var worn: bool = profile.worn(hero,slot)==id
		var owned: bool = profile.owns(hero,id)
		_box(r,id==selected,hover==i)
		Metro.stop(board,Vector2(655,r.get_center().y),profile.hue(hero,id),9)
		var y := r.get_center().y+7.
		var label: String = profile.title(hero,slot,id).to_upper()
		_text(label,687,y,552,21,Metro.WHITE if owned else DIM)
		_text("EQUIPPED" if worn else "OWNED" if owned else _gate(id),1240,y,308,18,MINT if worn else DIM,true)
	if ids.size()<=3:
		var hint := "Select any rank above to preview its reward."
		if page==2:
			_text(_slot_name(slot),LEFT,633,WIDTH,28,accent.lightened(.18),true)
			hint = "This animation plays when you cast the augment."
			var spell: String = profile.Augments.BY_RIDER[hero][slot-15]
			_text(profile.Augments.get_aug(spell).desc,LEFT,668,WIDTH,20,Metro.WHITE,true,false)
		if slot==11: hint = "Plays when you win a 50-round run."
		if slot==12: hint = "Plays when you enter a round."
		if slot in [5,6,13,14]: hint = "Your rider card appears above your health bar."
		_text(hint,LEFT,708,WIDTH,21,DIM,true,false)

func _challenges():
	_text("RIDER CHALLENGES",LEFT,308,520,26,Metro.WHITE)
	_text("+300 XP EACH",1245,307,320,21,accent,true)
	for i in 3:
		var goal: Array = profile.GOALS[hero][i]
		var total: int = goal[2]
		var n: int = profile.stat(hero,"c"+str(i))
		var r := _row(i)
		var y := r.position.y
		var ink := MINT if n>=total else accent
		_box(r,selected==31+i,hover==i)
		_text(goal[0].to_upper(),650,y+37,545,24,Metro.WHITE)
		_text(goal[1],650,y+74,720,20,DIM,false,false)
		_text(profile.SLOTS[profile.RANK_SLOT[31+i]]+"   /   "+profile.title(hero,profile.RANK_SLOT[31+i],31+i).to_upper(),650,y+107,710,18,ink)
		_text("COMPLETE" if n>=total else "%d / %d"%[n,total],1318,y+38,218,20,ink,true)
		board.draw_rect(Rect2(650,y+123,886,7),Color("493456"))
		if n: board.draw_rect(Rect2(650,y+123,886.*n/total,7),ink)

func _career():
	_text("PRESTIGE",LEFT,305,295,26,Metro.WHITE)
	_text("Reach rank 30 to claim your milestones." if profile.rank(hero)<30 else "All three milestones count toward Neon Legend.",910,304,650,20,DIM,true,false)
	var count := 0
	for rider in profile.SIGNATURE:
		if profile.complete(rider): count += 1
	for i in 4:
		var r := _row(i)
		var y := r.position.y+41
		var earned: bool = profile.owns(hero,34+i)
		_box(r,selected==34+i,hover==i)
		var done: bool = profile.feat(hero,i) if i<3 else profile.legend
		Metro.stop(board,Vector2(654,y-8),MINT if done else DIM,10)
		_text(["I","II","III","ALL"][i],681,y,74,19,Metro.WHITE)
		_text(profile.PRESTIGE[i] if i<3 else "Fully master all six riders  (%d / 6)"%count,764,y,384,20,Metro.WHITE,false,false)
		_text(["ANIMATED NAMEPLATE","CHAMPION OUTFIT","CORRUPTED OUTFIT","NEON LEGEND"][i],1155,y,386,19,MINT if earned else DIM,true)
	var labels := ["RUNS","WINS","KILLS","BOSSES","RIVALS","DISTRICTS","ROUNDS","DAMAGE","CRITS","CASTS","BEST ROUND","ARCHITECT"]
	for i in labels.size():
		var key: String = profile.STATS[i] if i<11 else "architect"
		var x := LEFT+(i%4)*236.
		var y := 666.+int(i/4)*62.
		_text(labels[i],x,y,230,16,DIM,true)
		_text(str(profile.stat(hero,key)),x,y+26,230,21,Metro.WHITE,true)
