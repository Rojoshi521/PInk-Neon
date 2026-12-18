extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
const Choice = preload("res://scripts/run/choice_art.gd")
const INK := Color("100f23")
const COLORS := {"gold":"ffce65","medical":"ff7296","cash":"ffaf52","chip":"87bbff","level":"55ffe4","augment":"ce92ff","boost":"a4f753"}
const Station = preload("res://scripts/run/station_menu.gd")
const GOLD := Color("ffce65")
const MINT := Color("5bffe2")
const PURPLE := Color("d58aff")
var event
var closed := false
var buttons := []
var age := 0.


static func roll(fx, market: bool) -> Array:
	var rare: Array = fx.director.stations.RARE.filter(Run.can_take)
	var pool := []
	var rng: RandomNumberGenerator = fx.rng
	if not market:
		pool.append(["cash","Salvage","75 Scrap to spend anywhere.","SCRAP",0,""])
		pool.append(["medical","Trauma kit","Full heal and +10 maximum health for this run.","HEALTH",0,""])
		if rng.randf()<.12 or (rare.is_empty() and Run.equipment_level>=3):
			pool.append(["gold","Prototype","Install a random legendary chip.","LEGENDARY CHIP",0,""])
	if Run.equipment_level<3:
		pool.append(["level","Field tools","Upgrade your equipment to level %d." % (Run.equipment_level+1),"EQUIPMENT",12 if market else 0,""])
	for id in Run.active_augments():
		if id!="" and not Run.upgraded_augments.has(id):
			pool.append(["augment","Neural kit","Upgrade "+Station.Aug.get_aug(id).name+".","AUGMENT",9 if market else 0,id])
			break
	for i in (2 if market else 1):
		if rare.is_empty(): break
		var id: String = rare.pop_at(rng.randi_range(0,rare.size()-1))
		var chip := Run.chip_details(id,true)
		pool.append(["chip",chip.name,chip.desc,"RARE CHIP",10 if market else 0,id])
	if market:
		pool.append(["gold","Smuggled gold","One random legendary chip.","LEGENDARY CHIP",95,""])
		pool.append(["medical","Black clinic","Full heal and +10 maximum health for this run.","HEALTH",18,""])
		pool.append(["boost","Overclock","Rapid fire and super speed for 45 seconds.","BOOST",5,""])
	var result := []
	while result.size()<3 and not pool.is_empty():
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result


func _ready():
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var cover := ColorRect.new()
	cover.color = Color("080717ed")
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var anchor := Control.new()
	cover.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var market: bool = event.active=="market"
	_label(anchor,"BLACK MARKET" if market else "SUPPLY DROP",-370,54,PURPLE if market else MINT,1160)
	_label(anchor,"One purchase    /    %d Scrap available" % Run.scrap if market else "Choose one free reward    /    Press 1, 2 or 3", -295,24,Metro.WHITE,1160)
	for i in event.stock.size():
		var offer: Array = event.stock[i]
		var b := Button.new()
		buttons.append(b)
		b.position = Vector2((i-1)*390-180,-208)
		b.size = Vector2(360,480)
		anchor.add_child(b)
		var tint := Color(COLORS[offer[0]])
		b.disabled = Run.scrap<offer[4]
		b.modulate.a = .46 if b.disabled else 1.
		b.flat = true
		b.draw.connect(_card.bind(b,offer,tint))
		var item := {}
		match offer[0]:
			"chip": item = Run.chip_details(offer[5],true)
			"augment": item = Station.Aug.get_aug(offer[5])
			"level": item = Station.Equip.get_eq(Run.equipment)
		if item:
			var icon := Choice.new()
			icon.setup("equipment" if offer[0]=="level" else offer[0],item,164.)
			icon.position = Vector2(98,61)
			b.add_child(icon)
		_label(b,"[%d]   %s" % [i+1,offer[3]],21,19,tint)
		var title: String = offer[1]
		if offer[0]=="level" and item: title = item.name
		_label(b,title,241,21 if title.length()>16 else 24,tint)
		_label(b,offer[2],299,20,Metro.WHITE)
		_label(b,"%d Scrap" % offer[4] if market else "CLAIM",414,22,INK)
		b.pressed.connect(select.bind(i))
		MenuAudio.watch(b)
	var leave := Button.new()
	anchor.add_child(leave)
	leave.position = Vector2(-187,306)
	leave.size = Vector2(374,56)
	leave.text = "Leave    [Esc]"
	Metro.button(leave,3,24)
	leave.pressed.connect(close)
	MenuAudio.play("reveal")


func _card(b: Button,offer: Array,tint: Color):
	var focus := (b.is_hovered() or b.has_focus()) and not b.disabled
	Metro.frame(b,Rect2(Vector2.ZERO,b.size),14)
	var panel := Rect2(10,10,340,460)
	b.draw_rect(panel,INK)
	b.draw_rect(panel,Color(tint,.14 if focus else .035))
	b.draw_rect(panel,Color.WHITE if focus else tint,false,3)
	var center := Vector2(180,144)
	for i in 6:
		b.draw_circle(center,95.-8*i,Color(tint,.045))
	for i in 4:
		b.draw_arc(center,90.,i*PI*.5+.38,i*PI*.5+1.2,12,Color(tint,.65),2.,true)
	b.draw_rect(Rect2(32,405,296,46),Color.WHITE if focus else tint)
	match offer[0]:
		"medical":
			# Chamfered rescue case with recessed latches and a luminous cross.
			var shell := PackedVector2Array([Vector2(108,121),Vector2(122,106),Vector2(239,106),Vector2(252,120),Vector2(252,187),Vector2(238,200),Vector2(122,200),Vector2(108,187),Vector2(108,121)])
			var handle := PackedVector2Array([Vector2(153,111),Vector2(153,93),Vector2(159,88),Vector2(201,88),Vector2(207,94),Vector2(207,111)])
			b.draw_polyline(handle,INK,19.,true)
			b.draw_polyline(handle,tint,8.,true)
			b.draw_polyline(shell,INK,14.,true)
			b.draw_colored_polygon(shell,Color("9e2554"))
			b.draw_polyline(shell,tint,5.,true)
			b.draw_colored_polygon([Vector2(111,122),Vector2(124,109),Vector2(237,109),Vector2(249,122),Vector2(249,143),Vector2(111,143)],Color("f24878"))
			b.draw_line(Vector2(126,111),Vector2(234,111),Color("ffcbcb"),4.)
			b.draw_line(Vector2(111,145),Vector2(249,145),INK,6.)
			for x in [120,225]:
				b.draw_rect(Rect2(x,133,16,25),INK)
				b.draw_rect(Rect2(x+3,135,10,12),Color("e4e9ff"))
				b.draw_rect(Rect2(x,177,16,9),Color("5e1e45"))
			b.draw_circle(Vector2(180,153),37.,INK)
			b.draw_circle(Vector2(180,153),30.,Color("ea235d"))
			b.draw_rect(Rect2(172,131,16,44),Color.WHITE)
			b.draw_rect(Rect2(158,145,44,16),Color.WHITE)
		"cash":
			for pos in [Vector2(-32,21),Vector2(20,-1),Vector2(31,39)]:
				for i in 3:
					var coin: Vector2 = center+pos-Vector2(0,i*17)
					b.draw_set_transform(coin,0,Vector2(1,.55))
					b.draw_circle(Vector2.ZERO,38.,INK)
					b.draw_circle(Vector2.ZERO,34.,tint)
					b.draw_arc(Vector2.ZERO,25,0,TAU,20,INK,4.)
					b.draw_line(Vector2(-9,0),Vector2(9,0),Color.WHITE,8)
			b.draw_set_transform(Vector2.ZERO)
		"gold":
			for i in 4:
				b.draw_set_transform(center,i*PI/2.)
				for k in 5:
					b.draw_rect(Rect2(-39+k*18,47,7,20),tint)
			b.draw_set_transform(Vector2.ZERO)
			b.draw_rect(Rect2(130,94,100,100),INK)
			b.draw_rect(Rect2(130,94,100,100),tint,false,6.)
			b.draw_colored_polygon([center+Vector2(-34,-18),center+Vector2(-14,-4),center+Vector2(0,-27),center+Vector2(14,-4),center+Vector2(34,-18),center+Vector2(25,19),center+Vector2(-25,19)],tint)
			b.draw_line(center+Vector2(-23,26),center+Vector2(23,26),Color.WHITE,5)
		"boost":
			b.draw_colored_polygon([Vector2(181,80),Vector2(137,158),Vector2(173,158),Vector2(156,212),Vector2(228,128),Vector2(190,128),Vector2(216,80)],tint)


func _label(parent: Control, caption: String, y: float, px: int, color: Color, width := 312):
	var l := Label.new()
	parent.add_child(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2((parent.size.x-width)*.5,y)
	l.size = Vector2(width,40)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",px)
	if px!=20: l.add_theme_font_override("font",Metro.font())
	l.text = caption if px==20 else caption.to_upper()


func _process(delta: float):
	age += delta
	for i in buttons.size():
		buttons[i].position.y = -208+50*pow(1.-clampf((age-i*.06)*4.,0.,1.),2)


func _input(e: InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode==KEY_ESCAPE: close()
		elif e.keycode>=KEY_1 and e.keycode<=KEY_3: select(e.keycode-KEY_1)


func close():
	closed = true
	get_tree().paused = false
	queue_free()


func select(i: int):
	if closed or i<0 or i>=event.stock.size(): return
	var offer: Array = event.stock[i]
	var actor = event.actor
	var id: String = offer[5]
	if Run.scrap<offer[4]:
		MenuAudio.play("denied")
		return
	Run.scrap -= offer[4]
	var fallback := false
	match offer[0]:
		"cash": Run.scrap += 75
		"chip":
			if Run.can_take(id): Run.add_chip(id)
			else: fallback = true
		"medical":
			Run.clinic_health += 10
			actor._apply_run_stats(false)
			actor.heal(actor.max_health)
		"level":
			if Run.equipment_level<3: Station.raise_level(actor)
			else: fallback = true
		"augment":
			var slot := Run.active_augments().find(id)
			if slot>=0 and not Run.upgraded_augments.has(id):
				Run.upgraded_augments[id] = true
				actor.abilities.cd_left[slot] *= .8
			else: fallback = true
		"boost":
			actor._start_buff("gun",45.)
			actor._start_buff("speed",45.)
	if fallback: Run.scrap += 75+offer[4]
	event.director.stations.notice("Replacement cargo   +75 Scrap" if fallback else offer[1]+" acquired")
	event.finish()
	close()
	if offer[0]=="gold":
		preload("res://scripts/run/gold_picker.gd").offer(event.director,Run.roll_gold(1),"LEGENDARY CARGO")
	else:
		MenuAudio.play("reward")
