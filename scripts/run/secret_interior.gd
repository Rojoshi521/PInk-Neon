extends CanvasLayer
signal closed(message: String)
const Metro = preload("res://scripts/metro_ui.gd")
const City = preload("res://scripts/map/city_art.gd")
const Gold = preload("res://scripts/run/gold_picker.gd")
const Chips = preload("res://scripts/run/chip_picker.gd")
const Aug = preload("res://scripts/run/augment_db.gd")
const Shop = preload("res://scripts/run/station_menu.gd")
const CENTER := Vector2(600,592)
const COUNTER := Vector2(600,548)
var room: Dictionary
var actor
var screen := Control.new()
var rider := AnimatedSprite2D.new()
var choices := []
var pending := -1
var goal := Vector2.ZERO
var clock := 0.
var busy := false
var purchased := false
var prize := ""
var tint: Color
var modal
var playing := false

func _ready():
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	tint = room.data[1]
	add_child(screen)
	screen.size = Vector2(1920,1080)
	get_viewport().size_changed.connect(_fit)
	_fit()
	screen.draw.connect(_paint)
	for i in 3:
		var art := City.sprite(room.data[3+i],285 if i==0 else 205,Vector2(.5,.9))
		art.position = [Vector2(600,455),Vector2(297,568),Vector2(903,568)][i]
		screen.add_child(art)
	rider.sprite_frames = actor.sprite.sprite_frames
	rider.offset = actor.sprite.offset
	rider.scale = actor.base_scale
	rider.position = Vector2(600,805)
	screen.add_child(rider)
	rider.play("idle_n")
	MenuAudio.play("reveal")
	_options()


func _fit():
	var view := get_viewport().get_visible_rect().size
	screen.scale = Vector2.ONE*minf(view.x/1920.,view.y/1080.)
	screen.position = (view-screen.size*screen.scale)*.5


func _options():
	for b in choices:
		b.hide()
		b.queue_free()
	choices.clear()
	match room.id:
		"server":
			for i in Run.active_augments().size():
				var id: String = Run.augments[i]
				if not Run.upgraded_augments.has(id):
					_option(Aug.get_aug(id).name,"Reduce cooldown by 20% for this run.",id)
		"market":
			if room.stock.is_empty():
				var pool := Run.ChipDB.CHIPS.filter(func(c): return c.color=="corrupted" and Run.can_take(c.id))
				pool.shuffle()
				for chip in pool.slice(0,3):
					room.stock.append(chip.id)
			for id in room.stock:
				if Run.can_take(id):
					var data := Run.chip_details(id)
					_option(data.name+"  /  8 SCRAP",data.desc+"  /  "+data.bad,id)
		"arcade": _option("PLAY","Stop the cursor inside the target. Three attempts.")
		"den": _option("OPEN STASH","Choose two different microchips and collect 25 Scrap.")
		"clinic": _option("START TREATMENT","Restore all health. Gain 25 maximum HP until this run ends.")
		"armory":
			if Run.equipment_level<3:
				_option("UPGRADE EQUIPMENT","Level %d to level %d. No Scrap required." % [Run.equipment_level,Run.equipment_level+1])
		"roof": _option("RECEIVE BLESSING","Pick one pink chip for your build.")
		"cache": _option("UNSEAL CACHE","Pick one of three legendary chips.")
	if choices.is_empty():
		_option("SALVAGE","No eligible upgrades or chips remain. Collect 25 Scrap.","salvage")


func _option(title: String, desc: String, id := ""):
	var b := Button.new()
	b.position = Vector2(1208,338+choices.size()*123)
	b.size = Vector2(604,109)
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("id",id)
	Metro.button(b,choices.size(),20)
	MenuAudio.watch(b)
	var i := choices.size()
	b.draw.connect(func():
		var ink := Metro.INK if b.is_hovered() else tint
		b.draw_string(Metro.font(),Vector2(47,34),"%d  %s" % [i+1,title],HORIZONTAL_ALIGNMENT_LEFT,547,20,ink)
		b.draw_multiline_string(ThemeDB.fallback_font,Vector2(47,66),desc,HORIZONTAL_ALIGNMENT_LEFT,538,19,2,Metro.INK if b.is_hovered() else Color.WHITE))
	b.pressed.connect(_walk.bind(i))
	screen.add_child(b)
	choices.append(b)


func _walk(i: int):
	if busy or i<0 or i>=choices.size():
		return
	if playing:
		_stop()
		return
	if rider.position.distance_to(COUNTER)<100:
		_use(i)
	else:
		goal = COUNTER
		pending = i


func _input(event: InputEvent):
	if busy or is_queued_for_deletion():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode==KEY_ESCAPE:
			_leave()
		elif event.keycode in [KEY_ENTER,KEY_SPACE] or event.is_action_pressed("interact"):
			_walk(0)
		elif event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
			_walk(event.keycode-KEY_1)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pos := screen.get_local_mouse_position()
		if Rect2(1208,839,604,80).has_point(pos):
			_leave()
		elif pos.x<1145:
			if playing or pos.distance_to(Vector2(600,347))<170:
				_walk(0)
			else:
				pending = -1
				goal = _clamp_floor(pos)


func _clamp_floor(pos: Vector2) -> Vector2:
	pos.y = clampf(pos.y,512,852)
	var span := minf(408.,(916-pos.y)*1.86)
	pos.x = clampf(pos.x,600-span,600+span)
	return pos


func _process(delta: float):
	if busy:
		return
	clock += delta
	var move := Input.get_vector("move_left","move_right","move_up","move_down")
	if playing:
		move = Vector2.ZERO
	elif move!=Vector2.ZERO:
		goal = Vector2.ZERO
		pending = -1
	elif goal!=Vector2.ZERO:
		move = rider.position.direction_to(goal)
	var pos := rider.position+move*Vector2(540,390)*delta
	pos = _clamp_floor(pos)
	rider.position = pos
	var facing: String = ["e","se","s","sw","w","nw","n","ne"][posmod(roundi(move.angle()/(PI/4)),8)]
	var anim := "walk_"+facing if move!=Vector2.ZERO else "idle_n"
	if rider.sprite_frames.has_animation(anim):
		rider.play(anim)
	if goal!=Vector2.ZERO and pos.distance_to(goal)<12:
		goal = Vector2.ZERO
		var pick := pending
		pending = -1
		if pick>=0:
			_use(pick)
	screen.queue_redraw()



func _use(i: int):
	if busy or room.spent:
		return
	var id: String = choices[i].get_meta("id")
	if id=="salvage":
		Run.scrap += 25
		_finish("+25 Scrap")
		return
	match room.id:
		"den":
			Run.scrap += 25
			_pick(Run.roll_chips(3),true)
		"roof":
			var pool := Run.ChipDB.CHIPS.filter(func(c): return c.color=="pink" and Run.can_take(c.id))
			pool.shuffle()
			_pick(pool.slice(0,3).map(func(c): return c.id),false)
		"clinic":
			Run.clinic_health += 25
			Run.chips_changed.emit()
			actor.health = actor.max_health
			_finish("Health restored   /   +25 max HP")
		"server":
			var slot := Run.augments.find(id)
			Run.upgraded_augments[id] = true
			actor.abilities.cd_left[slot] *= .8
			_finish(Aug.get_aug(id).name+" upgraded")
		"armory":
			Shop.raise_level(actor)
			_finish("Equipment level %d" % Run.equipment_level)
		"market":
			if Run.scrap<8 or not Run.can_take(id):
				MenuAudio.play("denied")
				prize = "Need 8 Scrap"
				return
			Run.scrap -= 8
			purchased = true
			Run.add_chip(id)
			MenuAudio.play("chip_corrupted")
			prize = Run.chip_details(id).name+" installed"
			if room.stock.any(Run.can_take):
				_options()
			else:
				_finish(prize)
		"cache":
			_finish("Legendary cache opened",true)
		"arcade":
			if playing:
				_stop()
				return
			playing = true
			clock = 0.
			choices[0].hide()
			choices[0].queue_free()
			choices.clear()
			_option("STOP   /   SPACE","Each hit earns 10 Scrap. Land all three for a bonus chip.")
			MenuAudio.play("spin")


func _pick(ids: Array, two: bool):
	if ids.is_empty():
		Run.scrap += 25
		_finish("Collection full   /   +25 extra Scrap")
		return
	busy = true
	screen.hide()
	modal = Chips.new()
	modal.choices = ids
	modal.choose_two = two and ids.size()>1
	modal.picked.connect(func(picks,slot):
		get_tree().paused = true
		Run.add_chips(picks,slot)
		_finish("Chips installed   /   +25 Scrap" if two else "Sanctuary chip installed"))
	add_child(modal)
	modal.layer = 56


func _cursor() -> float:
	return .5+.5*sin(clock*(3.5+room.attempts*.85)-PI*.5)


func _stop():
	var win := absf(_cursor()-.5)<=.16
	room.attempts += 1
	room.hits += int(win)
	MenuAudio.play("upgrade" if win else "denied")
	clock = 0.
	if room.attempts==3:
		Run.scrap += room.hits*10
		if room.hits==3:
			var pool := Run.roll_chips(1)
			if not pool.is_empty():
				Run.add_chip(pool[0])
				_finish("+30 Scrap   /   "+Run.chip_details(pool[0]).name)
				return
		_finish("%d hits   /   +%d Scrap" % [room.hits,room.hits*10])


func _finish(message: String, guaranteed := false):
	room.spent = true
	busy = true
	screen.hide()
	if guaranteed or room.bonus:
		modal = Gold.offer(self,Run.roll_gold(3),"GOLDEN CACHE" if guaranteed else "SECRET BONUS")
		await modal.done
	else:
		MenuAudio.play("reward")
	_leave(message)


func _leave(message := ""):
	if is_queued_for_deletion():
		return
	if not room.spent and purchased:
		_finish("Black Market trade complete")
		return
	get_tree().paused = false
	closed.emit(message)
	queue_free()


func _exit_tree():
	if not is_queued_for_deletion():
		get_tree().paused = false


func _paint():
	var ink := Color("0c091b")
	var white := Color("fff6fc")
	screen.draw_rect(Rect2(-2000,-2000,6000,6000),ink)
	var poly := PackedVector2Array([Vector2(600,312),Vector2(1130,591),Vector2(600,882),Vector2(70,591)])
	for i in [0,3]:
		var a := poly[i]
		var b := poly[(i+1)%4]
		var rise := Vector2(0,-176)
		screen.draw_colored_polygon([a,b,b+rise,a+rise],tint.darkened(.88))
		for j in 14:
			var origin := a.lerp(b,j/14.)
			screen.draw_line(origin,origin+rise,ink,5)
		for j in [0,1]:
			var h: Vector2 = rise*(.8+j*.1)
			screen.draw_line(a+h,b+h,tint,5)
	screen.draw_colored_polygon(poly,Color("17142b"))
	for i in 12:
		var t := i/12.
		screen.draw_line(poly[0].lerp(poly[1],t),poly[3].lerp(poly[2],t),Color(tint,.22),2)
		screen.draw_line(poly[0].lerp(poly[3],t),poly[1].lerp(poly[2],t),Color(tint,.22),2)
	screen.draw_polyline([poly[0],poly[1],poly[2],poly[3],poly[0]],tint,5,true)
	screen.draw_set_transform(COUNTER,0,Vector2(1,.5))
	for r in range(10,0,-1):
		screen.draw_circle(Vector2.ZERO,r*14,Color(tint,.033))
	screen.draw_arc(Vector2.ZERO,76+5*sin(clock*4),0,TAU,60,tint,4,true)
	screen.draw_set_transform(Vector2.ZERO)
	screen.draw_circle(rider.position,43,Color(0,0,0,.52))
	Metro.frame(screen,Rect2(1160,115,700,844),18)
	var font := ThemeDB.fallback_font
	screen.draw_string(Metro.font(),Vector2(1210,191),"SECRET ROOM    /    %d SCRAP" % Run.scrap,HORIZONTAL_ALIGNMENT_LEFT,604,22,tint)
	screen.draw_string(Metro.font(),Vector2(1210,252),room.data[0].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,604,35,white)
	screen.draw_string(font,Vector2(1210,299),room.data[7],HORIZONTAL_ALIGNMENT_LEFT,604,24,tint)
	screen.draw_string(font,Vector2(1210,795),prize,HORIZONTAL_ALIGNMENT_LEFT,604,22,white)
	Metro.frame(screen,Rect2(1208,839,604,80),10)
	screen.draw_string(Metro.font(),Vector2(1208,889),"RETURN TO CITY    /    ESC",HORIZONTAL_ALIGNMENT_CENTER,604,21,tint)
	screen.draw_string(font,Vector2(45,984),"WASD   Move      /      E   Use      /      Click or press a number to choose",HORIZONTAL_ALIGNMENT_CENTER,1085,24,white)
	if playing:
		screen.draw_string(Metro.font(),Vector2(1210,567),"HITS  %d   /   TRIES LEFT  %d" % [room.hits,3-room.attempts],HORIZONTAL_ALIGNMENT_LEFT,600,24,white)
		screen.draw_rect(Rect2(1220,621,570,58),Color("412049"))
		screen.draw_rect(Rect2(1220+570*.34,621,570*.32,58),tint)
		screen.draw_rect(Rect2(1214+570*_cursor(),607,12,86),white)
