extends Node2D
const Metro = preload("res://scripts/metro_ui.gd")
const Gear = preload("res://scripts/run/equipment_db.gd")
const Augments = preload("res://scripts/run/augment_db.gd")
const CITY = preload("res://art/ui/metro/city.png")
const FLOOR := Rect2(48,332,1246,558)
var alternate: String
var leaving := false
var sim := false
var director
var player
var ready_to_play := false
var ended := false
var elapsed := 0.
var progress := 0
var chains := {}
var result := ""
var victory := false
var bar := Control.new()
var console
var timer := 0.
var lab
var trial := -1
var shot_index := 0

func _enter_tree():
	lab = Run.training
	if not lab.active: lab.enter(Run.character)
	lab.prepare(self)
	trial = lab.cfg.trial
	sim = has_node("Sim")
	if not sim:
		# Clone the uninitialized scene so no timers, buffs or impacts are shared.
		for i in range(1,lab.cfg.dummies):
			var dummy = $Dummy.duplicate(DUPLICATE_SCRIPTS | DUPLICATE_GROUPS)
			dummy.name = "Target"+str(i)
			add_child(dummy)
		var i := 0
		for node in get_children():
			if node.has_signal("scored"):
				node.position = Vector2(480+lab.cfg.distance+(102 if i%2 else -42 if lab.cfg.dummies>1 else 0),605.0+(i-(lab.cfg.dummies-1)*.5)*minf(174.,360./maxi(1,lab.cfg.dummies-1)))
				i += 1

func _exit_tree():
	lab.leave()

func _ready():
	player = $Sim/Player if sim else $Player
	if sim:
		director = $Sim/CellDirector
		player.weapon_index = 1
	player.kill_recorded.connect(_kill)
	var hud := CanvasLayer.new()
	hud.layer = 18
	add_child(hud)
	hud.add_child(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(_draw_bar)
	get_viewport().size_changed.connect(_fit)
	_fit()
	if not sim:
		for aug in Augments.BY_RIDER[Run.character]:
			if aug not in Run.augments: alternate = aug
		_range()
		arm()

func _fit():
	bar.position = get_viewport_rect().size*.5+Vector2(-960,-540)

func arm():
	ready_to_play = true
	if lab.cfg.slow: Engine.time_scale = .5
	bar.queue_redraw()

func _range():
	$Player.weapon_index = 1
	$Player/Camera2D.enabled = false
	$Camera2D.make_current()
	for node in get_children():
		if node.has_signal("scored"): node.scored.connect($HUD/Breakdown.record)
	for side in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var wall := StaticBody2D.new()
		wall.add_to_group("zone_barrier")
		wall.position = FLOOR.get_center()+side*(FLOOR.size*.5+Vector2.ONE*200.)
		var collider := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(400,1500) if side.x else Vector2(2100,400)
		collider.shape = box
		wall.add_child(collider)
		add_child(wall)

func _input(event):
	if leaving or get_tree().paused: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F1:
			get_viewport().set_input_as_handled()
			panel()
		elif event.keycode==KEY_F2:
			get_viewport().set_input_as_handled()
			retry()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if _button().has_point(event.position-bar.position):
			get_viewport().set_input_as_handled()
			panel()

func _unhandled_input(event: InputEvent) -> void:
	if leaving or sim: return
	if event.is_action_pressed("ui_cancel"):
		preload("res://scripts/run/pause_menu.gd").open(self)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_V and trial<0:
			var menu := preload("res://scripts/run/prestige_menu.gd").new()
			menu.hero = Run.character
			menu.reward = true
			menu.practice = true
			menu.closed.connect(queue_redraw)
			add_child(menu)
		if event.keycode==KEY_5 and trial<0 and alternate and Run.augments:
			var slot := mini(3,Run.augments.size()-1)
			var outgoing: String = Run.augments[slot]
			Run.equip_augment(slot, alternate)
			alternate = outgoing
			player.abilities.sync_augments()
			MenuAudio.play("augment")
			queue_redraw()
		if event.keycode==KEY_F: retry()

func retry():
	if trial<0: lab.kit = lab.capture()
	elif trial>=0: lab.start_trial(trial,lab.cfg.boss)
	launch()

func launch():
	if leaving: return
	leaving = true
	lab.switching = true
	get_tree().paused = false
	Engine.time_scale = 1.
	var arena: bool = lab.cfg.area in [2,3,4,5,7]
	var file := "res://scenes/levels/simulation.tscn" if arena else "res://scenes/levels/training.tscn"
	get_tree().change_scene_to_file.call_deferred(file)

func panel():
	if is_instance_valid(console) or leaving: return
	console = load("res://scripts/practice/console.gd").new()
	console.host = self
	add_child(console)

func finish(message: String, won: bool):
	if ended or leaving: return
	ended = true
	result = message
	victory = won
	if won and trial>=0: lab.award(trial)
	bar.queue_redraw()
	panel.call_deferred()

func shot_landed(critical: bool, number: int):
	if trial!=0 or ended: return
	if number!=shot_index+1: progress = 0
	progress = progress+1 if critical else 0
	shot_index = number
	if progress>=20: finish("20 consecutive critical hits",true)

func _kill(npc,info: Dictionary):
	if trial<0 or ended: return
	match trial:
		3:
			var chain: Dictionary = info.get("chain",{})
			if info.get("environment",false) and chain.has("id"):
				chains[chain.id] = chains.get(chain.id,0)+1
				progress = maxi(progress,chains[chain.id])
				if progress>=20: finish("One chain  /  20 targets",true)
		5:
			progress += 1
			if progress>=100 and elapsed<=60.: finish("100 eliminations",true)
		6:
			if npc.has_meta("practice_boss") and Run.hits_taken==0: finish("Flawless victory",true)
		7:
			if npc==director.rivals.active or npc.is_in_group("corrupted_rival"):
				progress += 1
				if progress>=6: finish("Six rivals defeated",true)

func _physics_process(dt):
	if not ready_to_play or ended or leaving: return
	var cfg: Dictionary = lab.cfg
	if cfg.ammo:
		for w in player.ammo: player.ammo[w] = player.mag_size(w)
		player.trio.flights.clear()
		player.reload_timer = 0.
	if cfg.energy:
		player.trio.energy = player.trio.capacity()
		player.trio.depleted = false
		player.trio.heat = 0
	if cfg.cooldowns:
		for i in player.abilities.slots.size():
			if player.abilities.slots[i]:
				player.abilities.charges[i] = player.abilities.max_charges(i)
				player.abilities.cd_left[i] = 0.
	if cfg.dashes: player.dash_charges = player.max_dash_charges()
	if cfg.slow and Engine.time_scale>.5: Engine.time_scale = .5
	elapsed += dt
	if sim and director.course: elapsed = director.course.elapsed
	if trial in [1,6] and Run.hits_taken>0: finish("You took a hit",false)
	elif trial==1 and elapsed>=60.: finish("60 seconds untouched",true)
	elif trial==2 and elapsed>=45.: finish("Time expired",false)
	elif trial==3 and director.alive.is_empty(): finish("Chain ended at %d"%progress,false)
	elif trial==4:
		if player.flow.rank==6 and elapsed<10.: finish("Overdrive  /  %.2f s"%elapsed,true)
		elif elapsed>=10.: finish("Time expired",false)
	elif trial==5 and elapsed>=60.: finish("Time expired",false)
	timer -= dt
	if timer<=0.:
		timer = .08
		bar.queue_redraw()

func _button() -> Rect2:
	return Rect2(624,16,672,78) if sim else Rect2(44,58,290,100)

func _draw_bar():
	var box := _button()
	var cyan: Color = Metro.ROUTE[1]
	Metro.frame(bar,box,10)
	var a: String = lab.AREAS[lab.cfg.area].to_upper()
	var b := "[F2] RESET"
	if sim and ready_to_play:
		b = "%d HOSTILES   /   %.1f S   /   [F2] RESET"%[director.alive.size(),elapsed]
		if director.course: b = director.course.hint()
		elif director.targets:
			var hp := []
			for boss in director.targets: hp.append("%s %d%%"%[boss.get_meta("practice_boss").capitalize(),ceil(100*boss.health/boss.max_health)])
			b = "   /   ".join(hp)
	if trial>=0:
		a = lab.CHALLENGES[trial][0].to_upper()
		if trial in [0,3,5,7]: b = "%d / %d   %.1f S   [F2] RESET"%[progress,lab.CHALLENGES[trial][2],elapsed]
		if trial==4: b = "S+   %d / 15    "%player.flow.points+b
		if not sim: b = "%d / 20 CRITS"%progress
	var x := box.position.x+12
	var heading := "[F1] FACILITY"+("    /    "+a if sim else "")
	bar.draw_string(Metro.font(),Vector2(x,box.position.y+33),heading,HORIZONTAL_ALIGNMENT_CENTER,box.size.x-24,22,Metro.PINK)
	bar.draw_string(Metro.font(),Vector2(x,box.end.y-16),b,HORIZONTAL_ALIGNMENT_CENTER,box.size.x-24,18,cyan)

func _draw() -> void:
	if sim: return
	var cyan: Color = Metro.ROUTE[1]
	draw_rect(Rect2(-4000,-4000,10000,9000),Color("0b0815"))
	draw_texture_rect_region(CITY,Rect2(0,0,1920,319),Rect2(0,213,1110,220))
	draw_rect(Rect2(0,0,1920,319),Color("07051577"))
	for x in range(0,1920,320):
		draw_rect(Rect2(x,0,15,319),Color("121628"))
		draw_rect(Rect2(x,0,4,319),Color("495268"))
		draw_rect(Rect2(x+4,195,4,93),Metro.PINK)
	for y in [10,291,315]:
		draw_rect(Rect2(0,y,1920,14),Color("292745"))
		draw_rect(Rect2(0,y,1920,3),Color("755477"))
	Metro.frame(self,Rect2(354,58,636,100),13)
	var font := Metro.font()
	draw_string(font,Vector2(375,102),lab.AREAS[lab.cfg.area].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,594,35,Metro.PINK)
	var hero: Dictionary = Run.CHARACTERS[Run.character]
	draw_string(font,Vector2(375,139),hero.name.to_upper()+"  /  PRACTICE ONLY",HORIZONTAL_ALIGNMENT_CENTER,594,20,hero.accent.lightened(.3))
	var label: String = "TRY PRESTIGES" if Run.prestige=="" else "PRESTIGE  /  "+str(Run.PrestigeDB.FORMS[Run.prestige][0]).to_upper()
	Metro.frame(self,Rect2(354,174,636,69),10)
	draw_string(font,Vector2(375,219),"[V] "+label if trial<0 else "AIM AT GOLD RINGS   /   20 CRITS IN A ROW",HORIZONTAL_ALIGNMENT_CENTER,594,19,cyan)
	draw_rect(Rect2(0,330,1920,750),Color("101021"))
	draw_rect(FLOOR,Color("1b1c33"))
	for x in range(-1100,2400,160):
		for sign_x in [-1,1]:
			var a := Vector2(x,333)
			var b := a+Vector2(1112*sign_x,556)
			draw_line(a,b,Color("0d0c1d"),5)
			draw_line(a+Vector2.DOWN*2,b+Vector2.DOWN*2,Color("31314a"),1)
	draw_rect(FLOOR,Color("504867"),false,9)
	draw_rect(FLOOR.grow(-12),Color(cyan,.6),false,2)
	for x in range(78,1260,104):
		for y in [331,888]:
			draw_line(Vector2(x,y),Vector2(x+54,y),Metro.PINK,5)
	draw_set_transform($Dummy.position,0,Vector2(1,.5))
	for r in [115,225,335,445]:
		draw_arc(Vector2.ZERO,r,0,TAU,96,Color(cyan,.2),3,true)
		for i in 32:
			var axis := Vector2.RIGHT.rotated(i*TAU/32.)
			draw_line(axis*r,axis*(r-13),Color(cyan,.47),3)
	draw_set_transform(Vector2.ZERO,0)
	var hint := "[LMB] ATTACK   [1-4] AUGMENTS   [Q] %s   [TAB] LOADOUT" % Gear.get_eq(Run.equipment).name
	draw_string(font,Vector2(56,941),hint,HORIZONTAL_ALIGNMENT_CENTER,1230,19,Color("c1c3ef"))
	if trial>=0: return
	if not alternate or not Run.augments: return
	var swap: String = "[5] SWAP SLOT %d FOR "%mini(4,Run.augments.size())+Augments.get_aug(alternate).name
	draw_string(font,Vector2(354,277),swap,HORIZONTAL_ALIGNMENT_CENTER,636,18,cyan)
