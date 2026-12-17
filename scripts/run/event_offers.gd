extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
const Art = preload("res://scripts/map/city_art.gd")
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
		pool.append(["cash","Salvage","75 Scrap to spend anywhere.","slots",0,""])
		pool.append(["medical","Trauma kit","Full heal and +10 maximum health for this run.","rehab",0,""])
		if rng.randf()<.12 or (rare.is_empty() and Run.equipment_level>=3):
			pool.append(["gold","Prototype","Install a random legendary chip.","exchange",0,""])
	if Run.equipment_level<3:
		pool.append(["level","Field tools","Upgrade your equipment to level %d." % (Run.equipment_level+1),"workbench",12 if market else 0,""])
	for id in Run.active_augments():
		if id!="" and not Run.upgraded_augments.has(id):
			pool.append(["augment","Neural kit","Upgrade "+Station.Aug.get_aug(id).name+".","tuner",9 if market else 0,id])
			break
	for i in (2 if market else 1):
		if rare.is_empty(): break
		var id: String = rare.pop_at(rng.randi_range(0,rare.size()-1))
		var chip := Run.chip_details(id,true)
		pool.append(["chip",chip.name,chip.desc,"microchips",10 if market else 0,id])
	if market:
		pool.append(["gold","Smuggled gold","One random legendary chip.","exchange",95,""])
		pool.append(["medical","Black clinic","Full heal and +10 maximum health for this run.","rehab",18,""])
		pool.append(["boost","Overclock","Rapid fire and super speed for 45 seconds.","generator",5,""])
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
	_label(anchor,"One purchase    /    %d Scrap available" % Run.scrap if market else "Choose one package", -295,24,Metro.WHITE,1160)
	for i in event.stock.size():
		var offer: Array = event.stock[i]
		var b := Button.new()
		buttons.append(b)
		b.position = Vector2((i-1)*390-180,-208)
		b.size = Vector2(360,480)
		anchor.add_child(b)
		var tint := GOLD if offer[0]=="gold" else (PURPLE if market else MINT)
		b.disabled = Run.scrap<offer[4]
		b.modulate.a = .46 if b.disabled else 1.
		b.draw.connect(func():
			Metro.frame(b,Rect2(Vector2.ZERO,b.size),14)
			b.draw_rect(Rect2(9,9,342,462),Color(tint,.19 if b.is_hovered() else .04))
			b.draw_rect(Rect2(9,9,342,462),Color.WHITE if b.is_hovered() else tint,false,3))
		var s := Art.sprite("station_"+offer[3],152)
		s.offset = Vector2.ZERO
		s.position = Vector2(180,147)
		b.add_child(s)
		_label(b,"0%d   /   %s" % [i+1,"LEGENDARY" if offer[0]=="gold" else "CONTRABAND" if market else "CARGO"],19,19,tint)
		_label(b,offer[1],245,23,tint)
		_label(b,offer[2],296,20,Metro.WHITE)
		_label(b,"%d Scrap" % offer[4] if market else "Claim",412,21,GOLD)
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
	l.text = caption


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
