extends ColorRect
const Metro = preload("res://scripts/metro_ui.gd")
## The menu pauses the world, including the bounty clock. Nothing is charged
## until the final selection. Rerolling is its own transaction.
const DB = preload("res://scripts/run/station_db.gd")
const Art = preload("res://scripts/map/city_art.gd")
const Corporate = preload("res://scripts/run/corporate_vault.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const Aug = preload("res://scripts/run/augment_db.gd")
const Equip = preload("res://scripts/run/equipment_db.gd")
const Offers = preload("res://scripts/run/offer_picker.gd")
const Portrait = preload("res://scripts/run/choice_art.gd")
const MINT := Color("5befe5")
const GOLD := Color("ffce72")
const PINK := Color("ff60af")
const DIM := Color("c3bed9")
const PRICE := 15
const REROLL := 3
const SELL := 8
const SWAP := 10
const UPGRADE := 15
const SPIN := 6
const LEVEL_THREE := 25
var hub: Node
var body: Node2D
var kind: String
var options: VBoxContainer
var heading: Label
var balance: Label
var feedback: Label
var scroll: ScrollContainer
var panel: PanelContainer
var briefing: Corporate


func setup(controller: Node, machine: Node2D) -> void:
	hub = controller
	body = machine
	kind = machine.get_meta("station")
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(.012,.008,.047,.82)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(1140,610)
	panel.add_theme_stylebox_override("panel", _box(Color("191629"), Color("8d497a"),32))
	center.add_child(panel)
	Metro.panel(panel,22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 38)
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 360
	left.add_theme_constant_override("separation",14)
	row.add_child(left)
	_label(left, "PINK NEON   /   " + ("PLAYTEST" if not hub.director else "ROUND %d" % Run.round_num), PINK,18)
	var art := Control.new()
	art.custom_minimum_size.y = 236
	left.add_child(art)
	var s := Art.sprite("station_" + kind, 296, Vector2(.5,.5))
	s.offset = Vector2.ZERO
	if s.get_rect().size.y * s.scale.y > 224:
		s.scale = Vector2.ONE * 224.0 / s.get_rect().size.y
	s.position = Vector2(180,118)
	art.add_child(s)
	_label(left, DB.info(kind)[0], Color.WHITE,30)
	_label(left, DB.info(kind)[4], DIM,20)
	balance = _label(left, "", GOLD,23)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(gap)
	var leave := Button.new()
	leave.text = "Close    [Esc]"
	leave.custom_minimum_size.y = 48
	leave.add_theme_font_size_override("font_size",19)
	leave.add_theme_stylebox_override("normal", _box(Color("302945"), Color("57496c")))
	Metro.button(leave,3,24)
	MenuAudio.watch(leave)
	leave.pressed.connect(hub.close)
	left.add_child(leave)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 672
	right.add_theme_constant_override("separation",12)
	row.add_child(right)
	heading = _label(right, "", MINT,25)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(scroll)
	options = VBoxContainer.new()
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation",10)
	scroll.add_child(options)
	feedback = _label(right, "", GOLD,18)
	feedback.custom_minimum_size.y = 46
	main()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if briefing and briefing.visible:
			_leave_briefing()
		else:
			hub.close()


func _box(background: Color, edge: Color, margin := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = background
	s.set_corner_radius_all(1)
	s.set_border_width_all(2)
	s.border_color = edge
	s.set_content_margin_all(margin)
	return s


func _label(parent: Node, text: String, tint: Color, px: int) -> Label:
	var l := Label.new()
	l.text = text
	if px > 20 or tint == PINK or (px == 20 and parent.get_parent() is Button):
		l.add_theme_font_override("font",Metro.font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _page(title: String) -> void:
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	heading.text = title
	balance.text = "%d Scrap" % Run.scrap
	feedback.text = ""
	scroll.scroll_vertical = 0


func _option(title: String, detail: String, action: Callable, price := 0, tint := MINT, item_kind := "", item := {}) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 92
	var locked := price > Run.scrap
	b.disabled = locked
	if locked:
		b.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				MenuAudio.play("denied"))
	else:
		MenuAudio.watch(b)
	b.add_theme_stylebox_override("normal", _box(Metro.GLASS, Color(tint,.38)))
	b.add_theme_stylebox_override("pressed", _box(Metro.PINK, Metro.PINK))
	b.add_theme_stylebox_override("hover", _box(Metro.PINK, Metro.PINK))
	b.add_theme_stylebox_override("disabled", _box(Color("211f32"), Color("39344d")))
	Metro.marker(b,options.get_child_count(),20)
	options.add_child(b)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.offset_left = 45
	col.offset_right = -17
	col.offset_top = 10
	col.offset_bottom = -10
	if item_kind != "":
		var art := Portrait.new()
		art.setup(item_kind, item, 68)
		b.add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_KEEP_SIZE)
		art.position.x = 42
		art.modulate.a = .55 if locked else 1.0
		col.offset_left = 122
	var cost := "   /   %d Scrap" % price if price else ""
	var name_label := _label(col, title + cost, tint if not locked else DIM, 20)
	var desc := _label(col, detail if not locked else "Need %d more Scrap.  " % (price - Run.scrap) + detail, DIM, 17)
	if not locked:
		b.mouse_entered.connect(func():
			name_label.add_theme_color_override("font_color",Metro.INK)
			desc.add_theme_color_override("font_color",Metro.INK))
		b.mouse_exited.connect(func():
			name_label.add_theme_color_override("font_color",tint)
			desc.add_theme_color_override("font_color",DIM))
	col.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(85,col.get_combined_minimum_size().y + 24))
	b.pressed.connect(action)


func _back() -> void:
	_option("Back", "Return to the previous options.", _return_to_main, 0, DIM)


func _return_to_main() -> void:
	MenuAudio.play("back")
	main()


func _done(message: String, spend := true) -> void:
	if spend:
		body.set_meta("spent", true)
		body.get_node("Sprite").self_modulate = Color(.65,.63,.76)
	hub.notice(message)
	hub.close(false)


func main() -> void:
	_page("Choose an action")
	if kind in ["generator","tuner","bounty"] and hub.director and Run.round_num >= hub.director.VICTORY_ROUND:
		feedback.text = "This is the final round. No next round to modify."
		return
	match kind:
		"exchange":
			_gold_stock()
		"microchips":
			_stock()
		"generator":
			if hub.next_power != "":
				feedback.text = "A generator is already set for next round."
				return
			_option("Overload", "Cut power for the next wave. At most one working lamp stays on.", _power.bind("dark"),0,PINK)
			if hub.director and Run.round_num >= hub.director.VICTORY_ROUND-2:
				feedback.text = "No chip chests remain. Only overload is available."
			else:
				var bonus := "The next chip chest offers one extra chip to choose from."
				if Run.has("high_roller"):
					bonus = "Add one option to the next High Roller draw. You still get two chips."
				_option("Keep running", bonus, _power.bind("bonus"))
		"tuner":
			if hub.next_color != "":
				feedback.text = "Lights already tuned for next round."
				return
			_page("Choose a light color")
			for color_name in Chips.COLORS:
				if color_name != "corrupted":
					_option(color_name.capitalize(), Chips.GROUP_NAMES[color_name], _tune.bind(color_name), 0, Chips.COLORS[color_name])
		"vault", "beacon":
			var vault := kind == "vault"
			if hub.director and hub.director.phase != hub.director.Phase.CHEST:
				feedback.text = "Clear the wave, then return before continuing."
				return
			_option("Unlock vault" if vault else "Call the elite",
				"Defeat the guards and spend 8 seconds in the ring. Leaving pauses progress." if vault else "Defeat one Overseer. Win to continue.",
				_fight,0,PINK)
			if vault:
				_option("Corporate Vault   /   Legendary","Review the 60-second challenge against three elites. Healing is disabled.",_briefing,0,GOLD)
		"bounty":
			if hub.next_bounty != "":
				feedback.text = "You already accepted a bounty for next round."
				return
			_option("Steady footwork", "Clear the next round without dashing.", _contract.bind("steady"))
			_option("Beat the clock", "Clear the next round in under 40 seconds.", _contract.bind("fast"),0,PINK)
			if not body.has_meta("contract"):
				var keys := Run.Gold.CONTRACTS.keys()
				if not hub.director or Run.round_num+1 in Run.Difficulty.BOSS_ROUNDS:
					keys.erase("elite")
				body.set_meta("contract",keys.pick_random() if randf()<.30 else "")
			var key: String = body.get_meta("contract")
			if key != "" and (not hub.director or Run.round_num+1 < hub.director.VICTORY_ROUND) and not (key=="elite" and Run.round_num+1 in Run.Difficulty.BOSS_ROUNDS):
				var data: Array = Run.Gold.CONTRACTS[key]
				_option("Legendary   /   "+data[0],data[1],_contract.bind(key),0,GOLD)
		"fence":
			_page("Choose a chip to sell or fuse")
			if Run.chips.size() >= 3 or Run.gold.size() >= 2:
				_option("Legendary fusion","Trade five same-color chips, three corrupted chips or two legendaries.",_fusion_menu,0,GOLD)
			for id in Run.chip_ids():
				var data := Run.chip_details(id)
				_option(_chip_label(data), _description(data), _fence.bind(id),0,Chips.ink(data.color), "chip", data)
			if Run.chips.is_empty() and Run.gold.size()<2:
				feedback.text = "Come back with a chip to sell or trade."
		"rehab":
			_page("Choose an augment")
			for i in Run.active_augments().size():
				var a := Aug.get_aug(Run.augments[i])
				_option(Run.SLOT_KEYS[i] + "    " + a.name, a.desc, _rehab.bind(i),0,Chips.COLORS[a.color], "augment", a)
		"workbench":
			var e := Equip.get_eq(Run.equipment)
			_page("%s   /   Level %d" % [e.name, Run.equipment_level])
			if Run.equipment_level == 1:
				_option("Level 2", "Reduce equipment cooldown by 20% for this run.", _workbench, UPGRADE, MINT, "equipment", e)
			elif Run.equipment_level == 2:
				_option("Level 3", "Bank a second charge and gain a bonus on use. " + hub.player.abilities.equipment_bonus(), _workbench, LEVEL_THREE, MINT, "equipment", e)
			else:
				feedback.text = "Maximum level. " + hub.player.abilities.equipment_bonus()
		"slots":
			_option("Spin", "3% legendary jackpot. Otherwise win a chip, healing or an equipment upgrade. One spin.", _spin,SPIN,GOLD)
	if not hub.director and kind in ["generator","tuner","bounty"]:
		feedback.text = "Playtest applies this to the current cell immediately."


func _description(data: Dictionary) -> String:
	return data.desc + ("   /   " + data.bad if data.has("bad") else "")


func _chip_label(data: Dictionary) -> String:
	if data.color == "corrupted":
		return data.name + "   /   Once per run"
	return "%s   ×%d/%d" % [data.name, data.stack, Run.STACK_LIMIT]


func _set_warning(give: Array) -> String:
	var lost := []
	for n in Run.set_counts:
		var current: int = Run.set_counts[n]
		if current<2: continue
		var left := current
		for id in Run.Sets.ALL[n][1]:
			if Run.has(id) and give.count(id)>=Run.copies(id): left -= 1
		if left<current: lost.append("%s %d/3 → %d/3" % [Run.Sets.ALL[n][0],current,left])
	return "   /   " + ", ".join(lost) if lost else ""


func _stock() -> void:
	_page("Choose a microchip")
	var ids: Array = body.get_meta("stock", [])
	ids = ids.filter(Run.can_take)
	if ids.is_empty():
		ids = Run.roll_chips(3)
	body.set_meta("stock", ids)
	for id in ids:
		var data := Run.chip_details(id, true)
		var detail := _description(data)
		if not Run.has(id):
			for n in Run.Sets.matching(id,Run.set_counts):
				if Run.set_counts.has(n):
					detail += "   /   %s %d/3" % [Run.Sets.ALL[n][0],Run.set_counts[n]+1]
		_option(_chip_label(data), detail, _buy.bind(id),PRICE,Chips.ink(data.color), "chip", data)
	if ids.is_empty():
		feedback.text = "All chips collected."
	else:
		_option("Reroll", "Refresh these offers.", _reroll, REROLL, GOLD)


func _reroll() -> void:
	if Run.scrap < REROLL:
		return
	MenuAudio.play("reroll")
	Run.scrap -= REROLL
	body.remove_meta("stock")
	_stock()


func _buy(id: String, slot := -1) -> void:
	if Run.scrap < PRICE or not Run.can_take(id):
		return
	if id == "capacitor" and slot < 0 and Run.active_augments().size() > 1:
		MenuAudio.play("slot")
		_page("Choose the extra charge")
		for i in Run.active_augments().size():
			var a := Aug.get_aug(Run.augments[i])
			var charges := 1 + Run.capacitor_slots.count(i)
			var detail := "%s   /   %d → %d charges" % [a.name, charges, charges + 1]
			_option(Run.SLOT_KEYS[i], detail, _buy.bind(id, i), PRICE, Chips.COLORS[a.color], "augment", a)
		_back()
		return
	Run.scrap -= PRICE
	Run.add_chip(id, maxi(0, slot))
	MenuAudio.chips([id])
	_done("Installed   /   " + _chip_label(Run.chip_details(id)))


func _fence(id: String) -> void:
	MenuAudio.play("page")
	var chip := Run.chip_details(id)
	_page(_chip_label(chip))
	var detail := "Remove one copy and its color bonus contribution."
	if chip.color == "corrupted":
		detail = "You cannot collect this chip again this run."
	elif id == "capacitor":
		detail = "Remove the most recent extra charge from %s." % Run.SLOT_KEYS[Run.capacitor_slots.back()]
	_option("Sell one for %d Scrap" % SELL, detail+_set_warning([id]), _sell.bind(id),0,GOLD, "chip", chip)
	for other in Run.chip_ids():
		var data := Run.chip_details(other)
		if data.color == chip.color and (other != id or Run.copies(id) >= 2):
			var title: String = "Fuse two copies" if other == id else "Fuse with " + data.name
			_option(title, "Trade both for a different random %s chip." % chip.color+_set_warning([id,other]), _fuse.bind(id,other),0,Chips.ink(data.color), "chip", data)
	_back()


func _sell(id: String) -> void:
	if not Run.exchange_chips([id]):
		return
	MenuAudio.play("sell")
	Run.scrap += SELL
	_done("Sold   /   +%d Scrap" % SELL, false)


func _fuse(first: String, second: String) -> void:
	if not Run.has(first) or not Run.has(second):
		return
	var color_name: String = Run.chip_details(first).color
	if Run.chip_details(second).color != color_name:
		return
	var candidates := Chips.CHIPS.filter(func(c): return c.color == color_name and c.id not in [first, second] and Run.can_take(c.id))
	if candidates.is_empty():
		MenuAudio.play("denied")
		feedback.text = "No other chip of this color is available."
		return
	var id: String = candidates.pick_random().id
	if Run.exchange_chips([first,second], id):
		MenuAudio.play("fuse")
		MenuAudio.chips([id],.25)
		_done("Fused   /   " + _chip_label(Run.chip_details(id)), false)


func _rehab(index: int) -> void:
	MenuAudio.play("page")
	var id: String = Run.augments[index]
	_page(Run.SLOT_KEYS[index] + "    " + Aug.get_aug(id).name)
	if not Run.upgraded_augments.has(id):
		_option("Upgrade", "Reduce this augment’s cooldown by 20%.", _upgrade.bind(index), UPGRADE, GOLD, "augment", Aug.get_aug(id))
	var key := "swap_" + id
	if not body.has_meta(key):
		body.set_meta(key, Offers.roll("augment",3,Run.augments,true))
	for replacement in body.get_meta(key):
		if replacement not in Run.augments:
			var a := Aug.get_aug(replacement)
			_option("Swap for " + a.name, a.desc, _swap.bind(index,replacement), SWAP, Chips.COLORS[a.color], "augment", a)
	_back()


func _upgrade(index: int) -> void:
	if Run.scrap < UPGRADE:
		return
	MenuAudio.play("upgrade")
	Run.scrap -= UPGRADE
	Run.upgraded_augments[Run.augments[index]] = true
	hub.player.abilities.cd_left[index] *= .8
	_done("Upgraded   /   " + Aug.get_aug(Run.augments[index]).name)


func _swap(index: int, id: String) -> void:
	if Run.scrap < SWAP:
		return
	MenuAudio.play("swap")
	Run.scrap -= SWAP
	Run.equip_augment(index, id)
	hub.player.abilities.sync_augments()
	_done(Run.SLOT_KEYS[index] + "   /   " + Aug.get_aug(id).name)


func _workbench() -> void:
	var cost := UPGRADE if Run.equipment_level == 1 else LEVEL_THREE
	if Run.scrap < cost or Run.equipment_level >= 3:
		return
	MenuAudio.play("upgrade")
	Run.scrap -= cost
	_level_up()
	main()
	if Run.equipment_level < 3:
		feedback.text = "Upgrade complete. Level %d." % Run.equipment_level


func _level_up() -> void:
	raise_level(hub.player)


static func raise_level(actor) -> void:
	if Run.equipment_level>=3:
		return
	Run.equipment_level += 1
	if Run.equipment_level == 2:
		actor.abilities.cd_left[4] *= .8
	else:
		actor.abilities.charges[4] += 1


func _spin() -> void:
	if Run.scrap < SPIN:
		return
	MenuAudio.play("spin")
	Run.scrap -= SPIN
	if randf()<.03:
		_gold_prize(Run.roll_gold(1),"JACKPOT")
		return
	var result := randi_range(0,3)
	if result < 2:
		var pool := Chips.CHIPS.filter(func(c): return (c.color == "corrupted") == (result == 1) and Run.can_take(c.id))
		if not pool.is_empty():
			var chip: Dictionary = pool.pick_random()
			Run.exchange_chips([], chip.id)
			MenuAudio.chips([chip.id],.36)
			_done("Spin   /   " + _chip_label(Run.chip_details(chip.id)) + "   /   " + chip.color.capitalize())
			return
	elif result == 2 and hub.player.health < hub.player.max_health:
		hub.player.heal(hub.player.max_health * .35)
		MenuAudio.after("heal",.36)
		_done("Spin   /   Health restored")
		return
	elif result == 3 and Run.equipment_level < 3:
		_level_up()
		MenuAudio.after("upgrade",.36)
		_done("Spin   /   Equipment level %d" % Run.equipment_level)
		return
	MenuAudio.after("sell",.36)
	Run.scrap += 12
	_done("Prize already full   /   +12 Scrap")


func _power(choice: String) -> void:
	if not hub.director and choice == "bonus":
		# F6 has no wave chest, so let the player try the extra choice here.
		var rewards := Run.chest_offers(1)
		if rewards.is_empty():
			feedback.text = "All chips collected."
			return
		MenuAudio.play("bonus")
		if Run.has("high_roller"):
			MenuAudio.chips(rewards,.3)
			Run.add_chips(rewards)
			var names := rewards.map(func(id): return Run.chip_details(id).name)
			_done("High Roller   /   " + " + ".join(names))
			return
		_page("Playtest chest   /   +1 choice")
		for id in rewards:
			var data := Run.chip_details(id, true)
			_option(_chip_label(data), _description(data), _sample_chip.bind(id), 0, Chips.ink(data.color), "chip", data)
		return
	MenuAudio.play(choice)
	hub.next_power = choice
	if not hub.director:
		hub.start_round(hub.terrain)
	_done("Generator   /   " + ("Blackout" if choice == "dark" else "+1 option in the next chip chest"))


func _sample_chip(id: String) -> void:
	Run.exchange_chips([], id)
	MenuAudio.chips([id])
	_done("Playtest chest   /   " + _chip_label(Run.chip_details(id)))


func _tune(color_name: String) -> void:
	MenuAudio.play("tune",1.0 + Chips.COLORS.keys().find(color_name)*.055)
	hub.next_color = color_name
	if not hub.director:
		hub.start_round(hub.terrain)
	_done("Light tuner   /   " + color_name.capitalize())


func _contract(choice: String) -> void:
	hub.next_bounty = choice
	if not hub.director:
		if not hub.start_encounter("practice", body):
			MenuAudio.play("denied")
			hub.next_bounty = ""
			feedback.text = "No clear spawn point. Try moving to open ground."
			return
		hub.start_round(hub.terrain)
	MenuAudio.play("contract")
	_done("Bounty accepted")


func _fight() -> void:
	if hub.start_encounter(kind, body):
		MenuAudio.play(kind)
		_done("Vault breached" if kind == "vault" else "Elite summoned")
	else:
		MenuAudio.play("denied")
		feedback.text = "No clear spawn point. Try moving to open ground."


func _gold_prize(ids: Array, title: String, trade := []):
	_done(title,kind != "fence")
	preload("res://scripts/run/gold_picker.gd").offer(hub,ids,title,trade)


func _gold_stock():
	_page("Gold Exchange   /   Buy one")
	var stock: Array = body.get_meta("gold_stock",[]).filter(func(id): return id not in Run.gold)
	for id in Run.roll_gold(15):
		if stock.size() == 3:
			break
		if id not in stock:
			stock.append(id)
	body.set_meta("gold_stock",stock)
	for id in stock:
		var data: Array = Run.Gold.ITEMS[id]
		_option(data[0],data[2],_gold_buy.bind(id),Run.Gold.PRICE,GOLD)
	_option("Reroll","Replace all three offers.",_gold_refresh,Run.Gold.REROLL)


func _gold_refresh():
	if Run.scrap >= Run.Gold.REROLL:
		Run.scrap -= Run.Gold.REROLL
		var old: Array = body.get_meta("gold_stock")
		body.set_meta("gold_stock",Run.roll_gold(15).filter(func(id): return id not in old).slice(0,3))
		MenuAudio.play("reroll")
		_gold_stock()


func _gold_buy(id: String):
	if Run.scrap >= Run.Gold.PRICE and id in body.get_meta("gold_stock") and id not in Run.gold:
		Run.scrap -= Run.Gold.PRICE
		_gold_prize([id],"GOLD EXCHANGE")


func _briefing():
	if not briefing:
		briefing = Corporate.new()
		panel.get_parent().add_child(briefing)
		briefing.back.pressed.connect(_leave_briefing)
		briefing.begin.pressed.connect(_corporate)
	panel.hide()
	briefing.error = ""
	briefing.show()
	MenuAudio.play("inspect")


func _leave_briefing():
	briefing.hide()
	panel.show()
	MenuAudio.play("back")


func _corporate():
	if hub.start_encounter("corporate",body):
		body.get_node("Sprite").texture = Corporate.ART
		MenuAudio.play("vault")
		_done("Corporate Vault   /   Stay in the ring!")
	else:
		briefing.error = "No clear spawn points. Move to open ground."
		MenuAudio.play("denied")


func _fusion_menu():
	_page("Legendary fusion")
	for hue in Chips.COLORS:
		var n := 3 if hue == "corrupted" else 5
		var count := Run.chips.filter(func(id): return Chips.get_chip(id).color == hue).size()
		if count >= n and not Run.roll_gold(1,hue).is_empty():
			var desc := "Choose one of three unusual legendaries." if n == 3 else "Receive one random legendary of this color."
			_option("Trade %d %s chips" % [n,hue],desc,_fuel.bind(hue,[]),0,GOLD)
	for i in Run.gold.size():
		for j in range(i+1,Run.gold.size()):
			var pair := [Run.gold[i],Run.gold[j]]
			var names: String = Run.Gold.ITEMS[pair[0]][0]+" + "+Run.Gold.ITEMS[pair[1]][0]
			_option("Trade "+names,"Give up both for one of five new legendaries.",_gold_prize.bind(Run.roll_gold(5),"LEGENDARY FUSION",pair),0,GOLD)
	if options.get_child_count()==0:
		feedback.text = "No eligible trades. You may already own all gold chips in that color."
	_back()


func _fuel(hue: String, selected: Array):
	var n := 3 if hue == "corrupted" else 5
	_page("Select %s chips   /   %d of %d" % [hue,selected.size(),n])
	var names := ", ".join(selected.map(func(id): return Chips.get_chip(id).name))
	if selected.size()==n:
		_option("Confirm fusion","Consume "+names+_set_warning(selected),_gold_fuse.bind(hue,selected),0,GOLD)
	else:
		feedback.text = names
		for id in Run.chip_ids():
			var data := Chips.get_chip(id)
			var left := Run.copies(id)-selected.count(id)
			if data.color == hue and left>0:
				_option("%s x%d" % [data.name,left],data.desc,_fuel.bind(hue,selected+[id]))
	_option("Cancel","Keep these chips.",_fusion_menu)


func _gold_fuse(hue: String, selected: Array):
	if selected.size() != (3 if hue=="corrupted" else 5) or selected.any(func(id): return Chips.get_chip(id).color != hue):
		return
	var ids := Run.roll_gold(3 if hue=="corrupted" else 1,hue)
	if not ids.is_empty() and Run.exchange_chips(selected):
		MenuAudio.play("fuse")
		_gold_prize(ids,"LEGENDARY FUSION")
