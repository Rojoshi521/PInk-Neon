extends CanvasLayer
## Pause only while our own inspection screen is open. Other pickers own
## their pauses and must never be dismissed by this shortcut.
const Art = preload("res://scripts/run/choice_art.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const BASE := Vector2(1240,710)
const MINT := Color("5beadb")
const PINK := Color("ff62ae")
const DIM := Color("b0b4d1")
const WHITE := Color("f4f5ff")
const DARK := Color("151629")
var abilities
var backdrop: ColorRect
var panel: Control
var detail: Panel
var current: Button
var cards := []


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_fit)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var tab: bool = event.is_action_pressed("loadout_view") or event.keycode == KEY_TAB
	if backdrop and (tab or event.keycode == KEY_ESCAPE):
		close()
	elif tab and not get_tree().paused and not abilities.player.dead:
		var director := get_tree().get_first_node_in_group("run_director")
		if director and "phase" in director and not director.phase in [director.Phase.FIGHT,director.Phase.CHEST]:
			return
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if backdrop:
		get_tree().paused = false


func close() -> void:
	if not backdrop:
		return
	backdrop.hide()
	backdrop.queue_free()
	backdrop = null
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
	style.set_corner_radius_all(12)
	if edge.a:
		style.set_border_width_all(2)
		style.border_color = edge
	return style


func _label(parent: Control, value: String, at: Vector2, width: float, font_size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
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


func open() -> void:
	if backdrop or get_tree().paused:
		return
	get_tree().paused = true
	backdrop = ColorRect.new()
	backdrop.color = Color("080614e8")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = Panel.new()
	panel.size = BASE
	panel.add_theme_stylebox_override("panel",_box(Color("101021"),Color("393952")))
	backdrop.add_child(panel)
	_fit()
	_label(panel,"RUN LOADOUT",Vector2(34,22),420,34,WHITE)
	_label(panel,"ROUND %02d     /     PAUSED" % Run.round_num,Vector2(324,34),450,17,MINT)
	_label(panel,"TAB  /  ESC     Resume",Vector2(1010,32),220,17,DIM)
	_label(panel,"EQUIPMENT",Vector2(36,96),174,17,PINK)
	_label(panel,"NEURAL AUGMENTS",Vector2(206,96),580,17,PINK)
	detail = Panel.new()
	detail.position = Vector2(864,93)
	detail.size = Vector2(344,582)
	panel.add_child(detail)
	for index in 5:
		var slot: int = [4,0,1,2,3][index]
		var key := "Q" if index == 0 else str(index)
		var at := Vector2(34+index*162+(8 if index else 0),128)
		var data: Dictionary = abilities.aug(slot) if abilities.slots[slot] != "" else {}
		if slot < 4 and slot >= Run.augment_limit():
			data = {}
			key += "   LOCKED"
		_card(panel,at,"equipment" if slot == 4 else "augment",data,key,slot)
	_label(panel,"MICROCHIPS    /    %d INSTALLED" % Run.chips.size(),Vector2(36,345),530,17,PINK)
	_label(panel,"Hover to inspect",Vector2(686,345),165,16,DIM)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(34,383)
	scroll.size = Vector2(810,292)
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
		_label(panel,"No chips yet. Open a chest after clearing a wave.",Vector2(36,415),770,19,DIM)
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
	var col: Color = DIM if data.is_empty() else Chips.COLORS[data.color]
	b.add_theme_stylebox_override("normal",_box(DARK,Color("32354c")))
	b.add_theme_stylebox_override("hover",_box(Color("25273f"),col))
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
		_label(b,state,Vector2(6,161),138,14,col).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_entered.connect(_inspect.bind(b,kind,data,slot))
	cards.append(b)


func _inspect(button: Button, kind: String, data: Dictionary, slot: int) -> void:
	if current == button:
		return
	if current:
		current.add_theme_stylebox_override("normal",_box(DARK,Color("32354c")))
	current = button
	var col: Color = Chips.COLORS[data.color]
	current.add_theme_stylebox_override("normal",_box(Color("25273f"),col))
	for child in detail.get_children():
		child.free()
	detail.add_theme_stylebox_override("panel",_box(DARK,col))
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
			_label(detail,data.bad,Vector2(24,y),296,18,PINK,true)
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
