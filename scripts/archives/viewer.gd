extends CanvasLayer
## The archive is only loaded from the main menu. Draw on input so an open
## page never competes with city rendering, and browse saved data offline.
signal closed
const Metro = preload("res://scripts/metro_ui.gd")
const Card = preload("res://scripts/effects/mastery_card.gd")
const DB = preload("res://scripts/archives/library.gd")
const City = preload("res://scripts/archives/city.gd")
const Events = preload("res://scripts/run/city_events.gd").EVENTS
const Grades = preload("res://scripts/neon_flow.gd").GRADE
const SIZE := Vector2(1760,1000)
const TABS := ["Run history","Build archive","Damage","Riders","Enemies","City history","Records","Compare"]
const PINK := Metro.PINK
const WHITE := Metro.WHITE
const CYAN := Color("5feaff")
const GOLD := Color("ffd774")
const MINT := Color("71faba")
const MUTED := Color("c7bbd9")
const LINE := Color("473354")
const PANEL := Color("201630")
const SHADE := Color("110d21")
const RESULT := {"Won":MINT,"Lost":PINK,"Abandoned":MUTED}
const MAP := Rect2(50,310,1090,522)
const SLIDER := Rect2(80,852,1020,52)
const DIMS := [["round","Round reached"],["seconds","Combat time"],["damage","Total damage"],["dps","Average DPS"],["peak","Peak DPS"],["kills","Eliminations"],["taken","Damage taken"],["healing","Healing"],["accuracy","Accuracy %"],["bosses","Bosses defeated"],["scrap","Scrap earned"],["sets","Peak full sets"],["combos","Cell combinations"]]
var board := Control.new()
var editor := LineEdit.new()
var db
var font: Font
var actions := []
var cursor := Vector2(-1,-1)
var tab := 0
var page := 0
var pages := 1
var row := {}
var current := {}
var other := {}
var selected := ""
var filter := 0
var section := 0
var faces := {}
var city := City.new()
var at := 1
var dragging := false
var arena := false
var chosen := ""
var tooltip := ""
var message := ""
var compare_pick := ""
var launching := false
var pin := {}
var strip := Node2D.new()
var pulse := 0.

func _ready():
	layer = 114
	db = Run.archives
	if db.error and db.path: db.save()
	font = Metro.font()
	add_child(board)
	board.size = SIZE
	board.draw.connect(_draw)
	board.add_child(strip)
	strip.draw.connect(_lights)
	board.add_child(editor)
	editor.hide()
	editor.max_length = 32
	editor.add_theme_font_size_override("font_size",28)
	editor.placeholder_text = "Enter a build name"
	editor.position = Vector2(535,453)
	editor.size = Vector2(690,66)
	editor.text_submitted.connect(_rename)
	get_viewport().size_changed.connect(_fit)
	_fit()
	if db.entries:
		_select(db.entries.front().id)
		if db.entries.size()>1: other = db.entries[1]
	_open(0)

func _fit():
	var vp := get_viewport().get_visible_rect().size
	board.scale = Vector2.ONE*minf(vp.x/1812.,vp.y/1052.)
	board.position = (vp-SIZE*board.scale)*.5

# Animate a tiny overlay independently from the much larger map drawing.
func _process(dt):
	var previous := int(pulse*24.)
	pulse += dt
	if previous!=int(pulse*24.): strip.queue_redraw()

func _lights():
	for i in 2:
		var ink := PINK if i==0 else CYAN
		var dir := 1. if i==0 else -1.
		var x := 880.+dir*(fposmod(pulse*.19,1.)-.5)*1510.
		var p := Vector2(x,17 if i==0 else 983)
		for j in 4:
			strip.draw_line(p-Vector2(dir*(j+1)*21.,0),p-Vector2(dir*j*21.,0),Color(ink,.84-j*.19),3.)
		strip.draw_circle(p,3.2,WHITE)

func _exit_tree():
	city.pen.view = null
	city.pen.terrain = null

func _select(id: int):
	current = {}
	row = {}
	for entry in db.entries:
		if entry.id!=id: continue
		current = entry
		row = db.fetch(id)
		at = entry.round
		arena = false
		pin = {}
		return
	message = "This run has rotated out of the last 100. Its lifetime record is preserved."

func _open(index: int):
	tab = posmod(index,TABS.size())
	page = 0
	pages = 1
	section = 0
	filter = 0
	pin = {}
	message = ""
	compare_pick = ""
	selected = current.get("hero",Run.CHARACTERS.keys()[0]) if tab==3 else ""
	board.queue_redraw()

func _change(index: int):
	page = clampi(index,0,pages-1)
	if tab==4: selected = ""

func _jump(id: int,index: int):
	_open(index)
	_select(id)

func _favorite(id: int):
	db.favorite(id)
	if not db.entries.has(current):
		if db.entries: _select(db.entries.front().id)
		else:
			row = {}
			current = {}
	if not db.entries.has(other): other = {}

func _edit():
	editor.text = current.title
	editor.show()
	editor.grab_focus()
	editor.select_all()

func _rename(title: String):
	db.rename_build(current.id,title)
	editor.hide()
	board.queue_redraw()

func _train(boss := ""):
	if launching: return
	var hero: String = row.hero if row else Run.CHARACTERS.keys()[0]
	if boss and not Run.training.eligible_boss(boss): return
	launching = true
	Run.training.enter(hero)
	if row: Run.training.kit = row.build.duplicate(true)
	if boss:
		Run.training.cfg.area = 4
		Run.training.cfg.boss = boss
	MenuAudio.play("start")
	get_tree().change_scene_to_file.call_deferred("res://scenes/levels/simulation.tscn" if boss else "res://scenes/levels/training.tscn")

func _scrub():
	at = 1+roundi(clampf((cursor.x-SLIDER.position.x)/SLIDER.size.x,0.,1.)*(row.round-1))
	arena = false
	pin = {}

func _input(event):
	if launching: return
	if event is InputEventKey and event.pressed:
		if editor.visible:
			if event.keycode!=KEY_ESCAPE: return
			editor.hide()
		else:
			match event.keycode:
				KEY_ESCAPE,KEY_H:
					if compare_pick: _open(7)
					else:
						closed.emit()
						queue_free()
				KEY_T:
					if tab in [0,1,2,5] and row: _train()
				KEY_RIGHT: _open(tab+1)
				KEY_LEFT: _open(tab-1)
				KEY_PAGEUP: _change(page-1)
				KEY_PAGEDOWN: _change(page+1)
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8: _open(event.keycode-KEY_1)
		get_viewport().set_input_as_handled()
		board.queue_redraw()
	if not event is InputEventMouse: return
	cursor = board.get_global_transform_with_canvas().affine_inverse()*event.position
	if editor.visible and editor.get_rect().has_point(cursor): return
	if event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed and tab==5 and row and SLIDER.grow(8).has_point(cursor)
			if event.pressed and not dragging:
				for i in range(actions.size()-1,-1,-1):
					var item: Array = actions[i]
					if item[0].has_point(cursor):
						message = ""
						item[1].call()
						break
		elif event.pressed and not editor.visible:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: _change(page-1)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: _change(page+1)
	if dragging: _scrub()
	board.queue_redraw()

func label(x: float,y: float,s,px := 20,ink := WHITE,w := 0.,center := false):
	var string := str(s)
	if w>0:
		while px>13 and font.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-4: px -= 1
	board.draw_string(font,Vector2(x,y),string,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w if w else -1.,px,ink)

func _box(r: Rect2,active := false,col := CYAN):
	board.draw_rect(r,Color(col,.13) if active else PANEL)
	board.draw_rect(r,col if active else LINE,false,2.)

func hit(r: Rect2,fn: Callable,tip := "") -> bool:
	actions.append([r,fn])
	if not r.has_point(cursor): return false
	if tip: tooltip = tip
	return true

func btn(x,y,w,h,text,action: Callable,active := false,col := CYAN,tip := "",px := 18):
	var r := Rect2(x,y,w,h)
	var lit := hit(r,action,tip) or active
	_box(r,lit,col)
	if active: board.draw_rect(Rect2(x,y+h-4,w,4),col)
	label(x+6,y+h*.5+px*.35,text,px,col if lit else WHITE,w-12,true)

func _face(hero: String,x,y,size: float):
	if not faces.has(hero):
		var f = load(Run.CHARACTERS[hero].frames)
		faces[hero] = f.get_frame_texture("idle_s",0).base_texture
	var r := Rect2(x,y,size,size)
	var tint: Color = Run.CHARACTERS[hero].accent
	board.draw_rect(r,Color(tint,.14))
	board.draw_texture_rect_region(faces[hero],r,Card.HEAD[hero])
	board.draw_rect(r,tint,false,2.)

func _name(hero) -> String:
	return Run.CHARACTERS[hero].name.to_upper()

func _title(entry: Dictionary) -> String:
	return "#%04d    "%entry.id+(entry.title.to_upper() if entry.title else _name(entry.hero))

func _metric(x,y,w,title,amount,col := WHITE):
	label(x,y,title.to_upper(),15,MUTED,w)
	label(x,y+36,amount,27,col,w)

func _bar(x,y,w,n: float,col: Color):
	board.draw_rect(Rect2(x,y,w,7),LINE)
	board.draw_rect(Rect2(x,y,w*clampf(n,0.,1.),7),col)

func _paginate(total: int,per: int) -> int:
	pages = maxi(1,ceili(total/float(per)))
	page = clampi(page,0,pages-1)
	return page*per

func _draw():
	actions.clear()
	tooltip = ""
	pages = 1
	board.draw_rect(Rect2(-4500,-4500,10000,10000),Color("080611ef"))
	Metro.frame(board,Rect2(Vector2.ZERO,SIZE),18)
	for i in 3:
		board.draw_line(Vector2(53+i*14,88),Vector2(74+i*14,42),Metro.ROUTE[i],8.)
	label(130,84,"NEON ARCHIVES",42,PINK)
	label(636,61,"CAMPAIGN LOG    /    "+str(db.lifetime.runs)+" RUNS",18,CYAN,557)
	label(636,95,DB.number(db.lifetime.kills)+" ELIMINATIONS    /    "+DB.number(db.lifetime.scrap)+" SCRAP",16,MUTED,586)
	btn(1239,42,285,58,("NEW   /   " if db.last_awards else "")+"AWARDS   %02d / 10"%db.awards.size(),func():
		_open(6)
		section = 1,tab==6 and section==1,GOLD)
	btn(1544,42,165,58,"ESC   BACK",func():
		closed.emit()
		queue_free(),false,PINK)
	for i in 8:
		btn(47+i*209,133,201,58,TABS[i].to_upper(),_open.bind(i),tab==i,Metro.ROUTE[i%6])
	if tab in [1,2,5] and row:
		label(52,250,_title(current),26,WHITE,535)
		label(602,250,"ROUND %02d    /    %s    /    %s"%[row.round,row.outcome.to_upper(),DB.clock(row.seconds)],19,RESULT[row.outcome],534)
		btn(1168,210,244,56,"CHANGE RUN",_open.bind(0))
		btn(1427,210,284,56,"TEST BUILD   [T]",_train.bind(""),false,MINT)
	if not row and tab in [1,2,5]: _empty()
	else:
		match tab:
			0: _history()
			1: _build()
			2: _damage()
			3: _riders()
			4: _enemies()
			5: _city()
			6: _records()
			7: _compare()
	board.draw_line(Vector2(47,914),Vector2(1710,914),LINE,2.)
	var info: String = db.error if db.error else message if message else tooltip if tooltip else "1-8   SECTIONS     /     MOUSE WHEEL   PAGES     /     ESC   MAIN MENU"
	label(51,959,info,17,GOLD if db.error or message else MUTED,1290)
	if pages>1:
		btn(1355,926,112,49,"PREV",_change.bind(page-1))
		label(1467,959,"%d / %d"%[page+1,pages],18,CYAN,125,true)
		btn(1592,926,118,49,"NEXT",_change.bind(page+1))
	if editor.visible:
		actions.clear()
		board.draw_rect(Rect2(0,0,SIZE.x,SIZE.y),Color("070310ea"))
		Metro.frame(board,Rect2(477,340,805,315),18)
		label(536,418,"NAME THIS BUILD",26,PINK)
		btn(535,552,316,58,"CANCEL",editor.hide)
		btn(886,552,337,58,"SAVE",func(): _rename(editor.text),true,MINT)

func _empty():
	for i in 6:
		_face(Run.CHARACTERS.keys()[i],435+i*153,358,121)
	label(60,580,"YOUR FIRST RUN STARTS THE ARCHIVE",32,CYAN,1640,true)
	label(60,644,"Finish a run or return to the menu during a campaign. Training stays separate.",20,MUTED,1640,true)
	btn(652,736,452,64,"VIEW ACHIEVEMENTS",func():
		_open(6)
		section = 1,true,GOLD)

func _pick(entry: Dictionary):
	if compare_pick:
		if compare_pick=="A": _select(entry.id)
		else: other = entry
		_open(7)
	else: _select(entry.id)

func _history():
	if not db.entries: return _empty()
	var entries: Array = db.entries if not filter else db.entries.filter(func(r):return r.star if filter==1 else r.outcome=="Won")
	label(51,246,"SELECT RUN "+compare_pick if compare_pick else "RECENT RUNS",24,CYAN)
	for i in 3:
		btn(394+i*185,209,177,52,["ALL","FAVORITES","WINS"][i],func():
			filter = i
			page = 0,filter==i,GOLD)
	var first := _paginate(entries.size(),7)
	if not entries: label(58,388,"No matching runs yet.",20,MUTED)
	for i in mini(7,entries.size()-first):
		var entry: Dictionary = entries[first+i]
		var y := 282+i*89
		var r := Rect2(49,y,895,80)
		_box(r,hit(r,_pick.bind(entry)) or entry==current,RESULT[entry.outcome])
		_face(entry.hero,62,y+9,62)
		label(145,y+32,_title(entry),21,WHITE,353)
		label(145,y+62,entry.stamp,16,MUTED,323)
		label(505,y+32,entry.outcome.to_upper(),19,RESULT[entry.outcome],183)
		label(505,y+63,"ROUND %02d / 50"%entry.round,15,MUTED)
		label(702,y+32,DB.clock(entry.seconds),19,CYAN,132)
		label(702,y+62,DB.number(entry.kills)+" KILLS",15,MUTED,142)
		btn(858,y+14,71,52,"FAV",_favorite.bind(entry.id),entry.star,GOLD,"Keep a run permanently, even after 100 newer runs.")
	if not row: return
	_box(Rect2(974,215,735,682))
	_face(row.hero,1006,246,106)
	label(1140,280,_name(row.hero),30,Run.CHARACTERS[row.hero].accent,533)
	label(1140,319,_title(current),19,WHITE,533)
	label(1140,349,("DEFEATED BY   "+row.cause if row.cause else row.outcome).to_upper(),16,RESULT[row.outcome],524)
	var stats := [["Damage",DB.number(row.damage)],["Bosses",row.bosses],["Flow",Grades[row.flow] if row.flow else "--"],["Kills",DB.number(row.kills)],["Scrap earned",DB.number(row.scrap)],["City blocks",row.city.blocks.size()]]
	for i in 6: _metric(1009+(i%3)*221,405+int(i/3.)*87,207,stats[i][0],stats[i][1],CYAN if i%3==0 else WHITE)
	label(1009,588,"FINAL KIT    /    %d CHIPS    +    %d GOLD"%[row.build.chips.size(),row.build.gold.size()],18,GOLD)
	label(1009,629,Run.EqDB.get_eq(row.build.equipment).name+"    LV "+str(row.build.gear),20,WHITE,650)
	label(1009,669,"   /   ".join(row.build.augments.map(func(id):return Run.AugDB.get_aug(id).name if id else "-")),17,MUTED,652)
	for i in 3: btn(1007+i*224,716,210,59,["BUILD","DAMAGE","CITY"][i],_open.bind([1,2,5][i]))
	btn(1007,797,324,65,"TEST IN TRAINING",_train.bind(""),true,MINT)
	btn(1345,797,322,65,"COMPARE RUNS",_open.bind(7),false,PINK)

func _build():
	var b: Dictionary = row.build
	_box(Rect2(48,290,593,604))
	label(79,338,"FINAL LOADOUT",23,PINK)
	btn(436,304,177,51,"RENAME",_edit)
	var form: String = Run.PrestigeDB.FORMS[b.prestige][0] if b.prestige else "Base form"
	label(79,401,form.to_upper()+("    /    TRANSCENDENT" if b.transcend else ""),22,GOLD,532)
	label(79,448,Run.EqDB.get_eq(b.equipment).name+"   /   LEVEL "+str(b.gear),20,CYAN,530)
	for i in b.augments.size():
		var id = b.augments[i]
		if not id: continue
		label(80,504+i*46,"0%d    "%(i+1)+Run.AugDB.get_aug(id).name,18,WHITE,354)
		if b.upgrades.has(id): label(445,504+i*46,"UPGRADED",16,GOLD,171)
	label(80,715,"COLOR TIERS",16,MUTED)
	for i in 6:
		var hue = Run.training.HUES[i]
		var col := Run.ChipDB.ink(hue).lightened(.23)
		Metro.stop(board,Vector2(107+i*90,755),col,12)
		label(126+i*90,762,str(b.tiers.get(hue,0)),18,col)
	label(80,820,"FOCUS    /    "+(str(b.focus).to_upper() if b.focus else "NONE"),18,WHITE)
	btn(78,836,532,44,"FAVORITED" if current.star else "FAVORITE THIS BUILD",_favorite.bind(row.id),current.star,GOLD)
	for i in 3:
		btn(672+i*349,290,335,55,["MICROCHIPS","SET BONUSES","SKILL TREE"][i],_section.bind(i),section==i)
	var cells := []
	if section==0:
		for id in b.gold:
			var g: Array = Run.Gold.ITEMS[id]
			cells.append([g[0],"LEGENDARY",GOLD,g[2]])
		var stack := {}
		for id in b.chips: stack[id] = stack.get(id,0)+1
		for id in stack:
			var chip: Dictionary = Run.ChipDB.get_chip(id)
			if not chip: continue
			var note: String = Run.ChipDB.description(chip,stack[id])+"  "+chip.get("bad","")
			if id=="capacitor": note += "   Slots "+str(b.capacitors.map(func(n): return n+1))
			cells.append([chip.name,"X"+str(stack[id]),Run.ChipDB.ink(chip.color).lightened(.2),note])
	elif section==1:
		for id in b.sets:
			var n: int = b.sets[id]
			if n<2: continue
			var set_data: Array = Run.Sets.ALL[id]
			cells.append([set_data[0],"%d / 3"%n,MINT if n==3 else CYAN,set_data[2]+("   /   "+set_data[3] if n==3 else "")])
	else:
		for branch in Run.CHARACTERS[row.hero].passives:
			for i in Run.skills.SIZE:
				if Run.skills.key_for(branch,i) in b.skills:
					cells.append([Run.skills.title(branch,i),branch.capitalize(),CYAN,Run.skills.description(branch,i)])
	var start := _paginate(cells.size(),16)
	if not cells: label(676,460,["No chips installed.","No set bonuses active.","No skill points assigned."][section],21,MUTED)
	for i in mini(16,cells.size()-start):
		var item: Array = cells[start+i]
		var x := 672+int(i%2)*524
		var y := 370+int(i/2.)*65
		var r := Rect2(x,y,505,56)
		var over := r.has_point(cursor)
		if over: tooltip = item[3]
		_box(r,over,item[2])
		Metro.stop(board,Vector2(x+25,y+28),item[2],9.)
		label(x+48,y+36,item[0].to_upper(),17,WHITE,304)
		label(x+352,y+35,item[1],15,item[2],149,true)

func _section(i: int):
	page = 0
	section = i
	selected = ""

func _damage():
	var stats := [["Damage",DB.number(row.damage)],["Average DPS","%.1f"%row.dps],["Peak DPS","%.1f"%row.peak],
		["Largest hit","%.1f"%row.biggest],["Critical hits","%.1f%%"%(100.*row.crits/maxi(1,row.hits))],["Accuracy","%.1f%%"%row.accuracy],
		["HP lost",DB.number(row.taken)],["Prevented",DB.number(row.prevented)],["Healing",DB.number(row.healing)],["Shield gained",DB.number(row.shields)]]
	for i in stats.size():
		_metric(55+(i%5)*334,305+int(i/5.)*77,303,stats[i][0],stats[i][1],CYAN if i<6 else MINT)
	label(55,477,"DAMAGE PER ROUND",21,PINK)
	var rect := Rect2(58,509,747,316)
	var highest := 1.
	for pt in row.points: highest = maxf(highest,pt.damage)
	_graph(rect,row.points,highest,CYAN)
	label(60,872,"Round 1",17,MUTED)
	label(389,872,"High   "+DB.number(highest),17,GOLD)
	label(652,872,"Round "+str(row.round),17,MUTED)
	btn(858,440,408,51,"SOURCES",_section.bind(0),section==0)
	btn(1281,440,423,51,"CATEGORIES",_section.bind(1),section==1)
	var list: Array = row.rows
	if section==1:
		var totals := {}
		for r in row.rows:
			if not totals.has(r.category): totals[r.category] = {"label":r.category,"category":r.category,"damage":0.}
			totals[r.category].damage += r.damage
		list = totals.values()
		list.sort_custom(func(a,b):return a.damage>b.damage)
	var first := _paginate(list.size(),7)
	for i in mini(7,list.size()-first):
		var item: Dictionary = list[first+i]
		var y := 530+i*55
		var ratio: float = item.damage/maxf(.001,row.damage)
		var color: Color = Metro.ROUTE[(first+i)%6]
		label(864,y,item.label.to_upper(),18,WHITE,357)
		if not section: label(1228,y,item.category,14,color,134)
		label(1375,y,DB.number(item.damage),19,WHITE,171,true)
		label(1563,y,"%.1f%%"%(ratio*100),19,color,135,true)
		_bar(863,y+11,833,ratio,color)
	if not list: label(880,580,"No damage recorded",20,MUTED)
	if not tooltip: tooltip = "Peak DPS uses a rolling second. Prevented damage includes armor and shield absorption. Hover over a round for details."

func _graph(rect: Rect2,points: Array,high: float,col: Color):
	board.draw_rect(rect,SHADE)
	for i in 5:
		var y := rect.position.y+rect.size.y*i*.25
		board.draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),LINE,1.)
	var w := rect.size.x/maxi(1,points.size())
	for i in points.size():
		var pt: Dictionary = points[i]
		var x := rect.position.x+w*i
		var over := Rect2(x,rect.position.y,w,rect.size.y).has_point(cursor)
		if over: tooltip = "Round %d    /    %s damage    /    %.1f DPS    /    %s"%[pt.round,DB.number(pt.damage),pt.damage/maxf(.001,pt.seconds),DB.clock(pt.seconds)]
		var h: float = maxf(2.,rect.size.y*pt.damage/high)
		board.draw_rect(Rect2(x+1,rect.end.y-h,maxf(1.,w-2),h),GOLD if over else col if pt.cleared else PINK)

func _top(items: Dictionary) -> String:
	var best := ""
	for key in items:
		if not best or items[key]>items[best]: best = key
	return best if best else "--"

func _riders():
	for pair in [[68,"RIDER"],[496,"RUNS"],[660,"WINS"],[833,"WIN RATE"],[1080,"BEST ROUND"],[1368,"DAMAGE"]]: label(pair[0],246,pair[1],17,MUTED)
	var index := 0
	for id in Run.CHARACTERS:
		var h: Dictionary = db.riders.get(id,{})
		var y := 272+index*74
		var r := Rect2(50,y,1656,66)
		var color: Color = Run.CHARACTERS[id].accent
		_box(r,hit(r,func(): selected = id) or id==selected,color)
		_face(id,66,y+7,52)
		label(150,y+41,_name(id),21,color,310)
		label(496,y+41,h.get("runs",0),22)
		label(660,y+41,h.get("wins",0),22)
		label(833,y+41,"%.1f%%"%(100.*h.wins/h.runs) if h else "--",22,MINT)
		label(1080,y+41,h.get("round",0),22)
		label(1368,y+41,DB.number(h.get("damage",0)),21,WHITE,305)
		index += 1
	if not db.riders.has(selected):
		label(60,805,"Play a campaign with this rider to start recording stats.",20,MUTED)
		return
	var h: Dictionary = db.riders[selected]
	var spells := {}
	for id in h.augments: spells[Run.AugDB.get_aug(id).name] = float(h.augments[id][1])/h.augments[id][0]
	var best := _top(spells)
	_metric(65,766,326,"Favorite weapon",_top(h.weapons),CYAN)
	_metric(420,766,432,"Best augment win rate",best+("   %.0f%%"%(100.*spells[best]) if spells else ""),MINT)
	_metric(891,766,346,"Top cause of death",_top(h.causes),PINK)
	_metric(1274,766,381,"Highest damage",DB.number(h.best),GOLD)
	label(65,874,"%s KILLS     /     %s BOSS KILLS     /     %s COMBAT TIME"%[DB.number(h.kills),DB.number(h.bosses),DB.clock(h.seconds)],19,WHITE)
	btn(1250,837,450,57,"BEST BUILD    #%04d"%h.best_id,_jump.bind(h.best_id,1))

func _enemies():
	var groups := ["All","Enemy","Elite","Rival","Boss"]
	for i in 5: btn(50+i*211,216,198,56,["ALL","REGULAR","ELITES","RIVALS","BOSSES"][i],_section.bind(i),i==section)
	var ids: Array = db.enemies.keys().filter(func(k):return not section or db.enemies[k].group==groups[section])
	ids.sort_custom(func(a,b):return db.enemies[a].name<db.enemies[b].name)
	var first := _paginate(ids.size(),18)
	if not ids:
		label(60,388,"No encounters recorded in this category.",21,MUTED)
		return
	if selected not in ids: selected = ids[first]
	for i in mini(18,ids.size()-first):
		var key = ids[first+i]
		var foe: Dictionary = db.enemies[key]
		var color: Color = [MUTED,CYAN,GOLD,PINK,MINT][groups.find(foe.group)]
		var x := 50+(i%2)*526
		var y := 302+int(i/2.)*66
		var r := Rect2(x,y,511,56)
		_box(r,hit(r,func():selected = key) or key==selected,color)
		Metro.stop(board,Vector2(x+27,y+27),color,8)
		label(x+52,y+35,foe.name.to_upper(),17,WHITE,297)
		label(x+357,y+35,"%d KILLS"%foe.kills,16,color,140,true)
	_box(Rect2(1120,219,586,675))
	var enemy: Dictionary = db.enemies[selected]
	label(1157,277,enemy.group.to_upper(),18,GOLD)
	label(1157,338,enemy.name.to_upper(),30,CYAN,517)
	var list := [["Encountered",enemy.seen],["Defeated",enemy.kills],["Deaths to",enemy.deaths],
		["Damage received",DB.number(enemy.damage)],["Fastest kill","%.2f s"%enemy.best if enemy.best else "--"],
		["Avg time to kill","%.2f s"%(enemy.time/enemy.kills) if enemy.kills else "--"],["Flawless kills",enemy.flawless]]
	for i in list.size():
		label(1159,411+i*54,list[i][0].to_upper(),17,MUTED)
		label(1472,411+i*54,list[i][1],20,WHITE,187,true)
	if enemy.group=="Boss" and Run.training.eligible_boss(selected):
		btn(1157,803,510,57,"OPEN BOSS CHAMBER",_train.bind(selected),true,PINK,"Practice with the build from your selected run.")

func _step(value: int):
	at = clampi(value,1,row.round)
	arena = false
	pin = {}

func _city():
	_box(MAP)
	var data: Dictionary = row.city
	city.paint(board,MAP,data,at,row.round,arena)
	var block: Dictionary = pin
	for i in range(city.regions.size()-1,-1,-1):
		var zone: Array = city.regions[i]
		if Geometry2D.is_point_in_polygon(cursor,zone[0]):
			block = zone[1]
			hit(MAP,func(): pin = zone[1],"Click to keep this block selected. Drag the timeline to replay expansion.")
			board.draw_colored_polygon(zone[0],Color("fff0bc30"))
			break
	if not block:
		for region in city.regions:
			if region[1].round==at:
				block = region[1]
				break
	label(1169,338,"ROUND %02d    /    %02d"%[at,row.round],25,CYAN)
	btn(1510,302,90,51,"-",_step.bind(at-1))
	btn(1614,302,90,51,"+",_step.bind(at+1))
	var events := []
	for wave in row.history:
		if wave.round!=at: continue
		if wave.get("boss",""): events.append("Boss   /   "+wave.boss.capitalize())
		if wave.get("event",""): events.append(Events.get(wave.event,[wave.event])[0])
		if wave.get("rival",""): events.append("Corrupted "+_name(wave.rival))
	for visit in row.districts:
		if visit.round==at: events.append(visit.name)
	if at==row.round and data.lost: events.append("Defeat   /   "+row.cause)
	if not events: events.append("City patrol")
	for i in events.size(): label(1171,393+i*30,events[i].to_upper(),18,PINK,528)
	if block:
		label(1171,530,block.name.to_upper(),27,GOLD if block.rarity=="Legendary" else WHITE,523)
		label(1171,572,"R%02d    /    %s    /    LEVEL %d"%[block.round,block.rarity.to_upper(),block.level],17,MUTED)
		label(1171,614,block.layout,18,CYAN,522)
		var details := []
		if block.mutation: details.append(DB.Mutations.DATA[block.mutation][0])
		for link in block.links: details.append(DB.Mutations.LINKS[link][0])
		for key in block.combos: details.append(DB.Bonuses.title(key))
		for i in mini(4,details.size()): label(1172,666+i*34,details[i],19,MINT,523)
		if details.size()>4: tooltip = "   /   ".join(details)
		if not details: label(1172,666,"No mutation or combo",17,MUTED)
	if at==row.round and data.arena:
		btn(1172,822,526,58,"RETURN TO CITY" if arena else "VIEW FINAL ARENA",func():
			arena = not arena
			pin = {},true,PINK)
	else: label(1170,861,"HOVER TO INSPECT A BLOCK",17,MUTED)
	var line := SLIDER.get_center().y
	board.draw_line(Vector2(SLIDER.position.x,line),Vector2(SLIDER.end.x,line),LINE,5.)
	for i in row.round:
		var x: float = SLIDER.position.x+SLIDER.size.x*i/maxi(row.round-1,1)
		var pos := Vector2(x,line)
		board.draw_circle(pos,5.,MUTED if i<at else LINE)
		if i+1==at: Metro.stop(board,pos,PINK,14.)
	if not tooltip: tooltip = "Gold   Legendary   /   Violet   Mutation   /   Cyan   Combination   /   Red X   Defeat   /   Drag the timeline to change rounds."

func _records():
	btn(52,217,366,54,"PERSONAL BESTS",_section.bind(0),section==0)
	btn(437,217,400,54,"ACHIEVEMENTS",_section.bind(1),section==1,GOLD)
	if section==1:
		label(938,253,"EQUIP REWARDS IN MASTERY",18,GOLD)
		for i in DB.GOALS.size():
			var r: Array = DB.GOALS[i]
			var p: Vector2i = db.progress(i)
			var earned: bool = i in db.awards
			var x := 52+(i%2)*838
			var y := 301+int(i/2.)*120
			var tint: Color = GOLD if earned else Metro.ROUTE[i%6]
			var rect := Rect2(x,y,817,109)
			_box(rect,earned,GOLD)
			Metro.stop(board,Vector2(x+39,y+49),tint,19)
			if earned: board.draw_circle(Vector2(x+39,y+49),7.,Color.WHITE)
			label(x+85,y+32,r[0].to_upper(),20,tint,466)
			label(x+85,y+60,r[1],16,WHITE,694)
			label(x+85,y+86,r[2]+"   /   "+r[3],16,MUTED,685)
			label(x+573,y+32,"NEW" if i in db.last_awards else "EARNED" if earned else DB.number(p.x)+" / "+DB.number(p.y),17,tint,222,true)
			_bar(x+85,y+97,698,float(p.x)/maxi(1,p.y),tint)
			if rect.has_point(cursor): tooltip = _missing(i)
		return
	label(934,251,"SELECT A RECORD TO OPEN ITS RUN",17,MUTED)
	var i := 0
	for key in DB.RECORDS:
		var x := 52+(i%3)*557
		var y := 305+int(i/3.)*120
		var rec: Dictionary = db.records.get(key,{})
		var rect := Rect2(x,y,536,106)
		_box(rect,not rec.is_empty() and hit(rect,_jump.bind(rec.get("id",0),0)),GOLD)
		label(x+19,y+34,DB.RECORDS[key].to_upper(),18,MUTED,493)
		label(x+19,y+80,DB.value(key,rec.value) if rec else "--",27,GOLD,244)
		if rec: label(x+270,y+78,_name(rec.hero)+"   #%04d"%rec.id,16,CYAN,248)
		i += 1

func _missing(i: int) -> String:
	var names := []
	match i:
		2:
			for id in DB.Diff.BOSS_POOL:
				if id not in db.discovered.bosses: names.append(id.capitalize())
		4:
			for id in DB.Bonuses.PAIRS.keys()+DB.Bonuses.TRIOS.keys():
				if id not in db.discovered.combos: names.append(DB.Bonuses.title(id))
		6:
			for id in Run.Sets.ALL:
				if id not in db.discovered.sets: names.append(Run.Sets.ALL[id][0])
		7:
			for id in Run.CHARACTERS:
				if id not in db.discovered.wins: names.append(_name(id))
		8:
			for id in DB.Mutations.DATA:
				if id not in db.discovered.mutations: names.append(DB.Mutations.DATA[id][0])
			for id in DB.Mutations.LINKS:
				if id not in db.discovered.links: names.append(DB.Mutations.LINKS[id][0])
	return "Remaining    /    "+"   /   ".join(names.slice(0,5)) if names else DB.GOALS[i][1]

func _choose_compare(side: String):
	_open(0)
	compare_pick = side

func _compare():
	if not current: return _empty()
	if other==current:
		for entry in db.entries:
			if entry!=current:
				other = entry
				break
	btn(52,217,801,62,"A    /    "+_title(current),_choose_compare.bind("A"),true,PINK)
	btn(893,217,805,62,"B    /    "+(_title(other) if other else "SELECT RUN"),_choose_compare.bind("B"),true,CYAN)
	if not other or not row:
		label(66,445,"Finish two runs to compare their results.",22,MUTED)
		return
	for i in DIMS.size():
		var key: String = DIMS[i][0]
		var a: float = current.get(key,row.get(key,0))
		var b: float = other.get(key,0.)
		var y := 329.+44*i
		var best_a := a<b if key=="taken" else a>b
		var neutral := key=="seconds" or is_equal_approx(a,b)
		var high := maxf(.001,maxf(a,b))
		label(123,y,"%.1f%%"%a if key=="accuracy" else DB.value(key,a),20,WHITE if neutral or not best_a else GOLD,188,true)
		label(698,y,DIMS[i][1].to_upper(),17,MUTED,363,true)
		label(1453,y,"%.1f%%"%b if key=="accuracy" else DB.value(key,b),20,WHITE if neutral or best_a else GOLD,188,true)
		_bar(350,y-10,317,a/high,PINK)
		_bar(1102,y-10,317,b/high,CYAN)
	tooltip = "Select A or B to change runs. Gold highlights the higher value or lower damage taken. Combat time includes optional fights."
