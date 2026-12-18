extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
## Normal chests offer a choice. High Roller reveals both rewards as a single draw.

signal picked(ids: Array, capacitor_target: int)

const Card = preload("res://scripts/run/choice_card.gd")
const AugDB = preload("res://scripts/run/augment_db.gd")

const GoldPicker = preload("res://scripts/run/gold_picker.gd")
var salvage := 0
var heading := ""
var gold_id := ""
var choose_two := false
var copy_pool := []
var copy_page := 0
var choices: Array = []
var _root: Control
var _cards: Array = []
var _asking_ability := false
var _chosen: Array = []
var _reveal := false
var _continue: Button
var _t := 0.0


func prepare_chest(bonus := 0, eligible := true, guaranteed_gold := false) -> void:
	choices = Run.chest_offers(bonus)
	_reveal = Run.drawback("high_roller") or choices.is_empty()
	choose_two = Run.has("high_roller") and not _reveal and choices.size() > 1
	var stage := preload("res://scripts/run/combat_clock.gd").stage(int(Run.combat_seconds),Run.round_num)
	if eligible and (guaranteed_gold or randf() < Run.Gold.CHANCE[stage]):
		gold_id = Run.roll_gold(1)[0]
		if choices.size() >= 2:
			choices.pop_back()
		MenuAudio.play("gold")


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	_make_cards()
	if salvage>0:
		var sell := Button.new()
		sell.text = "[2]   SALVAGE   /   +%d SCRAP" % salvage
		sell.focus_mode = Control.FOCUS_NONE
		sell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		MenuAudio.watch(sell)
		Metro.button(sell,1,18)
		sell.size = Vector2(376,56)
		sell.position = _root.get_viewport_rect().size*.5+Vector2(-188,325)
		sell.pressed.connect(choose.bind(1))
		_root.add_child(sell)
		_cards.append(sell)
	if _reveal:
		MenuAudio.play("reveal")
		_continue = Button.new()
		MenuAudio.watch(_continue)
		_continue.text = "CONTINUE    [ENTER]"
		_continue.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_continue.focus_mode = Control.FOCUS_NONE
		_continue.add_theme_font_size_override("font_size", 19)
		_continue.add_theme_color_override("font_color", Color("#ffadd5"))
		for state in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("#321629") if state == "normal" else Color("#76244e")
			box.border_color = Color("#ff4994")
			box.set_border_width_all(2)
			_continue.add_theme_stylebox_override(state, box)
		Metro.button(_continue,0,18)
		_continue.size = Vector2(294, 54)
		_continue.position = _root.get_viewport_rect().size * .5 + Vector2(-147, 339 if not choices.is_empty() or gold_id!="" else -27)
		_continue.pressed.connect(choose.bind(0))
		_root.add_child(_continue)


func _make_cards() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var ids := Run.active_augments() if _asking_ability else choices
	if _asking_ability and "power_trip" in _chosen and Run.Gold.UNLOCK not in Run.gold:
		ids = ids.slice(0, 3)
	var show_gold := gold_id != "" and not _asking_ability
	var n: int = ids.size()+int(show_gold)
	var view := _root.get_viewport_rect().size
	var cw := 376.0 if n <= 4 else 338.0
	var ch := 406.0 if _asking_ability else 542.0
	var gap := 30.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		if show_gold and i == ids.size():
			var gold := Button.new()
			gold.flat = true
			gold.focus_mode = Control.FOCUS_NONE
			gold.size = Vector2(cw,ch)
			gold.position = Vector2((view.x-total)*.5+i*(cw+gap),(view.y-ch)*.5+35)
			var displayed := gold_id
			gold.draw.connect(func(): GoldPicker.card(gold,displayed,Rect2(Vector2.ZERO,gold.size),i,gold.is_hovered(),_t))
			if not _reveal:
				gold.pressed.connect(choose.bind(i))
				MenuAudio.watch(gold)
			_root.add_child(gold)
			_cards.append(gold)
			continue
		var card := Card.new()
		if _asking_ability:
			card.setup(i, "augment", AugDB.get_aug(ids[i]), Run.SLOT_KEYS[i], Vector2(cw, ch), true)
		else:
			card.setup(i, "chip", Run.chip_details(ids[i], true), "", Vector2(cw, ch))
		if _reveal:
			for id in ids:
				if Run.ChipDB.get_chip(id).color == card.data.color:
					card.rewards_of_color += 1
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			card.selected.connect(choose)
		card.position = Vector2((view.x - total) * .5 + i * (cw + gap), (view.y - ch) * .5 + 35.0)
		_root.add_child(card)
		_cards.append(card)


func _process(delta: float) -> void:
	_t += delta
	if gold_id and not _asking_ability and not _cards.is_empty():
		_cards.back().queue_redraw()
	_root.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _asking_ability and not _reveal and not salvage and copy_pool.size()<=3:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			for card in _cards:
				if card is Card and card.hover and card.recipes.size()>1:
					var direction := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
					card.recipe_index = posmod(card.recipe_index+direction,card.recipes.size())
					get_viewport().set_input_as_handled()
					return
	if copy_pool.size()>3 and not _asking_ability:
		var shift := 0
		if event is InputEventKey and event.pressed and not event.echo:
			shift = int(event.keycode==KEY_RIGHT)-int(event.keycode==KEY_LEFT)
		if event is InputEventMouseButton and event.pressed:
			shift = int(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)-int(event.button_index==MOUSE_BUTTON_WHEEL_UP)
		if shift:
			copy_page = posmod(copy_page+shift,ceili(copy_pool.size()/3.))
			choices = copy_pool.slice(copy_page*3,copy_page*3+3)
			_make_cards()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if _reveal:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				choose(0)
				get_viewport().set_input_as_handled()
			return
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _cards.size():
			choose(k)
			get_viewport().set_input_as_handled()


func choose(i: int) -> void:
	if is_queued_for_deletion():
		return
	if salvage>0 and i==1:
		_finish()
		return
	if _asking_ability:
		_finish(i)
		return
	if gold_id != "" and (_reveal or i == choices.size()):
		var id := gold_id
		gold_id = ""
		if Run.gold.size() == Run.Gold.CAP:
			var modal = GoldPicker.offer(self,[id],"LEGENDARY")
			modal.choose(0)
			await modal.done
		else:
			Run.install_gold(id)
			MenuAudio.play("upgrade")
		if _reveal:
			_chosen = choices
	elif _reveal:
		_chosen = choices
	else:
		_chosen.append(choices[i])
		if choose_two:
			choices.remove_at(i)
	if choose_two:
		choose_two = false
		_make_cards()
		return
	if "capacitor" in _chosen and Run.active_augments().size() > 1:
		_reveal = false
		if _continue:
			_continue.queue_free()
		MenuAudio.play("slot")
		_asking_ability = true
		_make_cards()
		return
	_finish()


func _finish(target := 0) -> void:
	get_tree().paused = false
	if _chosen.is_empty():
		MenuAudio.play("upgrade")
	else:
		MenuAudio.chips(_chosen)
	picked.emit(_chosen, target)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var title := "CHOOSE AN ABILITY FOR THE EXTRA CHARGE" if _asking_ability else "CHOOSE A MICROCHIP"
	if heading and not _asking_ability: title = heading
	var sub := "Choose two chips   /   First pick" if choose_two else "Click a card or press its number"
	if salvage>0:
		title = "CORRUPTED RIVAL   /   BOUNTY"
		sub = "Install the chip [1] or take the scrap [2]."
	if not copy_pool.is_empty() and not _asking_ability:
		title = "DEEP NET   /   COPY ×3"
		sub = "Add three copies. Corrupted penalties also apply."
		if copy_pool.size()>3: sub += "    /    Wheel or ← →    %d / %d" % [copy_page+1,ceili(copy_pool.size()/3.)]
	if _reveal:
		title = "HIGH ROLLER" if not choices.is_empty() else "COLLECTION COMPLETE"
		sub = "Both chips are yours." if choices.size()+int(gold_id!="") == 2 else "You found the last remaining chip."
		if choices.is_empty() and gold_id!="":
			title = "LEGENDARY CHIP"
		elif choices.is_empty():
			sub = "You've collected every microchip."
	var w := Metro.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - (286.0 if _asking_ability else 360.0)
	Metro.frame(_root,Rect2((view.x-w)*.5-68,y-58,w+136,77),12)
	Metro.stop(_root,Vector2((view.x-w)*.5-34,y-16),Metro.PINK,13)
	Metro.stop(_root,Vector2((view.x+w)*.5+34,y-16),Metro.ROUTE[1],13)
	_root.draw_string(Metro.font(), Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 61), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
	if _asking_ability or _reveal or salvage>0: return
	for card in _cards:
		if not card is Card or not card.hover or not card.recipes: continue
		var n: int = card.recipes[card.recipe_index]
		var projected: int = Run.set_counts.get(n,0)+int(not Run.has(card.data.id))
		var set_data: Array = Run.Sets.ALL[n]
		var labels := []
		for id in set_data[1]:
			labels.append(("✓ " if Run.has(id) else "+ " if id==card.data.id else "○ ")+Run.chip_details(id).name)
		var at := view*.5+Vector2(-615,333)
		var tint: Color = Card.SetArt.colors(n)[0]
		_root.draw_rect(Rect2(at,Vector2(1230,144)),Color("16112a"))
		_root.draw_rect(Rect2(at,Vector2(5,144)),tint)
		Card.SetArt.emblem(_root,at+Vector2(80,72),n,54,_t)
		_root.draw_string(font,at+Vector2(165,39),"%s  %d/3    /    " % [set_data[0].to_upper(),projected]+"    ".join(labels),HORIZONTAL_ALIGNMENT_LEFT,1045,20,tint)
		if card.recipes.size()>1 and copy_pool.size()<=3:
			_root.draw_string(font,at+Vector2(13,139),"Scroll  %d/%d" % [card.recipe_index+1,card.recipes.size()],HORIZONTAL_ALIGNMENT_CENTER,134,16,Color.WHITE)
		var copy: String = Run.Sets.effect(n,Run.character) if projected==3 else set_data[2]
		_root.draw_multiline_string(font,at+Vector2(165,80),copy,HORIZONTAL_ALIGNMENT_LEFT,1030,21,3,Color.WHITE)
		break
