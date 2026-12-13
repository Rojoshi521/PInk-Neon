extends ColorRect
## The menu pauses the world, including the bounty clock. Nothing is charged
## until the final selection. Rerolling is its own transaction.
const DB = preload("res://scripts/run/station_db.gd")
const Art = preload("res://scripts/map/city_art.gd")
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
var hub: Node
var body: Node2D
var kind: String
var options: VBoxContainer
var heading: Label
var balance: Label
var feedback: Label
var scroll: ScrollContainer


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
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1140,610)
	panel.add_theme_stylebox_override("panel", _box(Color("191629"), Color("8d497a"),32))
	center.add_child(panel)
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
	if s.get_rect().size.y * s.scale.y > 224:
		s.scale = Vector2.ONE * 224.0 / s.get_rect().size.y
	s.position = Vector2(180,118)
	art.add_child(s)
	_label(left, DB.ITEMS[kind][0], Color.WHITE,30)
	_label(left, DB.ITEMS[kind][4], DIM,20)
	balance = _label(left, "", GOLD,23)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(gap)
	var leave := Button.new()
	leave.text = "Close    [Esc]"
	leave.custom_minimum_size.y = 48
	leave.add_theme_font_size_override("font_size",19)
	leave.add_theme_stylebox_override("normal", _box(Color("302945"), Color("57496c")))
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
		hub.close()


func _box(background: Color, edge: Color, margin := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = background
	s.set_corner_radius_all(10)
	s.set_border_width_all(2)
	s.border_color = edge
	s.set_content_margin_all(margin)
	return s


func _label(parent: Node, text: String, tint: Color, px: int) -> Label:
	var l := Label.new()
	l.text = text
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
	b.add_theme_stylebox_override("normal", _box(Color("292540"), Color(tint,.38)))
	b.add_theme_stylebox_override("pressed", _box(Color("493050"), tint))
	b.add_theme_stylebox_override("hover", _box(Color("393254"), tint))
	b.add_theme_stylebox_override("disabled", _box(Color("211f32"), Color("39344d")))
	options.add_child(b)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.offset_left = 17
	col.offset_right = -17
	col.offset_top = 10
	col.offset_bottom = -10
	if item_kind != "":
		var art := Portrait.new()
		art.setup(item_kind, item, 68)
		b.add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_KEEP_SIZE)
		art.position.x = 12
		art.modulate.a = .55 if locked else 1.0
		col.offset_left = 94
	var cost := "   /   %d Scrap" % price if price else ""
	_label(col, title + cost, tint if not locked else DIM, 20)
	_label(col, detail if not locked else "Need %d more Scrap.  " % (price - Run.scrap) + detail, DIM, 17)
	col.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(85,col.get_combined_minimum_size().y + 24))
	b.pressed.connect(action)


func _back() -> void:
	_option("Back", "Return to the previous options.", main, 0, DIM)


func _done(message: String, spend := true) -> void:
	if spend:
		body.set_meta("spent", true)
		body.get_node("Sprite").self_modulate = Color(.65,.63,.76)
	hub.notice(message)
	hub.close()


func main() -> void:
	_page("Choose an action")
	if kind in ["generator","tuner","bounty"] and hub.director and Run.round_num >= hub.director.VICTORY_ROUND:
		feedback.text = "This is the final round. No next round to modify."
		return
	match kind:
		"microchips":
			_stock()
		"generator":
			if hub.next_power != "":
				feedback.text = "A generator is already set for next round."
				return
			_option("Overload", "Cut power for the next wave. At most one working lamp stays on.", _power.bind("dark"),0,PINK)
			if hub.director and Run.round_num + 1 == hub.director.VICTORY_ROUND:
				feedback.text = "The final wave has no chest. Only overload is available."
			else:
				var bonus := "The next round’s chest offers one extra chip to choose from."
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
				feedback.text = "Clear the wave, then return before opening the chest."
				return
			_option("Unlock vault" if vault else "Call the elite",
				"Defeat the guards and spend 8 seconds in the ring. Leaving pauses progress." if vault else "Defeat one Overseer. The normal chest waits until you win.",
				_fight,0,PINK)
		"bounty":
			if hub.next_bounty != "":
				feedback.text = "You already accepted a bounty for next round."
				return
			_option("Steady footwork", "Clear the next round without dashing.", _contract.bind("steady"))
			_option("Beat the clock", "Clear the next round in under 40 seconds.", _contract.bind("fast"),0,PINK)
		"fence":
			_page("Choose a chip to sell or fuse")
			for id in Run.chip_ids():
				var data := Run.chip_details(id)
				_option(_chip_label(data), _description(data), _fence.bind(id),0,Chips.COLORS[data.color], "chip", data)
			if Run.chips.is_empty():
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
				_option("Level 3", "Bank a second charge and gain a bonus on use. " + hub.player.abilities.equipment_bonus(), _workbench, 25, MINT, "equipment", e)
			else:
				feedback.text = "Maximum level. " + hub.player.abilities.equipment_bonus()
		"slots":
			_option("Spin", "Equal odds of a normal chip, a corrupted chip, healing or an equipment upgrade. One spin per machine.", _spin,SPIN,GOLD)
	if not hub.director and kind in ["generator","tuner","bounty"]:
		feedback.text = "Playtest applies this to the current cell immediately."


func _description(data: Dictionary) -> String:
	return data.desc + ("   /   " + data.bad if data.has("bad") else "")


func _chip_label(data: Dictionary) -> String:
	if data.color == "corrupted":
		return data.name + "   /   Once per run"
	return "%s   ×%d/%d" % [data.name, data.stack, Run.STACK_LIMIT]


func _stock() -> void:
	_page("Choose a microchip")
	var ids: Array = body.get_meta("stock", [])
	ids = ids.filter(Run.can_take)
	if ids.is_empty():
		ids = Run.roll_chips(3)
	body.set_meta("stock", ids)
	for id in ids:
		var data := Run.chip_details(id, true)
		_option(_chip_label(data), _description(data), _buy.bind(id),PRICE,Chips.COLORS[data.color], "chip", data)
	if ids.is_empty():
		feedback.text = "All chips collected."
	else:
		_option("Reroll", "Refresh these offers.", _reroll, REROLL, GOLD)


func _reroll() -> void:
	if Run.scrap < REROLL:
		return
	Run.scrap -= REROLL
	body.remove_meta("stock")
	_stock()


func _buy(id: String, slot := -1) -> void:
	if Run.scrap < PRICE or not Run.can_take(id):
		return
	if id == "capacitor" and slot < 0 and Run.active_augments().size() > 1:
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
	_done("Installed   /   " + _chip_label(Run.chip_details(id)))


func _fence(id: String) -> void:
	var chip := Run.chip_details(id)
	_page(_chip_label(chip))
	var detail := "Remove one copy and its color bonus contribution."
	if chip.color == "corrupted":
		detail = "You cannot collect this chip again this run."
	elif id == "capacitor":
		detail = "Remove the most recent extra charge from %s." % Run.SLOT_KEYS[Run.capacitor_slots.back()]
	_option("Sell one for %d Scrap" % SELL, detail, _sell.bind(id),0,GOLD, "chip", chip)
	for other in Run.chip_ids():
		var data := Run.chip_details(other)
		if data.color == chip.color and (other != id or Run.copies(id) >= 2):
			var title: String = "Fuse two copies" if other == id else "Fuse with " + data.name
			_option(title, "Trade both for a different random %s chip." % chip.color, _fuse.bind(id,other),0,Chips.COLORS[data.color], "chip", data)
	_back()


func _sell(id: String) -> void:
	if not Run.exchange_chips([id]):
		return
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
		feedback.text = "No other chip of this color is available."
		return
	var id: String = candidates.pick_random().id
	if Run.exchange_chips([first,second], id):
		_done("Fused   /   " + _chip_label(Run.chip_details(id)), false)


func _rehab(index: int) -> void:
	var id: String = Run.augments[index]
	_page(Run.SLOT_KEYS[index] + "    " + Aug.get_aug(id).name)
	if not Run.upgraded_augments.has(id):
		_option("Upgrade", "Reduce this augment’s cooldown by 20%.", _upgrade.bind(index), UPGRADE, GOLD, "augment", Aug.get_aug(id))
	var key := "swap_" + id
	if not body.has_meta(key):
		body.set_meta(key, Offers.roll("augment",3,Run.augments))
	for replacement in body.get_meta(key):
		if replacement not in Run.augments:
			var a := Aug.get_aug(replacement)
			_option("Swap for " + a.name, a.desc, _swap.bind(index,replacement), SWAP, Chips.COLORS[a.color], "augment", a)
	_back()


func _upgrade(index: int) -> void:
	if Run.scrap < UPGRADE:
		return
	Run.scrap -= UPGRADE
	Run.upgraded_augments[Run.augments[index]] = true
	hub.player.abilities.cd_left[index] *= .8
	_done("Upgraded   /   " + Aug.get_aug(Run.augments[index]).name)


func _swap(index: int, id: String) -> void:
	if Run.scrap < SWAP:
		return
	Run.scrap -= SWAP
	Run.augments[index] = id
	hub.player.abilities.sync_augments()
	_done(Run.SLOT_KEYS[index] + "   /   " + Aug.get_aug(id).name)


func _workbench() -> void:
	var cost := UPGRADE if Run.equipment_level == 1 else 25
	if Run.scrap < cost or Run.equipment_level >= 3:
		return
	Run.scrap -= cost
	_level_up()
	main()
	if Run.equipment_level < 3:
		feedback.text = "Upgrade complete. Level %d." % Run.equipment_level


func _level_up() -> void:
	Run.equipment_level += 1
	if Run.equipment_level == 2:
		hub.player.abilities.cd_left[4] *= .8
	else:
		hub.player.abilities.charges[4] += 1


func _spin() -> void:
	if Run.scrap < SPIN:
		return
	Run.scrap -= SPIN
	var result := randi_range(0,3)
	if result < 2:
		var pool := Chips.CHIPS.filter(func(c): return (c.color == "corrupted") == (result == 1) and Run.can_take(c.id))
		if not pool.is_empty():
			var chip: Dictionary = pool.pick_random()
			Run.exchange_chips([], chip.id)
			_done("Spin   /   " + _chip_label(Run.chip_details(chip.id)) + "   /   " + chip.color.capitalize())
			return
	elif result == 2 and hub.player.health < hub.player.max_health:
		hub.player.heal(hub.player.max_health * .35)
		_done("Spin   /   Health restored")
		return
	elif result == 3 and Run.equipment_level < 3:
		_level_up()
		_done("Spin   /   Equipment level %d" % Run.equipment_level)
		return
	Run.scrap += 12
	_done("Prize already full   /   +12 Scrap")


func _power(choice: String) -> void:
	if not hub.director and choice == "bonus":
		# F6 has no wave chest, so let the player try the extra choice here.
		var rewards := Run.chest_offers(1)
		if rewards.is_empty():
			feedback.text = "All chips collected."
			return
		if Run.has("high_roller"):
			Run.add_chips(rewards)
			var names := rewards.map(func(id): return Run.chip_details(id).name)
			_done("High Roller   /   " + " + ".join(names))
			return
		_page("Playtest chest   /   +1 choice")
		for id in rewards:
			var data := Run.chip_details(id, true)
			_option(_chip_label(data), _description(data), _sample_chip.bind(id), 0, Chips.COLORS[data.color], "chip", data)
		return
	hub.next_power = choice
	if not hub.director:
		hub.start_round(hub.terrain)
	_done("Generator   /   " + ("Blackout" if choice == "dark" else "+1 option in the next round’s chest"))


func _sample_chip(id: String) -> void:
	Run.exchange_chips([], id)
	_done("Playtest chest   /   " + _chip_label(Run.chip_details(id)))


func _tune(color_name: String) -> void:
	hub.next_color = color_name
	if not hub.director:
		hub.start_round(hub.terrain)
	_done("Light tuner   /   " + color_name.capitalize())


func _contract(choice: String) -> void:
	hub.next_bounty = choice
	if not hub.director:
		if not hub.start_encounter("practice", body):
			hub.next_bounty = ""
			feedback.text = "No clear spawn point. Try moving to open ground."
			return
		hub.start_round(hub.terrain)
	_done("Bounty accepted")


func _fight() -> void:
	if hub.start_encounter(kind, body):
		_done("Vault breached" if kind == "vault" else "Elite summoned")
	else:
		feedback.text = "No clear spawn point. Try moving to open ground."
