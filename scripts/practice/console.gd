extends CanvasLayer
## An edit session is a draft. Closing this panel resumes the existing room
## unchanged. Only launching a room replaces the active build and simulation.
const Metro = preload("res://scripts/metro_ui.gd")
const Card = preload("res://scripts/effects/mastery_card.gd")
const Diff = preload("res://scripts/run/difficulty.gd")
const Patterns = preload("res://scripts/run/arena_boss.gd").ROTATIONS
const Events = preload("res://scripts/run/city_events.gd").EVENTS
const Mutations = preload("res://scripts/map/mutations.gd").DATA
const Barrels = preload("res://scripts/effects/barrel_burst.gd").TYPES
const SIZE := Vector2(1740,990)
const PINK := Metro.PINK
const WHITE := Metro.WHITE
const SOFT := Color("c6bdda")
const CYAN := Color("66ebff")
const GOLD := Color("ffcf65")
const MINT := Color("73faba")
const PANEL := Color("241b39")
const LINE := Color("4d3a64")
const HINT := [
	"Land shots on the dummies. The report measures recent DPS, weapon accuracy and time to defeat a target.",
	"Left click adds a copy. Right click removes one. Launch to take this build to the range or choose another area.",
	"Defensive enemies wake on damage or approach. Aggressive enemies start hunting immediately.",
	"Press V at a cyan ring to ride to the pink one. Link different moves within three seconds to keep Flow.",
	"Meet a boss in the city to unlock its chamber. Choose one attack to practice reading its warning.",
	"Paint tiles with left click. Right click erases. Press V to use a vent or rail in the lab.",
	"Preview changes for this visit. Open your loadout with Tab and press L to try mastery cosmetics.",
	"Seed controls the layout. Difficulty estimates one minute of combat per round. Choose a boss to finish the wave.",
	"Fixed encounters use your practice build with assists off. Equip earned titles and medals in Mastery.",
	"Save a loadout or a complete scenario. Compare peak five-second DPS from the range with the recorded build."]
var board := Control.new()
var host
var lab
var cfg: Dictionary
var kit: Dictionary
var page := 0
var trial := 0
var sub := 0
var sheet := 0
var branch := 0
var buttons := []
var cursor := Vector2.ZERO
var hover := ""
var message := ""
var popup := {}
var tick := 0.
var elapsed := 0.
var font: Font
var focus_slot := 0
var trial_boss := ""

func _ready():
	layer = 105
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	lab = Run.training
	if lab.trial_backup:
		cfg = lab.trial_backup.cfg.duplicate(true)
		kit = lab.trial_backup.kit.duplicate(true)
		page = 8
		trial = lab.cfg.trial
		trial_boss = lab.cfg.boss
	else:
		cfg = lab.cfg.duplicate(true)
		kit = lab.capture()
		page = cfg.area
	font = Metro.font()
	add_child(board)
	board.size = SIZE
	board.draw.connect(_draw)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit():
	var vp := get_viewport().get_visible_rect().size
	board.scale = Vector2.ONE*minf(vp.x/1800.,vp.y/1050.)
	board.position = (vp-SIZE*board.scale)*.5

func _process(dt):
	tick -= dt
	elapsed += dt
	if tick<0. and page==8:
		tick = .05
		board.queue_redraw()

func close():
	if host.ended:
		host.retry()
		return
	get_tree().paused = false
	queue_free()

func _input(e):
	if host.leaving: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_F1:
				if popup: popup.clear()
				else: close()
			KEY_F2: host.retry()
			KEY_ENTER,KEY_KP_ENTER:
				if not popup: launch()
			KEY_PAGEUP: tab(posmod(page-1,10))
			KEY_PAGEDOWN: tab(posmod(page+1,10))
		get_viewport().set_input_as_handled()
		board.queue_redraw()
	elif e is InputEventMouse:
		cursor = board.get_global_transform_with_canvas().affine_inverse()*e.position
		if e is InputEventMouseButton and e.pressed:
			get_viewport().set_input_as_handled()
			for i in range(buttons.size()-1,-1,-1):
				var b: Array = buttons[i]
				if not b[0].has_point(cursor): continue
				var action: Callable = b[2] if e.button_index==MOUSE_BUTTON_RIGHT else b[1]
				if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and action.is_valid():
					message = ""
					action.call()
					break
		board.queue_redraw()

func tab(i: int):
	page = i
	if page<8: cfg.area = page
	popup.clear()
	sub = 0
	sheet = 0
	message = ""

func launch():
	if page==8:
		if trial==6 and not lab.eligible_boss(trial_boss):
			message = "Select a boss you have encountered first."
			return
		lab.stop_trial()
		lab.kit = kit
		lab.cfg = cfg
		lab.start_trial(trial,trial_boss)
	else:
		if cfg.area==4 and not lab.eligible_boss(cfg.boss):
			message = "Select a boss you have encountered first."
			return
		lab.stop_trial()
		lab.cfg = cfg
		lab.kit = kit
	host.launch()

func label(x: float,y: float,s: String,px := 20,color := WHITE,w := 0.,center := false):
	if w>0:
		while px>12 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-8: px -= 1
	board.draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w if w else -1.,px,color)

func hit(r: Rect2,fn: Callable,tip := "",right := Callable()) -> bool:
	buttons.append([r,fn,right])
	var over := r.has_point(cursor)
	if over and tip: hover = tip
	return over

func btn(x: float,y: float,w: float,h: float,s: String,fn: Callable,selected := false,col := CYAN,tip := "",right := Callable(),px := 19):
	var rect := Rect2(x,y,w,h)
	var over := hit(rect,fn,tip,right)
	var tint: Color = col if selected or over else LINE
	board.draw_rect(rect,Color(col,.22 if over else .13) if selected or over else PANEL)
	board.draw_rect(rect,tint,false,2.)
	if selected: board.draw_rect(Rect2(x,y,5,h),col)
	label(x+5,y+h*.5+px*.34,s,px,col if selected or over else WHITE,w-10,true)

func pick(x,y,w,title,obj,key,values: Array,names := [],tip := ""):
	label(x,y,title.to_upper(),16,SOFT,w)
	var index := values.find(obj[key])
	var s: String = str(names[index]) if index>=0 and names else str(obj[key]).capitalize()
	if not s: s = "None"
	btn(x,y+12,w,54,s+"   +",func(): popup = {"title":title,"obj":obj,"key":key,"values":values,"names":names,"offset":0},false,CYAN,tip,func(): choose(obj,key,values[posmod(index-1,values.size())]),21)

func choose(obj,k,value):
	if k=="boss":
		cfg.attack = ""
		if cfg.second==value: cfg.second = ""
	if k=="hero" and obj.hero!=value:
		var next = lab.starter(value)
		for prop in ["chips","gold","tiers","capacitors"]: next[prop] = kit[prop]
		kit = next
		branch = 0
	elif k=="trial_boss": trial_boss = value
	else: obj[k] = value
	if k=="count": cfg.elite = mini(cfg.elite,cfg.count)
	popup.clear()

func _popup():
	buttons.clear()
	board.draw_rect(Rect2(-4000,-4000,10000,10000),Color("090615da"))
	Metro.frame(board,Rect2(220,105,1300,785),18)
	label(270,180,popup.title.to_upper(),32,PINK)
	btn(1300,135,162,56,"CLOSE",func(): popup.clear())
	var offset: int = popup.offset
	for i in mini(36,popup.values.size()-offset):
		var j := offset+i
		var value = popup.values[j]
		var name_text: String = str(popup.names[j]) if popup.names else str(value).capitalize()
		btn(268+(i%4)*304,222+int(i/4.)*62,292,51,name_text if name_text else "None",choose.bind(popup.obj,popup.key,value),popup.obj[popup.key]==value)
	if offset: btn(270,797,200,53,"PREVIOUS",func(): popup.offset -= 36)
	if offset+36<popup.values.size(): btn(1258,797,200,53,"MORE",func(): popup.offset += 36)

func _draw():
	buttons.clear()
	hover = ""
	board.draw_rect(Rect2(-4000,-4000,10000,10000),Color("070510de"))
	Metro.frame(board,Rect2(Vector2.ZERO,SIZE),18)
	label(47,66,"PROVING GROUNDS",32,PINK)
	label(48,101,"PINK NEON   /   TRAINING",16,SOFT)
	var title: String = lab.AREAS[page] if page<9 else "Saved builds"
	label(440,73,title.to_upper(),36,CYAN,565)
	label(1015,65,Run.CHARACTERS[kit.hero].name.to_upper()+"    /    %d CHIPS   +   %d GOLD"%[kit.chips.size(),kit.gold.size()],19,GOLD,672)
	label(1015,98,"PRACTICE ONLY    /    NO XP OR RUN PROGRESS",15,SOFT)
	board.draw_line(Vector2(43,125),Vector2(1695,125),LINE,2.)
	for i in 10:
		var y := 154+i*68
		var color: Color = Metro.ROUTE[i%6]
		var r := Rect2(42,y,355,58)
		var active: bool = hit(r,tab.bind(i)) or i==page
		if active:
			board.draw_rect(r,Color(color,.15))
			board.draw_rect(r,color,false,2)
		if i<9: board.draw_line(Vector2(73,y+32),Vector2(73,y+100),LINE,4)
		Metro.stop(board,Vector2(73,y+29),color,11 if i==page else 8)
		label(100,y+36,(lab.AREAS[i] if i<9 else "Saved builds").to_upper(),20,color if active else WHITE,292)
	match page:
		0: _range()
		1: _chips()
		2,7: _enemies()
		3: _course()
		4: _bosses()
		5: _terrain()
		6: _rider()
		8: _trials()
		9: _presets()
	if page!=8:
		for i in lab.ASSISTS.size():
			var key = lab.ASSISTS[i]
			btn(437+i*181,740,172,56,lab.FLAGS[i],func(): cfg[key] = not cfg[key],cfg[key],GOLD)
	else: label(442,777,"ASSISTS LOCKED     /     "+str(lab.awards.size())+" OF 8 MEDALS EARNED",20,GOLD)
	board.draw_line(Vector2(42,835),Vector2(1695,835),LINE,2.)
	var tip: String = message if message else hover if hover else HINT[page]
	if lab.save_error: tip = "Could not save training data. Changes are for this session only."
	label(47,871,tip,19,GOLD if message else SOFT,1644)
	btn(45,895,311,62,"[F2] RETRY" if host.ended else "[F1] RESUME",close,false,WHITE)
	btn(376,895,300,62,"MAIN MENU",_menu,false,PINK)
	if not host.ended: btn(696,895,291,62,"[F2] RESET ROOM",host.retry)
	else: label(697,935,host.result,19,MINT if host.victory else GOLD,358)
	btn(1075,893,618,66,("[ENTER]   START "+lab.CHALLENGES[trial][0] if page==8 else "[ENTER]   LAUNCH "+lab.AREAS[cfg.area]).to_upper(),launch,true,PINK,"",Callable(),24)
	if popup: _popup()

func _menu():
	host.leaving = true
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred("res://scenes/main_menu.tscn")

func _range():
	pick(445,182,390,"Dummy health",cfg,"hp",[0,100,250,500,1000,2500,5000,10000,50000],["Infinite","100","250","500","1,000","2,500","5,000","10,000","50,000"])
	pick(864,182,390,"Armor %",cfg,"armor",range(0,95,5))
	pick(1283,182,390,"Shield",cfg,"shield",[0,25,50,100,250,500,1000])
	pick(445,303,390,"Targets",cfg,"dummies",range(1,6))
	pick(864,303,390,"Distance",cfg,"distance",[175,310,425,520,635],["Point blank","Near","Mid","Far","Back wall"])
	pick(1283,303,390,"Movement",cfg,"motion",[0,1,2],["Stationary","Strafe","Figure eight"])
	pick(445,424,390,"Damage profile",cfg,"resist",[0,1,2],["Standard","Elite  /  -20%","Boss  /  -45%"])
	btn(864,436,390,54,"Auto refill  /  "+("On" if cfg.regen else "Off"),func(): cfg.regen = not cfg.regen,cfg.regen,MINT,"Refill health and shield on defeat. Turn off to measure a single kill.")
	btn(1283,436,390,54,"RESET TARGETS",func():
		for k in ["hp","armor","shield","motion","resist","distance","regen","dummies"]: cfg[k] = lab.DEFAULTS[k])
	label(447,565,"CURRENT SESSION",18,PINK)
	var stats := _stats()
	for i in 3:
		var x := 445+i*420
		label(x,623,["DAMAGE","PEAK DPS   /   5 S","ACCURACY"][i],16,SOFT)
		label(x,675,["%.1f"%stats.total,"%.1f"%stats.peak,"%.1f%%"%stats.accuracy][i],34,CYAN)

func _stats() -> Dictionary:
	return {"total":Run.damage_total if host.sim else host.get_node("HUD/Breakdown").total,
		"peak":0. if host.sim else host.get_node("HUD/Breakdown").peak,"accuracy":lab.accuracy(),"hero":Run.character}

func _toggle(list: Array,value):
	if value in list: list.erase(value)
	else: list.append(value)

func _copy_chip(id,remove := false):
	var limit := 1 if Run.ChipDB.get_chip(id).color=="corrupted" else Run.STACK_LIMIT
	if remove:
		kit.chips.erase(id)
		if id=="capacitor" and kit.capacitors: kit.capacitors.pop_back()
	elif kit.chips.count(id)<limit:
		kit.chips.append(id)
		if id=="capacitor": kit.capacitors.append(focus_slot)

func _toggle_set(ids: Array):
	var full := ids.all(func(chip): return chip in kit.chips)
	for chip in ids:
		if full: _copy_chip(chip,true)
		elif chip not in kit.chips: _copy_chip(chip)

func _chips():
	var tabs: Array = lab.HUES+["corrupted","gold","sets","tiers"]
	for i in tabs.size():
		var col: Color = Run.ChipDB.ink(tabs[i]).lightened(.2) if i<7 else GOLD
		btn(438+126*i,155,118,53,tabs[i].capitalize(),func():
			sub = i
			sheet = 0,sub==i,col)
	var items := []
	if sub==9:
		for i in 6:
			var key = lab.HUES[i]
			var x := 447+int(i%3)*418
			var y := 274+int(i/3.)*188
			label(x,y,Run.ChipDB.GROUP_NAMES[key],21,Run.ChipDB.ink(key).lightened(.25))
			for j in 6:
				var n := j-1
				btn(x+j*65,y+35,60,68,"Auto" if n<0 else str(n),func():
					if n<0: kit.tiers.erase(key)
					else: kit.tiers[key] = n,kit.tiers.get(key,-1)==n)
		label(448,610,"Auto follows installed chips. 0 disables the color bonus. 4 activates Ascension.",18,SOFT)
	elif sub==8: items = Run.Sets.ALL.keys()
	elif sub==7: items = Run.Gold.ITEMS.keys()
	else: items = Run.ChipDB.CHIPS.filter(func(chip): return chip.color==tabs[sub])
	for i in mini(15,items.size()-sheet*15):
		var el = items[i+sheet*15]
		var x := 438+(i%3)*421
		var y := 232+int(i/3.)*78
		if sub==7:
			var data: Array = Run.Gold.ITEMS[el]
			btn(x,y,407,65,data[0],func():
				if el in kit.gold or kit.gold.size()<Run.Gold.CAP: _toggle(kit.gold,el)
				else: message = "Three legendary chips equipped. Remove one to make room.",el in kit.gold,GOLD,data[2])
		elif sub==8:
			var row: Array = Run.Sets.ALL[el]
			var n: int = row[1].filter(func(chip): return chip in kit.chips).size()
			btn(x,y,407,65,"%s    %d / %d"%[row[0],n,row[1].size()],_toggle_set.bind(row[1]),n==row[1].size(),MINT,row[2]+"   /   "+row[3])
		else:
			var copies: int = kit.chips.count(el.id)
			var tip: String = Run.ChipDB.description(el,maxi(1,copies))+"   "+el.get("bad","")
			btn(x,y,407,65,el.name+"    x"+str(copies),_copy_chip.bind(el.id,false),copies>0,Run.ChipDB.ink(el.color).lightened(.2),tip,_copy_chip.bind(el.id,true))
	if sheet: btn(438,648,140,51,"PREV",func(): sheet -= 1)
	if (sheet+1)*15<items.size(): btn(602,648,140,51,"MORE",func(): sheet += 1)
	btn(797,648,396,51,"CAPACITOR    /    SLOT "+str(focus_slot+1),func(): focus_slot = (focus_slot+1)%4,false,CYAN,"Select the augment slot before adding a Capacitor.")
	btn(1226,648,452,51,"CLEAR CHIPS + TIER OVERRIDES",func():
		for k in ["chips","gold","tiers","capacitors"]: kit[k].clear(),false,PINK)

func _known() -> Array:
	return (Diff.BOSS_POOL+["architect","gridlock"]).filter(func(id): return lab.eligible_boss(id))

func _enemies():
	var ids := [""]
	for id in Diff.ENEMY_SCENES:
		if id not in ["convoy","gridlock"] and id not in Diff.BOSS_POOL: ids.append(id)
	var names := ids.map(func(id): return {"":"Mixed roster","h1":"Guard 1","h2":"Guard 2","h3":"Guard 3","h4":"Guard 4"}.get(id,id.capitalize()))
	pick(444,174,391,"Enemy",cfg,"enemy",ids,names)
	pick(866,174,391,"Number of enemies",cfg,"count",range(101))
	pick(1288,174,391,"Replace with random elites",cfg,"elite",range(cfg.count+1))
	pick(444,285,391,"Behavior",cfg,"behavior",[0,1,2],["Passive","Defensive","Aggressive"])
	pick(866,285,391,"Round difficulty",cfg,"level",range(1,51))
	pick(1288,285,391,"Damage taken %",cfg,"incoming",[0,25,50,75,100,125,150,200])
	pick(444,396,391,"Corrupted rival",cfg,"rival",[""]+Run.CHARACTERS.keys(),["None"]+Run.CHARACTERS.values().map(func(c):return c.name))
	btn(866,408,391,54,"Repeat wave  /  "+("On" if cfg.loop else "Off"),func(): cfg.loop = not cfg.loop,cfg.loop,MINT)
	if page==7:
		pick(1288,396,391,"Map size in blocks",cfg,"cells",[1,2,3,5,8,10,15,20,30,40,50])
		pick(444,507,391,"Mutation",cfg,"mutation",[""]+Mutations.keys(),["None"]+Mutations.values().map(func(a):return a[0]))
		var events := Events.keys().filter(func(id): return id!="gridlock" or lab.eligible_boss(id))
		pick(866,507,391,"City event",cfg,"event",[""]+events,["None"]+events.map(func(k): return Events[k][0]))
		pick(1288,507,391,"Fixed light color",cfg,"light",[""]+lab.HUES)
		pick(444,618,391,"Boss after wave",cfg,"boss",[""]+_known())
		btn(866,630,391,54,"SEED   /   "+str(cfg.seed),func(): cfg.seed = randi_range(1,999999),false,GOLD,"Roll a new layout. Save a scenario to replay this seed.")
		btn(1288,630,391,54,"SAVE SCENARIO",tab.bind(9))
	else:
		label(448,553,"FIGHT PLAN",18,PINK)
		label(448,609,"%d REGULAR    /    %d ELITE    /    %d RIVAL"%[cfg.count-cfg.elite,cfg.elite,int(cfg.rival!="")],27,CYAN)
		label(448,674,"Use Custom Arena to add city events, mutations and a boss after the wave.",18,SOFT)

func _course():
	for i in 3:
		var x := 444+i*419
		var color: Color = [MINT,CYAN,PINK][i]
		btn(x,180,398,100,lab.LEVELS[i].to_upper(),func(): cfg.course = i,cfg.course==i,color,"",Callable(),26)
		label(x,332,"BEST TIME",17,SOFT)
		label(x,394,"%.2f s"%lab.records[i] if lab.records.has(i) else "--",38,color)
		label(x,447,["Learn the route","Link six rides and a wall","Race the full circuit"][i],18,WHITE,390)
	btn(444,502,500,58,"PERSONAL BEST GHOST   /   "+("ON" if cfg.ghost else "OFF"),func(): cfg.ghost = not cfg.ghost,cfg.ghost)
	label(446,624,"The timer starts when you move. Finish with assists off to record a ghost.",20,SOFT)
	label(446,675,"[V] RIDE    /    [C] SWITCH ROUTE    /    [F2] RESTART",21,MINT)

func _bosses():
	var known := _known()
	label(446,186,"ENCOUNTERED    /    "+str(known.size())+" UNLOCKED",19,SOFT)
	for i in known.size():
		var key = known[i]
		btn(443+(i%4)*314,217+int(i/4.)*83,299,68,key.capitalize(),choose.bind(cfg,"boss",key),cfg.boss==key,PINK)
	if not known:
		label(445,306,"NO BOSSES RECORDED YET",29,GOLD)
		label(445,366,"Enter a boss fight during a run. Its chamber opens as soon as you meet it.",20,SOFT)
		return
	if cfg.boss not in known: return
	var moves := [""]
	for attack in Patterns.get(cfg.boss,["columns","zoning","fold","erase"] if cfg.boss=="architect" else []):
		if attack not in moves: moves.append(attack)
	pick(444,522,391,"Starting health %",cfg,"phase",[100,75,50,30,15])
	pick(866,522,391,"Practice pattern",cfg,"attack",moves,["Full fight"]+moves.slice(1).map(func(s): return s.capitalize()))
	pick(1288,522,391,"Second opponent",cfg,"second",[""]+known.filter(func(id):return id!=cfg.boss))
	label(446,676,"Starting HP applies to both bosses. Pattern selection applies to the first boss.",19,SOFT)

func _paint_at_cursor(erase: bool):
	var delta := (cursor-Vector2(1360,408))/Vector2(36,22)
	var key := Vector2i(roundi((delta.y+delta.x)*.5)+4,roundi((delta.y-delta.x)*.5)+4)
	if not Rect2i(0,0,9,9).has_point(key): return
	if erase or not cfg.tool: cfg.placements.erase(key)
	elif key!=Vector2i(4,7) or cfg.tool in lab.TOOLS: cfg.placements[key] = cfg.tool
	else: message = "Keep the spawn clear of barrels and lights."

func _sample():
	cfg.placements.clear()
	for i in range(1,8):
		cfg.placements[Vector2i(i,3)] = "water" if i<4 else "oil"
		cfg.placements[Vector2i(i,4)] = "transformer" if i==2 else "fuel" if i==6 else "shock" if i<4 else "heat"
	cfg.placements[Vector2i(6,6)] = "green"
	cfg.placements[Vector2i(2,6)] = "pink"

func _tool_name(id: String) -> String:
	if id in lab.TOOLS: return lab.FLOORS[lab.TOOLS.find(id)]
	if id in lab.HUES: return id.capitalize()+" light"
	return id.capitalize()+" barrel" if id else "Erase"

func _terrain():
	var tools: Array = lab.TOOLS+Barrels.keys()+lab.HUES+[""]
	for i in tools.size():
		var tool = tools[i]
		var color: Color = Run.ChipDB.ink(tool) if tool in lab.HUES else Color(Barrels[tool].color) if tool in Barrels else CYAN
		btn(437+(i%3)*191,151+int(i/3.)*46,183,40,_tool_name(tool),func(): cfg.tool = tool,cfg.tool==tool,color,Barrels[tool].note if tool in Barrels else "",Callable(),16)
	btn(819,565,183,40,"CLEAR",func(): cfg.placements.clear(),false,PINK)
	pick(441,642,260,"Enemies",cfg,"count",range(41))
	pick(728,642,273,"Transport direction",cfg,"axis",[0,1,2,3],["SE","SW","NW","NE"])
	btn(1050,640,297,60,"CHAIN DEMO",_sample,false,GOLD)
	btn(1362,640,307,60,"TARGETS   /   "+["Passive","Defensive","Hostile"][cfg.behavior],func(): cfg.behavior = (cfg.behavior+1)%3)
	label(1045,182,"FLOOR PLAN    /    "+str(cfg.placements.size())+" TILES",19,MINT)
	var center := Vector2(1360,408)
	hit(Rect2(1032,208,656,400),_paint_at_cursor.bind(false),"",_paint_at_cursor.bind(true))
	var diamond := PackedVector2Array([Vector2(0,-21),Vector2(34,0),Vector2(0,21),Vector2(-34,0)])
	for y in 9:
		for x in 9:
			var p := center+Vector2((x-y)*36,(x+y-8)*22)
			var key := Vector2i(x,y)
			var tool: String = cfg.placements.get(key,"")
			var col := LINE
			if tool in lab.HUES: col = Run.ChipDB.ink(tool)
			elif tool in Barrels: col = Color(Barrels[tool].color)
			elif tool: col = Metro.ROUTE[lab.TOOLS.find(tool)%6]
			var diff := (cursor-p).abs()
			if diff.x/36.+diff.y/22.<=1.:
				hover = _tool_name(tool) if tool else "Place "+_tool_name(cfg.tool)
				col = WHITE
			board.draw_set_transform(p,0,Vector2.ONE)
			board.draw_colored_polygon(diamond,col if tool or col==WHITE else PANEL)
			board.draw_set_transform(Vector2.ZERO,0)
			if tool: label(p.x-30,p.y+5,("L" if tool in lab.HUES else "B" if tool in Barrels else "")+tool.left(2).to_upper(),13,Metro.INK,60,true)
			elif key==Vector2i(4,7): label(p.x-27,p.y+5,"YOU",14,GOLD,54,true)

func _rider():
	pick(442,172,339,"Rider",kit,"hero",Run.CHARACTERS.keys(),Run.CHARACTERS.values().map(func(h):return h.name))
	var paths: Array = Run.PrestigeDB.PATHS[kit.hero]
	pick(806,172,330,"Prestige",kit,"prestige",[""]+paths,["Base form"]+paths.map(func(id):return Run.PrestigeDB.FORMS[id][0]))
	btn(1161,184,250,54,"TRANSCEND",func(): kit.transcend = not kit.transcend,kit.transcend,GOLD,"Select a prestige form to preview its transcendent effects.")
	btn(1431,184,252,54,"RESET RIDER",func(): kit = lab.starter(kit.hero),false,PINK)
	for i in 3:
		btn(443+i*308,267,294,51,["GEAR","PASSIVES","PREVIEW"][i],func(): sub = i,i==sub)
	if sub==0:
		var equipment: Array = Run.EqDB.EQUIPMENT
		pick(445,361,532,"Equipment",kit,"equipment",equipment.map(func(row):return row.id),equipment.map(func(row):return row.name),Run.EqDB.get_eq(kit.equipment).desc)
		pick(1004,361,280,"Gear level",kit,"gear",[1,2,3])
		label(445,474,"AUGMENTS    /    CLICK TO SWAP WITH THE RESERVE",17,SOFT)
		for i in 4:
			if i>=kit.augments.size():
				btn(445+i*313,501,300,73,"ADD AUGMENT",func():
					for candidate in Run.AugDB.BY_RIDER[kit.hero]:
						if candidate not in kit.augments:
							kit.augments.append(candidate)
							break)
				continue
			var id: String = kit.augments[i]
			var data: Dictionary = Run.AugDB.get_aug(id)
			btn(445+i*313,501,300,73,str(i+1)+"   "+data.name,func():
				for candidate in Run.AugDB.BY_RIDER[kit.hero]:
					if candidate not in kit.augments:
						kit.augments[i] = candidate
						break,false,CYAN,data.desc)
			btn(445+i*313,587,300,54,"UPGRADED" if kit.upgrades.has(id) else "STANDARD",func():
				if kit.upgrades.has(id): kit.upgrades.erase(id)
				else: kit.upgrades[id] = true,kit.upgrades.has(id),GOLD)
		for id in Run.AugDB.BY_RIDER[kit.hero]:
			if id not in kit.augments: label(446,695,"RESERVE   /   "+Run.AugDB.get_aug(id).name,18,MINT)
	elif sub==1:
		var groups: Array = Run.CHARACTERS[kit.hero].passives
		for i in 3:
			btn(445+i*419,347,397,52,groups[i].capitalize(),func(): branch = i,branch==i,GOLD)
		var passive: String = groups[branch]
		for i in 9:
			var skill: String = Run.skills.key_for(passive,i)
			btn(445+(i%3)*419,431+int(i/3.)*83,397,68,Run.skills.title(passive,i),_toggle.bind(kit.skills,skill),skill in kit.skills,MINT,Run.skills.description(passive,i))
	else:
		label(445,400,"MASTERY PREVIEW",28,GOLD)
		label(445,475,"Launch the room. Press Tab, then L to open the locker.",22,WHITE)
		label(445,538,"Try outfits, attacks, titles and medals for this visit. Your saved look stays intact.",20,SOFT)
		label(445,609,"Weapons are under Style. Combat starts with projectiles.",19,CYAN)

func _trials():
	for i in 8:
		var row: Array = lab.CHALLENGES[i]
		var x := 440+(i%2)*630
		var y := 151+int(i/2.)*117
		var rect := Rect2(x,y,615,104)
		var earned: bool = i in lab.awards
		var over := hit(rect,func(): trial = i)
		var col: Color = MINT if earned else PINK
		board.draw_rect(rect,Color(col,.18) if i==trial or over else PANEL)
		board.draw_rect(rect,col if i==trial or over else LINE,false,2.)
		Card.medal(board,i,Vector2(x+53,y+52),29.,elapsed if earned or i==trial else 0.)
		label(x+100,y+33,row[0].to_upper(),22,col,335)
		label(x+100,y+62,row[1],17,WHITE,504)
		label(x+100,y+89,"TITLE    /    "+row[4],16,GOLD)
		if earned: label(x+464,y+31,"EARNED",16,MINT)
	if trial==6:
		pick(446,643,421,"Practice opponent",{"trial_boss":trial_boss},"trial_boss",[""]+_known())
		if not _known(): label(904,687,"Meet a boss in the city to unlock this trial.",18,GOLD)
	elif host.ended and host.victory and host.trial>=0:
		label(445,687,"MEDAL EARNED    /    "+lab.CHALLENGES[host.trial][4].to_upper(),26,MINT)
	else: label(445,687,lab.CHALLENGES[trial][1],22,WHITE)

func _save_slot(i: int):
	if sub==0:
		lab.builds[i] = kit.duplicate(true)
		lab.history[i] = _stats() if kit==lab.capture() else {}
	else: lab.scenarios[i] = {"kit":kit.duplicate(true),"cfg":cfg.duplicate(true)}
	lab.save()
	message = "Saved in slot "+str(i+1)

func _load_slot(i: int):
	if sub==0: kit = lab.builds[i].duplicate(true)
	else:
		kit = lab.scenarios[i].kit.duplicate(true)
		cfg = lab.scenarios[i].cfg.duplicate(true)
		tab(cfg.area)
	message = "Loaded into the editor. Launch to apply."

func _presets():
	for i in 2: btn(443+i*364,156,350,56,["BUILDS","SCENARIOS"][i],func(): sub = i,sub==i)
	btn(1195,156,485,56,"IMPORT LAST RUN",func():
		if lab.last_run: kit = lab.last_run.duplicate(true)
		else: message = "Complete a run to record a build.",false,GOLD)
	var list: Dictionary = lab.builds if sub==0 else lab.scenarios
	for i in 5:
		var y := 246+i*83
		label(446,y+39,"%02d"%(i+1),23,PINK)
		if list.has(i):
			var b: Dictionary = list[i] if sub==0 else list[i].kit
			label(510,y+23,Run.CHARACTERS[b.hero].name.to_upper()+"   /   "+Run.EqDB.get_eq(b.equipment).name,20,WHITE,671)
			var detail := "%d chips   /   %d legendary"%[b.chips.size(),b.gold.size()]
			if sub==1: detail += "    /    "+lab.AREAS[list[i].cfg.area]
			elif lab.history.get(i,{}):
				var stats: Dictionary = lab.history[i]
				detail += "   /   %.1f peak DPS   /   %.1f%% accuracy"%[stats.peak,stats.accuracy]
			label(510,y+55,detail,17,SOFT,683)
			btn(1226,y,204,61,"LOAD",_load_slot.bind(i),false,MINT)
		else: label(510,y+39,"EMPTY",18,SOFT)
		btn(1449,y,231,61,"OVERWRITE" if list.has(i) else "SAVE",_save_slot.bind(i))
	var live := _stats()
	label(446,701,"LIVE   /   %.1f DAMAGE    /    %.1f PEAK DPS    /    %.1f%% ACCURACY"%[live.total,live.peak,live.accuracy],20,CYAN)
