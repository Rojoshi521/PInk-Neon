extends Control
const Metro = preload("res://scripts/metro_ui.gd")
## One presentation for run offers, chest rewards and Capacitor targets.
signal selected(index: int)

const Art = preload("res://scripts/run/choice_art.gd")
const DB = preload("res://scripts/run/chip_db.gd")
const Synergy = preload("res://scripts/run/synergies.gd")

var index: int
var data: Dictionary
var kind: String
var key_label: String
var compact: bool
var rewards_of_color := 0
var color: Color
var portrait: Control
var panel := Control.new()
var hover := false
var progress := 0.0
var lift := 0.0
var recipes := []
var spin := 0.
var projected := 0
var recipe_index := 0
var completion := false
const SetArt = preload("res://scripts/run/set_art.gd")


func setup(number: int, category: String, item: Dictionary, key: String, dimensions: Vector2, target := false) -> void:
	index = number
	kind = category
	data = item
	key_label = key
	compact = target
	size = dimensions
	color = DB.COLORS[data.color]
	progress = -.14 * index
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(MenuAudio.hover)
	mouse_entered.connect(func(): hover = true)
	mouse_exited.connect(func(): hover = false; recipe_index = 0)
	panel.size = size
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.modulate.a = 0
	panel.draw.connect(_paint)
	add_child(panel)
	portrait = Art.new()
	var side := 212.0 if compact else (222.0 if kind == "chip" else 258.0)
	if kind=="chip" and data.has("id"):
		recipes = Run.Sets.matching(data.id,Run.set_counts)
		if recipes:
			var owned: int = Run.set_counts.get(recipes[0],0)
			projected = owned+int(not Run.has(data.id))
			completion = projected==3 and owned==2
			if owned: side = 176.
	portrait.setup(kind, data, side)
	portrait.position = Vector2((size.x - side) * .5, 57)
	panel.add_child(portrait)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		selected.emit(index)


func _process(delta: float) -> void:
	spin += delta
	if recipes and projected>=2: panel.queue_redraw()
	var target := 1.0 if hover else 0.0
	if progress >= 1.0 and lift == target:
		return
	progress = minf(1.0, progress + delta * 3.8)
	lift = move_toward(lift, target, delta * 9)
	panel.modulate.a = maxf(progress, 0)
	panel.position.y = 36 * pow(1.0 - maxf(progress, 0), 2) - 12.0 * lift
	panel.queue_redraw()


func _shape(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut), a + Vector2(cut, 0)])


func _text(font: Font, label: String, baseline: float, px: int, ink: Color, at_x := -1.0, limit := -1.0) -> void:
	if at_x < 0.0:
		at_x = size.x * .5
	if limit < 0.0:
		limit = size.x - 36.0
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while width > limit and px > 13:
		px -= 1
		width = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	panel.draw_string(font, Vector2(roundf(at_x - width * .5), baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _paint() -> void:
	var font := ThemeDB.fallback_font
	var box := Rect2(Vector2.ZERO, size)
	var shell := _shape(box, 23.0)
	var mid := size.x * .5
	var edge := size.y
	var split := portrait.position.y + portrait.size.y + 19.0
	var accent := DB.ink(data.color).lerp(Color.WHITE, .19)
	Metro.frame(panel,box,10)
	panel.draw_colored_polygon(_shape(Rect2(2, 2, size.x - 4, split - 2), 22), Color.BLACK if data.color == "corrupted" else Color("0b0914"))
	for i in range(22, 0, -1):
		panel.draw_circle(Vector2(mid, (split + 34) * .5), i * (split - 37) / 44, Color(color, .011 + .006 * lift))
	panel.draw_polyline(shell, Color(accent, .57 + .43 * lift), 2.0 + lift, true)
	panel.draw_line(Vector2(24, 1), Vector2(96, 1), accent, 4, true)
	for i in 3:
		var p := Vector2(size.x - 53 + 11 * i, edge - 8)
		panel.draw_line(p, p + Vector2(6, -8), Color(accent, .45 + .25 * lift), 4.0, true)
	var number_box := Rect2(20, 16, 38, 32)
	Metro.stop(panel,Vector2(78,32),Metro.ROUTE[index%6],10)
	panel.draw_rect(number_box, Color(color, .14))
	panel.draw_rect(number_box, Color(accent, .65), false, 1.5)
	if rewards_of_color > 0:
		panel.draw_polyline(PackedVector2Array([Vector2(30,32), Vector2(37,39), Vector2(49,25)]), accent, 3, true)
	else:
		_text(font, str(index + 1), 39, 20, Color.WHITE, 39)
	var family: String = DB.GROUP_NAMES[data.color] if kind == "chip" else String(data.color).to_upper()
	if data.has("passive_slot"):
		family = "PINK   /   PASSIVE %d" % data.passive_slot
	var w := font.get_string_size(family, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_text(font, family, 39, 16, accent, size.x - w * .5 - 22)
	panel.draw_line(Vector2(0, split), Vector2(size.x, split), Color(color, .33), 2)
	for n in [12, 6, 3]:
		panel.draw_line(Vector2(mid - 49, split), Vector2(mid + 49, split), Color(color, 2.5 / n), n)
	panel.draw_line(Vector2(mid - 47, split), Vector2(mid + 47, split), Color.WHITE, 1.4)
	if kind == "chip":
		var tag := "ONCE PER RUN"
		if data.has("stack"):
			tag = "COPY   %d / %d" % [data.stack, Run.STACK_LIMIT]
		var badge := Rect2(mid - 78, split - 16, 156, 30)
		panel.draw_rect(badge, Color("#160e1d"))
		panel.draw_rect(badge, Color(accent, .8), false, 1.5)
		_text(font, tag, split + 5, 16, accent)
	if hover:
		panel.draw_rect(Rect2(9,split+19,size.x-18,41),Metro.PINK)
	_text(Metro.font(),data.name,split+48,27,Metro.INK if hover else Metro.WHITE)
	if compact:
		var current := 1 + Run.capacitor_slots.count(index)
		_text(font, "%s   /   %d → %d CHARGES" % [key_label, current, current + 1], edge - 30, 18, accent)
		return
	var desc_color := Color("ded9eb") if not data.has("bad") else Color("86f8b2")
	panel.draw_multiline_string(font, Vector2(24, split + 88), data.desc, HORIZONTAL_ALIGNMENT_CENTER, size.x - 48, 20, -1, desc_color)
	if data.has("bad"):
		panel.draw_multiline_string(font, Vector2(24, split + 147), data.bad, HORIZONTAL_ALIGNMENT_CENTER, size.x - 48, 20, -1, Color("ff7d8f"))
	else:
		panel.draw_line(Vector2(26, edge - 68), Vector2(size.x - 26, edge - 68), Color(accent, .17))
		if kind == "chip":
			_text(font, _synergy(), edge - 30, 17, accent)
		else:
			_text(font, "%s   /   %ds CD   /   +1 %s" % [key_label, int(data.cd), String(data.color).to_upper()], edge - 30, 18, accent)
	if recipes and Run.set_counts.has(recipes[0]):
		var n: int = recipes[0]
		var tint: Color = SetArt.GOLD if completion else SetArt.colors(n)[0]
		var width := 2.2+1.2*sin(spin*4.)
		if projected>=2:
			panel.draw_polyline(shell,Color(tint,.8),width+1.,true)
			if completion:
				var f := fmod(spin*.56,1.)
				for i in 4: panel.draw_line(shell[i].lerp(shell[i+1],f),shell[i].lerp(shell[i+1],minf(1.,f+.25)),Color.WHITE,4.,true)
		var y := edge-(79. if not data.has("bad") else 37.)
		panel.draw_rect(Rect2(14,y-22,size.x-28,43),Color(tint,.12))
		SetArt.emblem(panel,Vector2(43,y),n,19,spin)
		var prefix := "COMPLETE   " if completion else ("ACTIVE   " if projected==3 else "")
		_text(font,"%s%s   %d/3"%[prefix,Run.Sets.ALL[n][0].to_upper(),projected],y+6,16,tint,mid+19,size.x-100)


func _synergy() -> String:
	var n: int = Run.synergy_points(data.color) + maxi(1, rewards_of_color)
	for t in Synergy.TIERS.size():
		if n == Synergy.TIERS[t]:
			return "%s   /   %s" % [Synergy.TIER_NAMES[t], Synergy.SYNERGIES[data.color].tiers[t]]
		if n < Synergy.TIERS[t]:
			return "%s SYNERGY    %d / %d" % [String(data.color).to_upper(), n, Synergy.TIERS[t]]
	return "SYNERGY MAXED"
