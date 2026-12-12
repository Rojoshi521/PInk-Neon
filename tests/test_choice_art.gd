extends SceneTree
## Headless checks for the selection UI. To also save previews, run with
## a graphical display and append -- --preview to the Godot command.
const Art = preload("res://scripts/run/choice_art.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const Augments = preload("res://scripts/run/augment_db.gd")
const Equipment = preload("res://scripts/run/equipment_db.gd")
var failures := 0
var preview := false
var selection := ""


func _initialize() -> void:
	preview = OS.get_cmdline_user_args().has("--preview")
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _save(which: String) -> void:
	if not preview:
		return
	await RenderingServer.frame_post_draw
	var path := "res://tests/results/" + which + ".png"
	_check(root.get_texture().get_image().save_png(path) == OK, path)


func _catalog(kind: String, rows: Array) -> void:
	var group := Control.new()
	root.add_child(group)
	var seen := {}
	var cols := 15 if kind == "chip" else 5
	var side := 112 if kind == "chip" else 144
	var dy := 120 if kind == "chip" else 180
	for i in rows.size():
		var data: Dictionary = rows[i]
		var text_width := 290 if kind == "chip" else 360
		var text_size := ThemeDB.fallback_font.get_multiline_string_size(data.desc, HORIZONTAL_ALIGNMENT_CENTER, text_width, 20)
		var available := 59 if data.has("bad") else (104 if kind == "chip" else 136)
		_check(text_size.y <= available, "Description overflow " + data.id + " " + str(text_size))
		var art := Art.new()
		art.setup(kind, data, side)
		group.add_child(art)
		art.position = Vector2((i % cols + .5) * (1920.0 / cols) - .5 * side, floori(float(i) / cols) * dy + 3)
		if kind != "chip" and preview:
			var caption := Label.new()
			caption.text = data.name
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.size = Vector2(380, 25)
			caption.position = art.position + Vector2((side - 380) * .5, side)
			caption.add_theme_color_override("font_color", Chips.COLORS[data.color].lerp(Color.WHITE, .42))
			group.add_child(caption)
		var tile := art.tile
		_check(tile != null and Rect2(Vector2.ZERO, tile.atlas.get_size()).encloses(tile.region), data.id)
		var key: String
		if kind == "chip":
			_check(Art.Symbols.SYMBOLS.has(data.id), "Missing symbol " + data.id)
			key = str(Art.Symbols.SYMBOLS[data.id])
		else:
			key = tile.atlas.resource_path + str(tile.region)
		_check(not seen.has(key), "Duplicate art for " + data.id)
		seen[key] = true
	await process_frame
	await _save("all_" + kind)
	print(kind, " / ", seen.size(), " unique choices")
	group.free()


## Compare both sets at the station menu's 68-unit thumbnail size.
func _thumbnail_preview() -> void:
	var group := Control.new()
	root.add_child(group)
	for column in 2:
		var kind := "augment" if column == 0 else "equipment"
		var rows := Augments.AUGMENTS if column == 0 else Equipment.EQUIPMENT
		var x := 48 + column * 940
		var heading := Label.new()
		heading.text = "NEURAL AUGMENTS" if column == 0 else "EQUIPMENT"
		heading.position = Vector2(x, 46)
		heading.add_theme_font_size_override("font_size", 28)
		heading.add_theme_color_override("font_color", Color("ff65b4"))
		group.add_child(heading)
		for i in rows.size():
			var base := Vector2(x + 176 * (i % 5), 124 + 152 * floori(i / 5.0))
			var art := Art.new()
			art.setup(kind, rows[i], 68)
			art.position = base + Vector2(54, 0)
			group.add_child(art)
			var caption := Label.new()
			caption.position = base + Vector2(0, 76)
			caption.size = Vector2(176, 48)
			caption.text = rows[i].name
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption.add_theme_font_size_override("font_size", 15)
			caption.add_theme_color_override("font_color", art.tint.lerp(Color.WHITE, .44))
			group.add_child(caption)
	await process_frame
	await _save("choice_thumbnails")
	group.free()


func _show(picker: Node, which: String) -> void:
	for i in (32 if preview else 2):
		await process_frame
	for card in picker._cards:
		_check(card.position.x >= 0 and card.position.x + card.size.x <= root.get_visible_rect().size.x, "Off-screen " + card.data.id)
		_check(card.portrait.item_id == card.data.id, "Card mismatch")
	await _save(which)


func _record(id: String) -> void:
	selection = id


func _number(n: int) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_1 + n - 1
	root.push_input(ev, true)
	ev.pressed = false
	root.push_input(ev, true)


func _click(card: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = card.portrait.get_global_rect().get_center()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	root.push_input(ev, true)
	ev.pressed = false
	root.push_input(ev, true)


func _run() -> void:
	var run = root.get_node("Run")
	var backdrop := ColorRect.new()
	backdrop.color = Color("100d1c")
	backdrop.size = Vector2(1920,1080)
	root.add_child(backdrop)
	await _catalog("augment", Augments.AUGMENTS)
	await _catalog("equipment", Equipment.EQUIPMENT)
	await _catalog("chip", Chips.CHIPS)
	if preview:
		await _thumbnail_preview()
	run.augments = []
	for kind in ["augment", "equipment"]:
		var picker = load("res://scripts/run/offer_picker.gd").new()
		picker.kind = kind
		if kind == "augment":
			picker.choices = ["neural_hijack", "blink", "hardlight_dome"]
			picker.title = "CHOOSE YOUR FIRST NEURAL AUGMENT"
			picker.subtitle = "Step 1 of 2 - it goes on Q. You'll get to add more as the run goes on."
		else:
			picker.choices = ["sentry_turret", "spectrum_drone", "stasis_projector"]
			picker.subtitle = "Step 2 of 2 - one gadget for the whole run, used with the 1 key"
		root.add_child(picker)
		picker.picked.connect(_record)
		await _show(picker, "pick_" + kind)
		var chosen: String = picker.choices[1]
		if kind == "augment":
			_click(picker._cards[1])
		else:
			_number(2)
		_check(not paused and selection == chosen, "Selection did not reach the picker")
		await process_frame
	run.augments = ["spectral_pulse", "velocity", "reboot_aug", "mutation"]
	var chest = load("res://scripts/run/chip_picker.gd").new()
	chest.choices = ["lightborn","marksman","vitality","capacitor","heavy_metal"]
	root.add_child(chest)
	chest.picked.connect(func(ids, target):
		run.add_chips(ids, target)
		_record(ids[0]))
	await _show(chest, "pick_chip")
	_number(4)
	_check(chest._asking_ability and chest._cards.size() == 4 and paused, "Extra charge picker")
	await _show(chest, "pick_charge")
	_click(chest._cards[2])
	_check(not paused and selection == "capacitor" and run.capacitor_slots == [2], "Capacitor target")
	await process_frame
	var labels = load("res://scripts/run/passive_icons.gd").LABELS
	for character in run.CHARACTERS:
		run.character = character
		var pink = load("res://scripts/run/chip_picker.gd").new()
		pink.choices = run.PASSIVE_CHIPS.duplicate()
		root.add_child(pink)
		pink.picked.connect(func(ids, _target): _record(ids[0]))
		await _show(pink, "pick_pink_" + character)
		for i in 3:
			var card: Dictionary = pink._cards[i].data
			var passive: String = run.CHARACTERS[character].passives[i]
			_check(card.name == labels[passive][0].to_upper() + "+" and card.passive_slot == i + 1, passive + " card mismatch")
			var bounds := ThemeDB.fallback_font.get_multiline_string_size(card.desc, HORIZONTAL_ALIGNMENT_CENTER, 290, 20)
			_check(bounds.y <= 104, passive + " upgrade description overflow")
		_click(pink._cards[2])
		_check(not paused and selection == "passive_3", "Third passive should be selectable first")
		await process_frame
	print("Choice art finished with %d failures" % failures)
	quit(0 if failures == 0 else 1)
