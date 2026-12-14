extends Control
const Metro = preload("res://scripts/metro_ui.gd")
## Live previews use the same directional frames as the player and dash trails.
signal picked(id: String)

const POSES := {
	"idle": "Idle", "walk": "Walk", "run_unarmed": "Sprint", "crouch_walk": "Sneak",
	"aim_pistol": "Pistol", "aim_rifle": "Primary", "run_rifle": "Armed sprint",
}
const FACING := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const PassiveIcons = preload("res://scripts/run/passive_icons.gd")
const CARD := Vector2(556, 790)
const POSE_Y := 481
const PINK := Color("#ff579f")
const SOFT := Color("#c1b7d7")

var ids := Run.CHARACTERS.keys()
var previews: Array[AnimatedSprite2D] = []
const PAGE := 3
var selected := 0:
	set(value):
		if is_node_ready() and value != selected:
			MenuAudio.hover()
		var changed := value / PAGE != selected / PAGE
		selected = value
		if changed and not previews.is_empty():
			_show_pose()
var pose := 0
var turn := 1
var time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selected = ids.find(Run.character)
	for id in ids:
		var actor := AnimatedSprite2D.new()
		actor.sprite_frames = load(Run.CHARACTERS[id].frames)
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		actor.offset = Vector2(0, -210)
		actor.self_modulate = Color(1.12, 1.12, 1.12)
		add_child(actor)
		previews.append(actor)
	resized.connect(_show_pose)
	_show_pose()


func _card(i: int) -> Rect2:
	if i / PAGE != selected / PAGE:
		return Rect2()
	var center := size * 0.5 + Vector2((i % PAGE - 1) * (CARD.x + 44), 3)
	return Rect2(center - CARD * .5, CARD)


func _show_pose() -> void:
	var action: String = POSES.keys()[pose]
	for i in previews.size():
		var actor := previews[i]
		actor.visible = i / PAGE == selected / PAGE
		if not actor.visible:
			continue
		var clip := action
		if action == "aim_rifle" and actor.sprite_frames.has_animation("attack_s"):
			clip = "attack"
		if action.begins_with("aim_") and action.trim_prefix("aim_") not in Run.CHARACTERS[ids[i]].weapons:
			clip = "idle"
		# The three-quarter right view shows Ronin's lens and Gunslinger's wristband.
		var direction: String = FACING[posmod(-turn if ids[i] == "photographer" else turn, FACING.size())]
		actor.play(clip + "_" + direction)
		actor.position = _card(i).get_center() + Vector2(0, 69)
		actor.scale = Vector2.ONE * (.79 if action.begins_with("run") else .85)


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func choose(index: int) -> void:
	if is_queued_for_deletion():
		return
	hide()
	queue_free()
	MenuAudio.play("hero_"+ids[index])
	picked.emit(ids[index])


func _tab(i: int) -> Rect2:
	return Rect2(size * .5 + Vector2((i - 2.5) * 222 - 108, 411), Vector2(216, 43))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _pose_button(event.position) else CURSOR_ARROW
		for i in ids.size():
			if _tab(i).has_point(event.position):
				mouse_default_cursor_shape = CURSOR_POINTING_HAND
			if _card(i).has_point(event.position):
				mouse_default_cursor_shape = CURSOR_POINTING_HAND
				selected = i
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			for i in ids.size():
				if _tab(i).has_point(event.position):
					selected = i
					accept_event()
					return
			var step := _pose_button(event.position)
			if step:
				accept_event()
				_step_pose(step)
				return
			for i in ids.size():
				if _card(i).has_point(event.position):
					accept_event()
					choose(i)
					return
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			accept_event()
			_step_pose(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)


func _pose_button(point: Vector2) -> int:
	var delta := point - (size * .5 + Vector2(0, POSE_Y))
	return int(signf(delta.x)) if absf(delta.y) <= 24 and absf(absf(delta.x) - 131) <= 24 else 0


func _step_pose(step: int) -> void:
	MenuAudio.play("page")
	pose = posmod(pose + step, POSES.size())
	_show_pose()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + ids.size():
		choose(event.physical_keycode - KEY_1)
	elif event.is_action_pressed("ui_accept"):
		choose(selected)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		selected = posmod(selected - 1, ids.size())
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		selected = (selected + 1) % ids.size()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		_step_pose(-1)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		_step_pose(1)
	elif event is InputEventKey and event.physical_keycode in [KEY_Q, KEY_E]:
		turn += 1 if event.physical_keycode == KEY_E else -1
		_show_pose()
	else:
		return
	get_viewport().set_input_as_handled()


func _text(at: Vector2, caption: String, px: int, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, (at - Vector2(width * .5, 0)).round(), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.036, 0.021, 0.075, 0.96))
	var center := size * .5
	_text(center + Vector2(0, -488), "01   /   03      •      LOADOUT", 18, PINK)
	_text(center + Vector2(0, -428), "CHOOSE YOUR CHARACTER", 48, Color.WHITE)
	for i in ids.size():
		if i / PAGE == selected / PAGE:
			_draw_card(_card(i), i)
		var hero: Dictionary = Run.CHARACTERS[ids[i]]
		var tab := _tab(i)
		draw_rect(tab, Color(hero.accent, .28 if selected == i else .09))
		draw_rect(tab, Color(hero.accent, 1.0 if selected == i else .55), false, 2)
		_text(tab.get_center() + Vector2(0, 7), "%d   %s" % [i + 1, hero.name.to_upper()], 19, hero.accent)
	_text(center + Vector2(-131, POSE_Y + 9), "‹", 31, PINK)
	_text(center + Vector2(0, POSE_Y + 9), POSES.values()[pose].to_upper(), 23, Color.WHITE)
	_text(center + Vector2(131, POSE_Y + 9), "›", 31, PINK)
	_text(center + Vector2(0, 522), "A / D   Select      •      W / S or scroll   Pose      •      Q / E   Rotate      •      Click card or Enter   Confirm", 18, SOFT)


func _draw_card(rect: Rect2, i: int) -> void:
	var active := selected == i
	var character: Dictionary = Run.CHARACTERS[ids[i]]
	var color: Color = character.accent
	var corner := rect.position
	var center := rect.get_center()
	var edge := rect.end
	var trim := Color(color, 1.0 if active else 0.46)
	var outline := PackedVector2Array([corner + Vector2(25, 0), Vector2(edge.x, corner.y),
		edge - Vector2(0, 25), edge - Vector2(25, 0), Vector2(corner.x, edge.y), corner + Vector2(0, 25)])
	outline.append(outline[0])
	Metro.frame(self,rect,9)
	Metro.stop(self,corner+Vector2(99,44),color)
	for j in range(24, 0, -1):
		draw_circle(center + Vector2(0, -121), 9.6 * j, Color(color, .016 if active else .009))
	draw_polyline(outline, trim, 3.0 if active else 1.5, true)
	draw_line(corner + Vector2(25, 0), corner + Vector2(134, 0), color, 6)
	var tag := Rect2(corner + Vector2(26, 26), Vector2(44, 36))
	draw_rect(tag, color if active else Color(color, .09))
	draw_rect(tag, trim, false, 1.5)
	_text(tag.get_center() + Vector2(0, 8), str(i + 1), 22, Color("#120f20") if active else color)
	# Rings sit behind the feet so even the low crouches stay grounded.
	draw_set_transform(center + Vector2(0, 68), 0, Vector2(1, .2))
	draw_circle(Vector2.ZERO, 178, Color(color, .1 if active else .045))
	draw_circle(Vector2.ZERO, 132, Color("#0b0815"))
	draw_arc(Vector2.ZERO, 178, 0, TAU, 128, trim, 3, true)
	if active:
		for side in [0.0, PI]:
			draw_arc(Vector2.ZERO, 180, side + time, side + time + .65, 32, color, 10, true)
	draw_set_transform(Vector2.ZERO)
	_text(center + Vector2(0, -343), character.name.to_upper(), 32, color)
	var labels := PackedStringArray()
	for profile in character.weapons.values():
		labels.append(profile.label)
	_text(center + Vector2(0, -313), "  +  ".join(labels), 18, SOFT)
	draw_line(corner + Vector2(0, 507), edge - Vector2(0, 283), trim, 2)
	var font := ThemeDB.fallback_font
	for j in character.passives.size():
		var id: String = character.passives[j]
		var row := corner + Vector2(57, 555 + j * 90)
		PassiveIcons.draw(self, id, row, 62, color)
		var copy: Array = PassiveIcons.LABELS[id]
		draw_string(Metro.font(), row + Vector2(54, -12), copy[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
		draw_multiline_string(font, row + Vector2(54, 13), copy[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 2, Color("#d1cada"))
	for j in 3:
		var p := corner + Vector2(CARD.x - 70 + j * 11, 49)
		draw_line(p, p + Vector2(6, -10), trim, 5, true)
