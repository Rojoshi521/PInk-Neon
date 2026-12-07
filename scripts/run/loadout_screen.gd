extends CanvasLayer
## Before each run:
##   page 1 - choose 4 Neural Augments out of 30 (they go on Q, F, C, V in the order you click)
##   page 2 - choose 1 piece of Equipment out of 30 (key 1)
## Click to pick, click again to drop. Last run's picks are already selected.

signal done

const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const COLS := ["pink", "red", "orange", "purple", "blue", "green"]
const KEYS := ["Q", "F", "C", "V"]

var page := 0
var picked: Array = []
var gear := ""
var _root: Control
var _cells := []            # [Rect2, id]
var _next_rect := Rect2()
var _back_rect := Rect2()
var _hover := ""
var _t := 0.0


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	for id in Run.augments:
		if AugDB.get_aug(id).size() > 0 and picked.size() < 4:
			picked.append(id)
	gear = Run.equipment if EqDB.get_eq(Run.equipment).size() > 0 else ""
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.draw.connect(_draw_ui)
	_root.gui_input.connect(_on_input)
	add_child(_root)


func _process(delta: float) -> void:
	_t += delta
	var m := _root.get_local_mouse_position()
	_hover = ""
	for c in _cells:
		if (c[0] as Rect2).has_point(m):
			_hover = c[1]
	_root.queue_redraw()


func _on_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var m: Vector2 = event.position
	if _next_rect.has_point(m):
		_next()
		return
	if page == 1 and _back_rect.has_point(m):
		page = 0
		return
	for c in _cells:
		if (c[0] as Rect2).has_point(m):
			var id: String = c[1]
			if page == 0:
				if picked.has(id):
					picked.erase(id)
				elif picked.size() < 4:
					picked.append(id)
			else:
				gear = "" if gear == id else id
			return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_SPACE]:
		_next()


func _next() -> void:
	if page == 0 and picked.size() == 4:
		page = 1
	elif page == 1 and gear != "":
		_finish()


func _finish() -> void:
	Run.augments = picked.duplicate()
	Run.equipment = gear
	Run.loadout_done = true
	get_tree().paused = false
	done.emit()
	queue_free()


func _draw_ui() -> void:
	var c := _root
	var view := c.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.96))
	var title := "CHOOSE 4 NEURAL AUGMENTS" if page == 0 else "CHOOSE YOUR EQUIPMENT"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	c.draw_string(font, Vector2(view.x / 2.0 - tw / 2.0, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := "Step 1 of 2 - click to pick (in order: Q, F, C, V), click again to remove." if page == 0 \
		else "Step 2 of 2 - pick one gadget. You use it with the 1 key."
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	c.draw_string(font, Vector2(view.x / 2.0 - sw / 2.0, 86), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.8, 0.9, 0.75))
	# the grid: one column per colour
	var list: Array = AugDB.AUGMENTS if page == 0 else EqDB.EQUIPMENT
	var gap := 10.0
	var top := 110.0
	var bottom := view.y - 120.0
	var cw := (view.x - 40.0 - gap * 5.0) / 6.0
	var ch := (bottom - top - gap * 4.0 - 30.0) / 5.0
	_cells.clear()
	for k in COLS.size():
		var col: String = COLS[k]
		var cc: Color = ChipDB.COLORS[col]
		var x := 20.0 + k * (cw + gap)
		c.draw_string(font, Vector2(x, top + 18), col.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cc)
		var row := 0
		for a in list:
			if a.color != col:
				continue
			var r := Rect2(Vector2(x, top + 30 + row * (ch + gap)), Vector2(cw, ch))
			_cells.append([r, a.id])
			var sel: int = picked.find(a.id) if page == 0 else (0 if gear == a.id else -1)
			var hov: bool = _hover == a.id
			c.draw_rect(r, Color(cc, 0.22) if sel >= 0 else Color(0.06, 0.03, 0.08, 0.95))
			c.draw_rect(r, Color(cc, 1.0 if sel >= 0 or hov else 0.45), false, 3.0 if sel >= 0 else 1.5)
			c.draw_string(font, r.position + Vector2(10, 24), a.name, HORIZONTAL_ALIGNMENT_LEFT, cw - 60, 17, Color(1, 1, 1))
			c.draw_string(font, r.position + Vector2(10, 44), "%ds cooldown" % int(a.cd), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(cc, 0.9))
			c.draw_multiline_string(font, r.position + Vector2(10, 64), a.desc, HORIZONTAL_ALIGNMENT_LEFT, cw - 20, 13, -1, Color(0.85, 0.8, 0.9))
			if sel >= 0:
				var badge := Rect2(Vector2(r.end.x - 38, r.position.y + 6), Vector2(32, 32))
				c.draw_rect(badge, cc)
				var key: String = KEYS[sel] if page == 0 else "1"
				var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				c.draw_string(font, badge.position + Vector2(16 - kw / 2.0, 24), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0))
			row += 1
	# bottom bar: what you've picked, and the button
	var y := view.y - 92.0
	var sx := view.x / 2.0 - 2.0 * 250.0 - 100.0
	if page == 0:
		for i in 4:
			var r := Rect2(Vector2(sx + i * 250.0, y), Vector2(236, 56))
			c.draw_rect(r, Color(0.06, 0.03, 0.08, 0.95))
			var txt: String = KEYS[i] + "   -"
			var colr := Color(0.5, 0.5, 0.5)
			if i < picked.size():
				var a := AugDB.get_aug(picked[i])
				txt = KEYS[i] + "   " + a.name
				colr = ChipDB.COLORS[a.color]
			c.draw_rect(r, colr, false, 2.0)
			c.draw_string(font, r.position + Vector2(14, 36), txt, HORIZONTAL_ALIGNMENT_LEFT, 220, 18, colr)
	else:
		_back_rect = Rect2(Vector2(sx, y), Vector2(200, 56))
		c.draw_rect(_back_rect, Color(0.12, 0.06, 0.14))
		c.draw_rect(_back_rect, Color(1, 0.6, 0.9, 0.6), false, 2.0)
		c.draw_string(font, _back_rect.position + Vector2(40, 36), "< AUGMENTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.95))
		var r2 := Rect2(Vector2(sx + 250.0, y), Vector2(486, 56))
		var e := EqDB.get_eq(gear)
		var colr2: Color = ChipDB.COLORS[e.color] if e.size() > 0 else Color(0.5, 0.5, 0.5)
		c.draw_rect(r2, Color(0.06, 0.03, 0.08, 0.95))
		c.draw_rect(r2, colr2, false, 2.0)
		c.draw_string(font, r2.position + Vector2(14, 36), "1   " + (e.name if e.size() > 0 else "-"), HORIZONTAL_ALIGNMENT_LEFT, 460, 18, colr2)
	_next_rect = Rect2(Vector2(sx + 4 * 250.0 + 10.0, y - 4), Vector2(230, 64))
	var ok := picked.size() == 4 if page == 0 else gear != ""
	c.draw_rect(_next_rect, Color(1.0, 0.3, 0.75, 0.9) if ok else Color(0.25, 0.15, 0.22))
	var st := ""
	if page == 0:
		st = "NEXT: EQUIPMENT" if ok else "PICK %d MORE" % (4 - picked.size())
	else:
		st = "START RUN" if ok else "PICK ONE"
	var stw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_string(font, _next_rect.position + Vector2(115 - stw / 2.0, 40), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0) if ok else Color(0.7, 0.6, 0.7))
