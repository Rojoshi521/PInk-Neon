extends Control
## Reusable rider row with the same art as the run offer cards.
const Augments = preload("res://scripts/run/augment_db.gd")
const Gear = preload("res://scripts/run/equipment_db.gd")
const Art = preload("res://scripts/run/choice_art.gd")
const Metro = preload("res://scripts/metro_ui.gd")
signal inspected(item: String)
var hero := ""
var kind := "equipment"


func setup(id: String, width: float, interactive := false, item_kind := "equipment") -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(width,56)
	if id==hero and item_kind==kind: return
	hero = id
	kind = item_kind
	for old in get_children(): old.queue_free()
	if not id: return
	var is_aug := kind=="augment"
	var ids: Array = Augments.BY_RIDER[id] if is_aug else Gear.STARTERS[id]
	var span := (width-168.)/ids.size()
	for key in ids:
		var item := Augments.get_aug(key) if is_aug else Gear.get_eq(key)
		var col := Run.ChipDB.ink(item.color)
		var slot := Control.new()
		slot.position = Vector2(168+ids.find(key)*span,0)
		slot.size = Vector2(span-6,56)
		slot.mouse_filter = MOUSE_FILTER_STOP if interactive else MOUSE_FILTER_IGNORE
		add_child(slot)
		var icon := Art.new()
		icon.setup(kind,item,44 if is_aug else 49)
		icon.position = Vector2(5,6 if is_aug else 3)
		slot.add_child(icon)
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.position = Vector2(53 if is_aug else 62,0)
		label.size = Vector2(span-label.position.x-10,56)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",Metro.font())
		label.text = item.name.replace(" ","\n") if is_aug else item.name
		var longest := 1
		for line in label.text.split("\n"): longest = maxi(longest,line.length())
		label.add_theme_font_size_override("font_size",mini(17 if is_aug else 18,int(label.size.x/(longest*.8))))
		label.add_theme_color_override("font_color",col.lightened(.27))
		slot.add_child(label)
		slot.draw.connect(func():
			slot.draw_rect(Rect2(Vector2.ZERO,slot.size),Color(col,.12))
			slot.draw_rect(Rect2(0,0,3,56),col))
		if interactive:
			slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			slot.tooltip_text = "%s  /  %ds cooldown\n%s" % [item.name,item.cd,item.desc]
			slot.mouse_entered.connect(func(): slot.modulate = Color.WHITE*1.4)
			slot.mouse_exited.connect(func(): slot.modulate = Color.WHITE)
			slot.gui_input.connect(_inspect.bind(item.id))
	queue_redraw()


func _inspect(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		inspected.emit(id)


func _draw() -> void:
	var is_aug := kind=="augment"
	draw_string(Metro.font(),Vector2(8,23),"AUGMENTS" if is_aug else "EQUIPMENT",HORIZONTAL_ALIGNMENT_LEFT,154,18,Metro.PINK)
	draw_string(ThemeDB.fallback_font,Vector2(8,46),"Slots  /  1–4" if is_aug else "Choose one  /  Q",HORIZONTAL_ALIGNMENT_LEFT,154,17,Metro.WHITE)
