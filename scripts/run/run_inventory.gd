extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
## Pause only while our own inspection screen is open. Other pickers own
## their pauses and must never be dismissed by this shortcut.
const Art = preload("res://scripts/run/choice_art.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const BASE := Vector2(1240,924)
const MINT := Color("5beadb")
const PINK := Color("ff62ae")
const DIM := Color("b0b4d1")
const WHITE := Color("f4f5ff")
const DARK := Color("1d1022")
var abilities
var backdrop: ColorRect
var panel: Control
var detail: Panel
var current: Button
var cards := []
var skills_open := false
var synergies: Control
var direct_synergies := false


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_fit)


func _input(event: InputEvent) -> void:
	if skills_open or not event is InputEventKey or not event.pressed or event.echo:
		return
	var tab: bool = event.is_action_pressed("loadout_view") or event.keycode == KEY_TAB
	var skills: bool = event.keycode == KEY_P or event.physical_keycode == KEY_P
	var mechanics: bool = event.keycode == KEY_K or event.physical_keycode == KEY_K
	if synergies:
		if tab:
			close()
		elif event.is_action_pressed("synergies") and not synergies.search.has_focus():
			if synergies.category in [synergies.Data.SYNERGY_TAB,synergies.Data.SET_TAB]:
				_hide_synergies()
			else:
				synergies.show_synergies()
		else:
			return
	elif backdrop and event.is_action_pressed("synergies"):
		_show_guide(true)
	elif backdrop and mechanics:
		_show_guide()
	elif backdrop and event.keycode==KEY_G and Run.character in Run.ghost_riders:
		if Run.character in Run.ghost_off: Run.ghost_off.erase(Run.character)
		else: Run.ghost_off.append(Run.character)
		abilities.player.hit_material.set_shader_parameter("ghostline",Run.character not in Run.ghost_off)
		Run._save_journal()
		MenuAudio.play("upgrade")
	elif backdrop and (event.keycode==KEY_L or event.physical_keycode==KEY_L):
		_show_mastery()
	elif backdrop and skills:
		_show_skills()
	elif backdrop and (tab or event.keycode == KEY_ESCAPE):
		close()
	elif (tab or skills or event.is_action_pressed("synergies")) and not get_tree().paused and not abilities.player.dead:
		var director := get_tree().get_first_node_in_group("run_director")
		if director and "phase" in director and not director.phase in [director.Phase.FIGHT,director.Phase.CHEST]:
			return
		open()
		if skills:
			_show_skills(true)
		elif event.is_action_pressed("synergies"):
			direct_synergies = true
			_show_guide(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _show_guide(start_synergies := false):
	if not backdrop or synergies or skills_open:
		return
	MenuAudio.play("open")
	synergies = load("res://scripts/run/mechanics_guide.gd").new()
	synergies.live = true
	synergies.start_synergies = start_synergies
	synergies.closed.connect(_hide_synergies)
	panel.hide()
	backdrop.add_child(synergies)


func _hide_synergies():
	if direct_synergies:
		close()
		return
	MenuAudio.play("back")
	synergies.hide()
	synergies.queue_free()
	synergies = null
	panel.show()


func _show_prestiges():
	if skills_open or not backdrop: return
	var gallery := preload("res://scripts/run/prestige_menu.gd").new()
	gallery.hero = Run.character
	gallery.live = true
	backdrop.add_child(gallery)


func _show_mastery():
	if skills_open or not backdrop: return
	skills_open = true
	var locker := preload("res://scripts/run/mastery_locker.gd").new()
	locker.hero = Run.character
	panel.hide()
	locker.closed.connect(func():
		skills_open = false
		panel.show()
		MenuAudio.play("back"))
	backdrop.add_child(locker)

func _show_skills(direct := false) -> void:
	if skills_open or not backdrop:
		return
	skills_open = true
	var tree = preload("res://scripts/run/skill_tree.gd").new()
	tree.hero = Run.character
	tree.closed.connect(func():
		skills_open = false
		close()
		if not direct:
			open())
	backdrop.add_child(tree)


func _exit_tree() -> void:
	if backdrop:
		get_tree().paused = false


func close() -> void:
	if not backdrop:
		return
	MenuAudio.play("back")
	backdrop.hide()
	backdrop.queue_free()
	backdrop = null
	direct_synergies = false
	synergies = null
	current = null
	cards.clear()
	get_tree().paused = false


func _fit() -> void:
	if not backdrop:
		return
	var view := get_viewport().get_visible_rect().size
	var factor := minf(1.15,minf(view.x/(BASE.x+60),view.y/(BASE.y+60)))
	panel.scale = Vector2.ONE*factor
	panel.position = (view - BASE*factor)*.5


func _box(fill: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(2)
	if edge.a:
		style.set_border_width_all(2)
		style.border_color = edge
	return style


func _label(parent: Control, value: String, at: Vector2, width: float, font_size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	if (not wrap and font_size >= 17 and value == value.to_upper() and value.length() <= 32) or (wrap and font_size >= 24):
		if wrap:
			label.text = value.to_upper()
		label.add_theme_font_override("font",Metro.font())
		font_size = clampi(int(width / (maxi(1,value.length())*.75)),17,font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size",font_size)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.clip_text = true
	parent.add_child(label)
	label.size = Vector2(width,0)
	return label


func _header_button(caption: String, x: int, width: int, color: int, action: Callable) -> void:
	var button := Button.new()
	button.text = "  "+caption
	button.position = Vector2(x,22)
	button.size = Vector2(width,54)
	button.focus_mode = Control.FOCUS_NONE
	Metro.button(button,color,14)
	MenuAudio.watch(button)
	button.pressed.connect(action)
	panel.add_child(button)


func open() -> void:
	if backdrop or get_tree().paused:
		return
	MenuAudio.play("inspect")
	get_tree().paused = true
	backdrop = ColorRect.new()
	backdrop.color = Color("080614e8")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = Panel.new()
	panel.size = BASE
	panel.add_theme_stylebox_override("panel",_box(Color("101021"),Color("393952")))
	backdrop.add_child(panel)
	Metro.panel(panel,19)
	var offset := 68 if not Run.gold.is_empty() else 0
	panel.draw.connect(func():
		Metro.stop(panel,Vector2(41,108),Metro.ROUTE[0])
		Metro.stop(panel,Vector2(213,108),Metro.ROUTE[1])
		Metro.stop(panel,Vector2(41,357+offset),Metro.ROUTE[2]))
	_fit()
	var passives := preload("res://scripts/run/passive_strip.gd").new()
	passives.position = Vector2(34,692)
	passives.size = Vector2(1172,216)
	panel.add_child(passives)
	passives.show_hero(Run.character,true)
	_label(panel,"LOADOUT",Vector2(34,27),170,28,WHITE)
	_header_button("L MASTERY %02d" % Run.mastery.rank(Run.character),205,182,3,_show_mastery)
	_header_button("K  MECHANICS",397,178,0,_show_guide)
	_header_button("H  SYNERGIES",585,178,2,_show_guide.bind(true))
	_header_button("P SKILLS / %d PT" % Run.skills.available(Run.character),773,222,1,_show_skills)
	var gallery_button := Button.new()
	gallery_button.text = "  PRESTIGES" if Run.prestige=="" else "  "+Run.PrestigeDB.FORMS[Run.prestige][0].to_upper()
	gallery_button.position = Vector2(444,87)
	gallery_button.size = Vector2(195,36)
	Metro.button(gallery_button,3,13)
	MenuAudio.watch(gallery_button)
	gallery_button.pressed.connect(_show_prestiges)
	panel.add_child(gallery_button)
	_label(panel,"ROUND %02d   /   PAUSED" % Run.round_num,Vector2(651,94),200,15,MINT)
	_label(panel,"TAB  /  ESC     Resume",Vector2(1010,32),220,17,DIM)
	if Run.character in Run.ghost_riders:
		_label(panel,"G   Toggle Ghostline",Vector2(1010,56),210,16,MINT)
	_label(panel,"EQUIPMENT",Vector2(62,94),146,18,PINK)
	_label(panel,"NEURAL AUGMENTS",Vector2(234,94),580,18,PINK)
	detail = Panel.new()
	detail.position = Vector2(864,93)
	detail.size = Vector2(344,582)
	panel.add_child(detail)
	Metro.panel(detail,10)
	for index in 5:
		var slot: int = [4,0,1,2,3][index]
		var key := "Q" if index == 0 else str(index)
		var at := Vector2(34+index*162+(8 if index else 0),128)
		var data: Dictionary = abilities.aug(slot) if abilities.slots[slot] != "" else {}
		if slot < 4 and slot >= Run.augment_limit():
			data = {}
			key += "   LOCKED"
		_card(panel,at,"equipment" if slot == 4 else "augment",data,key,slot)
	if offset:
		for i in Run.Gold.CAP:
			_gold_slot(i)
	_label(panel,"MICROCHIPS    /    %d INSTALLED" % Run.chips.size(),Vector2(62,343+offset),320,18,PINK)
	var recipes := Button.new()
	recipes.text = "  SETS   %d / 36" % Run.set_counts.values().count(3)
	recipes.position = Vector2(368,337+offset)
	recipes.size = Vector2(178,36)
	Metro.button(recipes,2,14)
	MenuAudio.watch(recipes)
	recipes.pressed.connect(func():
		_show_guide()
		if synergies: synergies._switch(synergies.Data.SET_TAB))
	panel.add_child(recipes)
	if Run.chip_focus:
		_label(panel,"FOCUS  /  "+Run.chip_focus.to_upper(),Vector2(564,343+offset),280,18,Run.ChipDB.ink(Run.chip_focus))
	else:
		_label(panel,"Hover to inspect",Vector2(686,345+offset),165,16,DIM)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(34,383+offset)
	scroll.size = Vector2(810,292-offset)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	scroll.add_child(grid)
	for id in Run.chip_ids():
		_card(grid,Vector2.ZERO,"chip",Run.chip_details(id),"×%d" % Run.copies(id),-1)
	if Run.chips.is_empty():
		_label(panel,"No chips yet. Open a chest after clearing a wave.",Vector2(36,415+offset),770,19,DIM)
	if not cards.is_empty():
		cards[0].mouse_entered.emit()
	else:
		_label(detail,"No items equipped",Vector2(24,30),294,22,DIM)


func _card(parent: Control, at: Vector2, kind: String, data: Dictionary, key: String, slot: int) -> void:
	var chip := slot < 0
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(190,86) if chip else Vector2(150,190)
	b.size = b.custom_minimum_size
	b.position = at
	parent.add_child(b)
	var col: Color = DIM if data.is_empty() else Chips.ink(data.color)
	b.add_theme_stylebox_override("normal",_box(DARK,Color("32354c")))
	b.add_theme_stylebox_override("hover",_box(Color("451530"),Metro.PINK))
	_label(b,key,Vector2(74,8) if chip else Vector2(12,8),110,15,col)
	if data.is_empty():
		b.disabled = true
		b.add_theme_stylebox_override("disabled",_box(DARK))
		_label(b,"—",Vector2(61,68),50,25,DIM)
		return
	var icon := Art.new()
	icon.setup(kind,data,62 if chip else 85)
	icon.position = Vector2(6,12) if chip else Vector2(33,20)
	b.add_child(icon)
	var title := _label(b,data.name,Vector2(74,30) if chip else Vector2(6,107),112 if chip else 138,13 if chip else 14,WHITE,true)
	if not chip:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var state := "READY" if abilities.charges[slot] else "%.1f s" % abilities.cd_left[slot]
		if abilities.hacked_time > 0:
			state = "HACKED  %.1f s" % abilities.hacked_time
		elif slot < abilities.EQ and abilities.blackout_time > 0:
			state = "BLACKOUT  %.1f s" % abilities.blackout_time
		_label(b,state,Vector2(6,161),138,14,col).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuAudio.watch(b)
	b.mouse_entered.connect(_inspect.bind(b,kind,data,slot))
	cards.append(b)


func _inspect(button: Button, kind: String, data: Dictionary, slot: int) -> void:
	if current == button:
		return
	if current:
		current.add_theme_stylebox_override("normal",_box(DARK,Color("32354c")))
	current = button
	var col: Color = Run.Gold.COLOR if kind=="gold" else Chips.ink(data.color)
	current.add_theme_stylebox_override("normal",_box(Color("451530"),Metro.PINK))
	for child in detail.get_children():
		child.free()
	detail.add_theme_stylebox_override("panel",_box(DARK,col))
	if kind == "gold":
		var picture := Control.new()
		detail.add_child(picture)
		picture.draw.connect(func(): GoldArt.icon(picture,data.id,Vector2(172,84),120,0))
		_label(detail,"LEGENDARY   /   SLOT %d" % data.number,Vector2(24,150),296,16,col)
		_label(detail,data.name,Vector2(24,184),296,23,WHITE,true)
		_label(detail,data.desc,Vector2(24,260),296,18,DIM,true)
		return
	var icon := Art.new()
	icon.setup(kind,data,112)
	icon.position = Vector2(116,24)
	detail.add_child(icon)
	var category := kind.to_upper()
	if slot == 4:
		category += "    /    LV %d" % Run.equipment_level
	elif slot == -1:
		category += "    /    ×%d" % Run.copies(data.id)
	elif Run.upgraded_augments.has(data.id):
		category += "    /    UPGRADED"
	_label(detail,category,Vector2(24,150),296,16,col)
	var title := _label(detail,data.name,Vector2(24,180),296,24,WHITE,true)
	var y := 195.0 + title.get_minimum_size().y
	var description := _label(detail,data.desc,Vector2(24,y),296,18,DIM,true)
	y += description.get_minimum_size().y + 20
	if slot < 0:
		if data.has("bad"):
			var downside := _label(detail,data.bad,Vector2(24,y),296,18,PINK,true)
			y += downside.get_minimum_size().y+15.
		for n in Run.Sets.matching(data.id,Run.set_counts):
			var count: int = Run.set_counts[n]
			_label(detail,"%d/3    %s" % [count,Run.Sets.ALL[n][0]],Vector2(24,y),296,16,MINT if count==3 else col if count==2 else DIM)
			y += 25.
		return
	var rows := ["Cooldown    %.1f s" % abilities.length(slot),
		"Charges       %d / %d" % [abilities.charges[slot],abilities.max_charges(slot)]]
	if abilities.cd_left[slot] > 0:
		rows.append("Recharge    %.1f s left" % abilities.cd_left[slot])
	var damage: float = abilities.damage_for(data.id)
	if damage > 0:
		var unit: String = {"life_drain":" / sec","contagion":" / sec","nanite_canister":" / sec","sentry_turret":" / shot",
			"ricochet_array":" / orb","rail_cannon":" / beam"}.get(data.id,"")
		rows.append("Damage      %s%s" % [String.num(damage,1).trim_suffix(".0"),unit])
	if slot == 4 and Run.equipment_level >= 3:
		rows.append(abilities.equipment_bonus())
	_label(detail,"\n".join(rows),Vector2(24,y),296,18,col,true)


const GoldArt = preload("res://scripts/run/gold_picker.gd")

func _gold_slot(i: int):
	var b := Button.new()
	panel.add_child(b)
	b.position = Vector2(34+i*272,337)
	b.size = Vector2(261,58)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal",_box(DARK,Run.Gold.COLOR))
	b.add_theme_stylebox_override("hover",_box(Color("462c12"),Run.Gold.COLOR))
	if i>=Run.gold.size():
		b.disabled = true
		b.add_theme_stylebox_override("disabled",_box(DARK,Color("67583b")))
		_label(b,"EMPTY GOLD SLOT",Vector2(42,19),205,14,DIM)
		return
	var id: String = Run.gold[i]
	var item: Array = Run.Gold.ITEMS[id]
	b.draw.connect(func(): GoldArt.icon(b,id,Vector2(32,29),50,0))
	_label(b,item[0],Vector2(61,18),196,15,Run.Gold.COLOR)
	MenuAudio.watch(b)
	b.mouse_entered.connect(_inspect.bind(b,"gold",{"name":item[0],"desc":item[2],"id":id,"number":i+1},-2))
	cards.append(b)
