extends Node2D
## Everything about the player on screen:
##  - bottom left: health (gold = overheal), shield (light blue = extra shield), buffs, light
##    debuffs, bleeding/poison, and the light exposure meter
##  - bottom middle: dash charges and the four abilities (1–4) with their cooldowns
##  - bottom right: the gun and its ammo (and the reload bar)
##  - top left: the microchips you've picked this run
##  - a red flash around the edges when hit, and "YOU'RE DOWN"

@export var bar_size := Vector2(320, 20)
@export var bar_color := Color(1.0, 0.2, 0.45)
@export var low_color := Color(1.0, 0.75, 0.2)    ## Bar color when health is low.

const ChipDB = preload("res://scripts/run/chip_db.gd")
const ChipSymbols = preload("res://scripts/run/chip_symbols.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const PassiveIcons = preload("res://scripts/run/passive_icons.gd")
const Synergies = preload("res://scripts/run/synergies.gd")
const SYN_ORDER := ["pink", "red", "orange", "purple", "blue", "green"]

const ICON_COLORS := {
	"shield": Color(0.3, 0.7, 1.0), "speed": Color(1.0, 0.6, 0.15), "gun": Color(1.0, 0.2, 0.2),
	"cooldown": Color(0.8, 0.3, 1.0), "light": Color(1.0, 0.25, 0.65),
}

const DEBUFF_NAMES := {"ferret_slow": "BITE SLOW", "techie_slow": "SLOWED", "slow": "SLOWED", "short_range": "SHORT RANGE", "slow_dash": "SLOW DASH"}
const DEBUFF_COLORS := {"ferret_slow": Color("ff55ac"), "techie_slow": Color("39faff"), "slow": Color(1.0, 0.6, 0.2), "short_range": Color(0.4, 0.75, 1.0), "slow_dash": Color(0.8, 0.4, 1.0)}
const STATUS_NAMES := {"bleed": "BLEEDING", "poison": "POISONED"}
const STATUS_COLORS := {"bleed": Color(1.0, 0.2, 0.2), "poison": Color(0.5, 1.0, 0.3)}

var player: Node
var _shown := -1.0     # the white "just lost" chunk shrinks down to the real health
var _icons := {}


func _icon(kind: String) -> Texture2D:
	if not _icons.has(kind):
		_icons[kind] = load("res://art/pickups/buff_%s.png" % kind)
	return _icons[kind]


func _chip_icon(col: String) -> Texture2D:
	var k := "chip_" + col
	if not _icons.has(k):
		_icons[k] = load("res://art/ui/chips/chip_%s.png" % col)
	return _icons[k]


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	if _shown < 0.0 or _shown < player.health:
		_shown = player.health
	else:
		_shown = maxf(player.health, _shown - player.max_health * 0.6 * delta)
	queue_redraw()


func _text(font: Font, at: Vector2, s: String, size: int, col: Color, outline := 4) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.85))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _health_label() -> String:
	var label := "HEALTH  %d / %d" % [ceili(player.health), ceili(player.max_health)]
	if player.overheal > 0.0:
		label += "  +%d" % ceili(player.overheal)
	return label


func _draw() -> void:
	if player == null:
		return
	var view := get_viewport_rect().size
	var font := ThemeDB.fallback_font

	# Time Fracture: a purple tint while enemies are slowed
	if Run.enemy_time < 1.0:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.5, 0.2, 0.9, 0.12))
	# Red flash around the screen edges when hit.
	var flash: float = player.hurt_flash*Settings.hit_flash*.01
	if flash > 0.0:
		var edge := 90.0
		for i in 6:
			var inset := edge * i / 6.0
			var a := flash * 0.10 * (1.0 - i / 6.0)
			draw_rect(Rect2(Vector2(inset, inset), view - Vector2(inset, inset) * 2.0), Color(1, 0.05, 0.15, a), false, edge / 6.0)

	# Health bar (overheal shows as gold past the end).
	var pos := Vector2(28, view.y - 54)
	var r := Rect2(pos, bar_size)
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	var shown := clampf(_shown / player.max_health, 0.0, 1.0)
	draw_rect(r.grow(3), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(r.position, Vector2(r.size.x * shown, r.size.y)), Color(1, 1, 1, 0.85))
	var fill := bar_color.lerp(low_color, 0.0 if frac > 0.3 else 1.0 - frac / 0.3)
	draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), fill)
	if player.overheal > 0.0:
		var ow := r.size.x * clampf(player.overheal / player.max_health, 0.0, 0.4)
		draw_rect(Rect2(Vector2(r.end.x, r.position.y), Vector2(ow, r.size.y)), Color(1.0, 0.85, 0.3))
	draw_rect(r, Color(1, 0.5, 0.75, 0.7), false, 1.5)
	_text(font, pos + Vector2(0, -8), _health_label(), 18, Color(1, 0.8, 0.9))

	# Light exposure: a thin pink bar under the health bar.
	var er := Rect2(Vector2(pos.x, r.end.y + 8), Vector2(bar_size.x, 5))
	draw_rect(er.grow(1), Color(0, 0, 0, 0.7))
	var ec := Color(1.0, 0.3, 0.8)
	if player.overexposed and int(Time.get_ticks_msec() / 150) % 2 == 0:
		ec = Color(1, 1, 1)
	draw_rect(Rect2(er.position, Vector2(er.size.x * player.exposure / 100.0, er.size.y)), ec)
	if player.exposure > 1.0:
		_text(font, Vector2(er.end.x + 8, er.end.y + 4), "OVEREXPOSED" if player.overexposed else "LIGHT EXPOSURE", 12, ec, 3)

	# Shield: always shown (your own shield), extra shield in a lighter blue after it.
	var top := pos.y - 34.0
	var ms: float = player.max_shield()
	if ms > 0.0 or player.overshield > 0.0:
		var sr := Rect2(Vector2(pos.x, pos.y - 40), Vector2(bar_size.x, 10))
		draw_rect(sr.grow(2), Color(0, 0, 0, 0.75))
		if ms > 0.0:
			draw_rect(Rect2(sr.position, Vector2(sr.size.x * clampf(player.shield / ms, 0.0, 1.0), sr.size.y)), Color(0.3, 0.7, 1.0))
		top = sr.position.y - 6.0
		var sl := "SHIELD  %d" % ceili(player.shield)
		if player.overshield > 0.0:
			# extra shield: a thin pale bar just above (full width = 100 extra)
			var orr := Rect2(Vector2(sr.position.x, sr.position.y - 9), Vector2(sr.size.x, 5))
			draw_rect(orr.grow(1), Color(0, 0, 0, 0.75))
			draw_rect(Rect2(orr.position, Vector2(orr.size.x * clampf(player.overshield / 100.0, 0.0, 1.0), orr.size.y)), Color(0.75, 0.92, 1.0))
			sl += "  +%d" % ceili(player.overshield)
			top = orr.position.y - 6.0
		_text(font, sr.position + Vector2(sr.size.x + 10, 10), sl, 16, Color(0.6, 0.85, 1.0))

	if preload("res://scripts/effects/mastery_card.gd").paint(self,Run.character,player.sprite.sprite_frames,Vector2(pos.x,top-57.),246.,Time.get_ticks_msec()*.001):
		top -= 60.
	# Active buffs: their picture with the seconds left, in a row above.
	var x := pos.x
	for kind in ["shield", "speed", "gun", "cooldown", "light"]:
		if not player.buffs.has(kind):
			continue
		var left: float = player.buffs[kind]
		var full: float = player.buff_lengths.get(kind, left)
		var tex := _icon(kind)
		var h := 46.0
		var w := h * tex.get_width() / tex.get_height()
		var box := Rect2(Vector2(x, top - h - 18), Vector2(maxf(w, 34.0), h))
		var blink := left < 2.0 and int(Time.get_ticks_msec() / 125) % 2 == 0
		if not blink:
			draw_texture_rect(tex, Rect2(box.position + Vector2((box.size.x - w) / 2.0, 0), Vector2(w, h)), false)
		var tr := Rect2(Vector2(box.position.x, box.end.y + 4), Vector2(box.size.x, 4))
		draw_rect(tr, Color(0, 0, 0, 0.7))
		draw_rect(Rect2(tr.position, Vector2(tr.size.x * clampf(left / full, 0.0, 1.0), tr.size.y)), ICON_COLORS[kind])
		_text(font, Vector2(box.position.x, tr.end.y + 14), "%d" % ceili(left), 14, Color(1, 1, 1), 3)
		x += box.size.x + 14.0

	# Light debuffs, the pink ward, bleeding and poison: coloured tags with the seconds left.
	var tags := []
	if player.debuffs.has("spotlight_slow"):
		tags.append(["SPOTLIGHT SLOW",Color("ffc756"),player.debuffs.spotlight_slow])
	if player.get("warded"):
		tags.append(["WARD", Color(1.0, 0.35, 0.75), -1.0])
	for kind in ["ferret_slow", "techie_slow", "slow", "short_range", "slow_dash"]:
		if player.debuffs.has(kind):
			tags.append([DEBUFF_NAMES[kind], DEBUFF_COLORS[kind], player.debuffs[kind]])
	for e in [["REFRACTION", "refraction_time", Color(1.0, 0.35, 0.8)], ["MIRROR", "mirror_time", Color(0.4, 0.8, 1.0)], ["SURGE", "surge_time", Color(0.4, 1.0, 0.45)],
			["MUTATION", "mutation_time", Color(0.4, 1.0, 0.45)], ["VELOCITY", "velocity_time", Color(1.0, 0.6, 0.2)], ["BULLET STORM", "storm_time", Color(1.0, 0.25, 0.25)], ["SHIELD SURGE", "surge_shield_time", Color(0.4, 0.8, 1.0)]]:
		if player.get(e[1]) > 0.0:
			tags.append([e[0], e[2], player.get(e[1])])
	for kind in player.statuses:
		tags.append([STATUS_NAMES.get(kind, kind.to_upper()), STATUS_COLORS.get(kind, Color.WHITE), player.statuses[kind][1]])
	for t in tags:
		var txt: String = t[0] if t[2] < 0.0 else "%s %d" % [t[0], ceili(t[2])]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var tb := Rect2(Vector2(x, top - 40), Vector2(tw + 14, 24))
		draw_rect(tb, Color(0, 0, 0, 0.7))
		draw_rect(tb, t[1], false, 2.0)
		draw_string(font, tb.position + Vector2(7, 17), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, t[1])
		x += tb.size.x + 8.0

	_draw_abilities(view, font)
	_draw_passives(view, font)
	_draw_ammo(view, font)
	_draw_chips(font)
	_draw_ascensions(view, font)
	if not player.dead and player.flow.points>0:
		_draw_flow(view)

	# Down.
	if player.dead:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.15, 0, 0.05, 0.45))
		var big := "YOU'RE DOWN"
		var w3 := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		var c := view / 2.0
		_text(font, c + Vector2(-w3 / 2.0, 0), big, 64, Color(1, 0.25, 0.4), 8)
		var small := "RUN OVER - reached round %d. Starting a new run..." % Run.round_num
		var w4 := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_text(font, c + Vector2(-w4 / 2.0, 44), small, 24, Color(1, 0.8, 0.9), 5)


func _draw_flow(view: Vector2):
	var f = player.flow
	var tier: int = f.rank
	var active := tier==6
	var tint: Color = f.COLORS[tier]
	var pulse: float = f.flash/.36
	if active and pulse>0.:
		for i in 5:
			draw_rect(Rect2(Vector2.ZERO,view).grow(-7.-i*14.),Color("ff4498",pulse*(.3-i*.055)),false,14.)
	var at := view-Vector2(594,116)
	var box := Rect2(at,Vector2(278,84))
	Metro.frame(self,box,6)
	var face := Metro.font()
	draw_rect(Rect2(at+Vector2(5,6),Vector2(53,72)),Color(tint,.13+.24*pulse))
	draw_rect(Rect2(at+Vector2(5,6),Vector2(3,72)),tint)
	draw_string(face,at+Vector2(9,55),f.GRADE[tier],HORIZONTAL_ALIGNMENT_CENTER,49,30 if active else 36,tint)
	var left := at+Vector2(68,0)
	draw_string(face,left+Vector2(0,24),f.TITLE[tier],HORIZONTAL_ALIGNMENT_LEFT,200,17,tint)
	for i in 15:
		var col := Color("38324c")
		if active:
			col = Color.from_hsv(fposmod(i*.05-f.drive*.44,1.),.67,1.)
		elif i<f.points:
			col = tint.lerp(Color.WHITE,pulse*.55)
		var start := left+Vector2(i*13,33)
		draw_colored_polygon([start,start+Vector2(10,0),start+Vector2(7,11),start+Vector2(-3,11)],col)
	var fraction: float = f.drive/f.DURATION if active else f.grace/f.WINDOW
	draw_rect(Rect2(left+Vector2(0,49),Vector2(192,3)),Color("443858"))
	draw_rect(Rect2(left+Vector2(0,49),Vector2(192*fraction,3)),tint)
	var note: String = f.notice if f.notice_time>0. else ("SLASH  +  WAVE" if active else "NEON FLOW")
	var count := "%.1fS" % f.drive if active else "%d/15" % f.points
	draw_string(face,left+Vector2(0,72),note,HORIZONTAL_ALIGNMENT_LEFT,146,12 if note.length()>15 else 13,Color("f6f0ff"))
	draw_string(face,left+Vector2(148,72),count,HORIZONTAL_ALIGNMENT_RIGHT,46,12,tint)


# Dash charges and the four abilities, bottom middle.
func _draw_abilities(view: Vector2, font: Font) -> void:
	var ab = player.abilities
	if ab == null:
		return
	var box := 76.0
	var gap := 44.0
	var total := 4 * box + 3 * gap
	var x0 := view.x / 2.0 - total / 2.0
	var y0 := view.y - box - 40.0
	for i in 4:
		var key: String = Run.SLOT_KEYS[i]
		var r := Rect2(Vector2(x0 + i * (box + gap), y0), Vector2(box, box))
		if i >= Run.augment_limit():
			var lock := ChipDB.ink("corrupted")
			draw_rect(r, Color("#200d1c"))
			draw_rect(r, lock, false, 2.5)
			_text(font, r.position + Vector2(8, 26), key, 24, lock)
			_text(font, r.position + Vector2(10, 56), "LOCKED", 14, lock)
			_text(font, r.position + Vector2(1, box + 16), "POWER TRIP", 12, lock)
			continue
		var usable: bool = ab.charges[i] > 0
		var col: Color = ab.slot_color(i)
		Metro.frame(self,r,5)
		if not usable:
			var k: float = clampf(ab.cd_left[i] / maxf(ab.length(i), 0.01), 0.0, 1.0)
			draw_rect(Rect2(r.position, Vector2(box, box * k)), Color(0, 0, 0, 0.6))
		draw_rect(r, Color(col, 1.0 if usable else 0.4), false, 2.5)
		_text(font, r.position + Vector2(8, 26), key, 24, Color(1, 1, 1) if usable else Color(0.6, 0.6, 0.6))
		if not usable:
			var secs := "%.1f" % ab.cd_left[i] if ab.cd_left[i] < 10.0 else "%d" % ceili(ab.cd_left[i])
			var sw := font.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_text(font, r.position + Vector2(box / 2.0 - sw / 2.0, box / 2.0 + 14), secs, 20, Color(1, 0.9, 1))
		if ab.max_charges(i) > 3:
			_text(font, r.position + Vector2(box - 34, 18), "%d/%d" % [ab.charges[i], ab.max_charges(i)], 14, col)
		elif ab.max_charges(i) > 1:
			for c in ab.max_charges(i):
				draw_circle(r.position + Vector2(box - 10 - c * 12, 10), 4.0, col if c < ab.charges[i] else Color(0.3, 0.3, 0.3))
		var nm: String = ab.slot_name(i)
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(font, Vector2(r.position.x + box / 2.0 - nw / 2.0, r.end.y + 16), nm, 12, col, 3)
	# dash charges, to the left
	var dx := x0 - 30.0
	var mx: int = player.max_dash_charges()
	for c in mx:
		var p := Vector2(dx - c * 22.0, y0 + box / 2.0)
		var full: bool = c < player.dash_charges
		draw_circle(p, 8.0, Color(1.0, 0.6, 0.2) if full else Color(0.25, 0.2, 0.15))
		draw_arc(p, 8.0, 0, TAU, 20, Color(1.0, 0.6, 0.2, 0.8), 1.5)
	_text(font, Vector2(dx - (mx - 1) * 22.0 - 20, y0 + box / 2.0 + 30), "DASH", 13, Color(1.0, 0.75, 0.4), 3)
	# Equipment, to the right, set apart
	if ab.slots.size() > 4 and ab.slots[4] != "":
		var er := Rect2(Vector2(x0 + total + 50.0, y0), Vector2(box, box))
		var ecol: Color = ab.slot_color(4)
		var eok: bool = ab.charges[4] > 0
		var beacon: bool = ab._beacon != null
		Metro.frame(self,er,5)
		if not eok and not beacon:
			var ek: float = clampf(ab.cd_left[4] / maxf(ab.length(4), 0.01), 0.0, 1.0)
			draw_rect(Rect2(er.position, Vector2(box, box * ek)), Color(0, 0, 0, 0.6))
		draw_rect(er, Color(ecol, 1.0 if eok or beacon else 0.4), false, 2.5)
		draw_rect(er.grow(4), Color(ecol, 0.35), false, 1.0)
		_text(font, er.position + Vector2(8, 26), Run.SLOT_KEYS[4], 24, Color(1, 1, 1) if eok or beacon else Color(0.6, 0.6, 0.6))
		if beacon:
			_text(font, er.position + Vector2(8, box - 10), "RETURN", 13, ecol, 3)
		elif not eok:
			var es := "%.1f" % ab.cd_left[4] if ab.cd_left[4] < 10.0 else "%d" % ceili(ab.cd_left[4])
			var esw := font.get_string_size(es, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_text(font, er.position + Vector2(box / 2.0 - esw / 2.0, box / 2.0 + 14), es, 20, Color(1, 0.9, 1))
		var en: String = ab.slot_name(4)
		var enw := font.get_string_size(en, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(font, Vector2(er.position.x + box / 2.0 - enw / 2.0, er.end.y + 16), en, 12, ecol, 3)
	if ab.hacked_time > 0 or ab.blackout_time > 0:
		var pink := Color("ff559f")
		var label := "HACKED    /    AUGMENTS + EQUIPMENT OFFLINE    %.1f s" % ab.hacked_time
		if ab.hacked_time <= 0:
			label = "BLACKOUT    /    AUGMENTS OFFLINE    %.1f s" % ab.blackout_time
		var w := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		_text(font,Vector2(view.x*.5-w*.5,y0-15),label,17,pink,5)
		for slot in (5 if ab.hacked_time > 0 else 4):
			if ab.slots[slot] == "":
				continue
			var x := x0 + (slot*(box+gap) if slot < 4 else total+50)
			var area := Rect2(x,y0,box,box)
			draw_rect(area,Color(.13,.015,.10,.77))
			draw_rect(area,pink,false,2)
			_text(font,area.position+Vector2(8,26),Run.SLOT_KEYS[slot],24,Color.WHITE)
			_text(font,area.position+Vector2(7,58),"OFFLINE",14,pink)


# The gun and its ammo, bottom right.
func _draw_passives(view: Vector2, font: Font) -> void:
	var traits = player.passives
	var character: Dictionary = Run.CHARACTERS[traits.hero]
	for i in character.passives.size():
		var id: String = character.passives[i]
		var at := view + Vector2(-189 + 64*i, -168)
		var lit := true
		var caption := ""
		match id:
			"hive_mind":
				caption = "%d/%d" % [player.trio.bees(), int(Run.passive_value(id))]
			"honeycomb":
				lit = player.trio.barrier <= 0
				caption = "READY" if lit else "%ds" % ceili(player.trio.barrier)
			"pollination":
				caption = str(player.trio.pollen.size())
			"overclock":
				caption = "+%d%%" % int(player.trio.heat * Run.passive_value(id))
			"scrap_metal":
				caption = "%d/%d" % [Run.trio_kills % Run.trigger_interval(id),Run.trigger_interval(id)]
			"short_circuit":
				lit = player.trio.swings >= Run.trigger_interval(id)-1
				caption = "%d/%d" % [player.trio.swings,Run.trigger_interval(id)]
			"combo_counter":
				caption = "+%d%%" % int(player.trio.bonus())
			"power_up":
				caption = "%d/%d" % [Run.trio_kills % Run.trigger_interval(id),Run.trigger_interval(id)]
				if player.trio.duration > 0:
					caption = "%ds" % ceili(player.trio.duration)
					_text(font, at + Vector2(-42,-37), player.trio.boost + " +35%", 15, character.accent)
			"extra_life":
				lit = not Run.extra_life_used
				caption = "1 UP" if lit else "USED"
			"quickdraw":
				lit = traits.quickdraw > 0
				if lit:
					caption = "%.1fs" % traits.quickdraw
			"encore":
				lit = traits.encore > 0
				if lit:
					caption = "+%d%%" % int(Run.passive_value(id))
			"hot_swap":
				lit = false
				for mark in traits.marks.values():
					if mark.weapon != "":
						lit = true
						break
			"freeze_frame":
				lit = traits.flash_cd <= 0
				var needed := int(Run.passive_value(id))
				caption = "%d/%d" % [mini(needed, traits.focus.size()), needed] if lit else "%ds" % ceili(traits.flash_cd)
			"perfect_focus":
				var best := 0.0
				for held in traits.focus.values():
					best = maxf(best, held)
				lit = best > 0
				caption = "+%d%%" % floori(traits.focus_percent(best))
			"double_exposure":
				lit = traits.hits >= Run.trigger_interval(id)-1
				caption = "%d/%d" % [traits.hits,Run.trigger_interval(id)]
			"perfect_step":
				lit = player.dash_charges > 0 or (player.dash_timer > 0 and not traits.step_used)
			"lone_wolf":
				lit = traits.lone
				if lit:
					caption = "+%d%%" % int(Run.passive_value(id))
			"shadow_walker":
				lit = traits.shadow > 0 or traits.shadow_cd <= 0
				if traits.shadow > 0:
					caption = "%.1fs" % traits.shadow
				elif not lit:
					caption = "%ds" % ceili(traits.shadow_cd)
		PassiveIcons.draw(self, id, at, 46, character.accent, lit)
		var stacks := Run.copies(Run.PASSIVE_CHIPS[i])
		if stacks > 0:
			var badge := at + Vector2(19, -19)
			draw_circle(badge, 10, Color("#120a1e"))
			draw_circle(badge, 8, ChipDB.COLORS.pink)
			_text(font, badge + Vector2(-4, 5), str(stacks), 13, Color.WHITE, 2)
		if caption != "":
			var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			_text(font, at + Vector2(-w * .5, 40), caption, 15, Color.WHITE)


func _draw_kit(right: float, y: float, font: Font) -> void:
	var kit = player.trio
	var color: Color = player.aim_cone_color
	var title: String = player.weapon_stats[player.weapon()].label
	var status := ""
	var fill := 1.0
	var segments := 1
	var cap: int = kit.capacity()
	match kit.hero:
		"hotwire":
			status = "READY" if player.fire_timer <= 0 else "SWING"
			fill = 1.0 - player.fire_timer / maxf(.001, kit.swing_interval)
		"swarm":
			var ready := maxi(0, cap - kit.flights.size())
			status = "%d / %d" % [ready,cap] if ready > 0 else "RETURNING"
			segments = cap
			fill = float(ready) / cap
		"highscore":
			status = "%d / %d" % [floori(kit.energy),cap] if not kit.depleted else "RECHARGING"
			fill = kit.energy / cap
			segments = 5
	if kit.unlimited() and kit.hero != "hotwire":
		status = "UNLIMITED"
		fill = 1
	var origin := Vector2(right - 208, y - 49)
	Metro.frame(self,Rect2(origin,Vector2(208,84)),7)
	_text(font, origin + Vector2(10,21), title, 15, color, 2)
	_text(font, origin + Vector2(10,53), status, 25, Color.WHITE, 2)
	var step := 188.0 / segments
	for i in segments:
		var bar := Rect2(origin + Vector2(10 + step*i,64),Vector2(step - 2,10))
		draw_rect(bar,Color(color,.23))
		bar.size.x *= clampf(fill * segments - i,0,1)
		draw_rect(bar,color)


func _draw_ammo(view: Vector2, font: Font) -> void:
	var w: String = player.weapon()
	var right := view.x - 40.0
	var y := view.y - 60.0
	if w == "":
		var t := "UNARMED  (mouse wheel)"
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_text(font, Vector2(right - tw, y + 10), t, 20, Color(0.8, 0.7, 0.8))
		return
	if player.trio.specialized():
		_draw_kit(right,y,font)
		return
	var mag: int = player.mag_size(w)
	var left: int = player.ammo.get(w, 0)
	var big := "%d" % left
	var small := " / %d" % mag
	var bw := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var sw := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var col := Color(1, 0.9, 0.95) if left > mag * 0.25 else Color(1.0, 0.4, 0.35)
	_text(font, Vector2(right - bw - sw, y + 14), big, 46, col, 6)
	_text(font, Vector2(right - sw, y + 14), small, 24, Color(0.8, 0.7, 0.8))
	var gun_name: String = player.weapon_stats[w].label
	var nw := font.get_string_size(gun_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_text(font, Vector2(right - nw, y - 34), gun_name, 16, player.aim_cone_color)
	if player.reload_timer > 0.0:
		var rr := Rect2(Vector2(right - 180, y + 26), Vector2(180, 6))
		draw_rect(rr.grow(1), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(rr.position, Vector2(rr.size.x * (1.0 - player.reload_timer / maxf(player.reload_length, 0.01)), rr.size.y)), Color(1.0, 0.85, 0.4))
		_text(font, Vector2(right - 180, y + 50), "RELOADING", 14, Color(1.0, 0.85, 0.4), 3)
	elif left == 0:
		_text(font, Vector2(right - 120, y + 50), "PRESS R", 14, Color(1.0, 0.4, 0.35), 3)


# The chips you've picked, top left (under the debug text).
func _draw_chips(font: Font) -> void:
	if Run.chips.is_empty():
		_draw_synergy_list(font, 98)
		return
	var x := 24.0
	var y := 100.0
	var s := 40.0
	_text(font, Vector2(x, y), "MICROCHIPS (%d)" % Run.chips.size(), 14, Color(1, 0.7, 0.9), 3)
	y += 8.0
	var i := 0
	var mouse := get_viewport().get_mouse_position()
	var hover_text := ""
	for id in Run.chip_ids():
		var color_name: String = ChipDB.get_chip(id).color
		var tint := ChipDB.ink(color_name)
		var rect := Rect2(Vector2(x + (i % 12) * (s + 5), y + int(i / 12) * (s + 6)), Vector2(s, s))
		if color_name == "corrupted":
			for step in 4:
				draw_rect(rect.grow(step),Color(1,1,1,.2/(step+1)),false,2)
			draw_rect(rect,Color.BLACK)
			draw_rect(rect.grow(-3),Color.WHITE,false,1.5)
			for pin in 4:
				var d := 7 + pin*8
				draw_rect(Rect2(rect.position+Vector2(d,0),Vector2(3,s)),tint)
				draw_rect(Rect2(rect.position+Vector2(0,d),Vector2(s,3)),tint)
			draw_rect(rect.grow(-4),Color.BLACK)
		else:
			draw_texture_rect(_chip_icon(color_name),rect,false)
			draw_rect(rect.grow(-6), Color("#130d1c"))
		ChipSymbols.draw_symbol(self, id, tint, rect.get_center(), 1.05)
		if Run.copies(id) > 1:
			var badge := Rect2(rect.end - Vector2(22, 13), Vector2(24, 17))
			draw_rect(badge, Color("#120b19"))
			draw_rect(badge, tint, false)
			_text(font, badge.position + Vector2(3, 13), "×%d" % Run.copies(id), 13, Color.WHITE, 1)
		if rect.has_point(mouse):
			var c := Run.chip_details(id)
			var rank := " ×%d/%d" % [c.stack, Run.STACK_LIMIT] if c.has("stack") else ""
			hover_text = c.name + rank + "   /   " + c.desc + ("  /  " + c.bad if c.has("bad") else "")
		i += 1
	if hover_text != "":
		_text(font, Vector2(mouse.x + 16, mouse.y + 4), hover_text, 15, Color(1, 0.9, 1), 4)
	_draw_synergy_list(font, y + 22.0 + ceili(i / 12.0) * (s + 6))


# Under the chips: each colour you're collecting, its synergy tier and how many for the next.
func _draw_synergy_list(font: Font, y: float) -> void:
	var x := 24.0
	for col in SYN_ORDER:
		var n: int = Run.synergy_points(col)
		if n == 0:
			continue
		var t: int = Run.tier(col)
		var c: Color = ChipDB.COLORS[col]
		var txt: String = "%s %d" % [col.to_upper(), n]
		if t > 0:
			txt += "  %s: %s" % [Synergies.TIER_NAMES[t - 1], Synergies.SYNERGIES[col].tiers[t - 1]]
		if t < 4:
			txt += "   (next at %d)" % Synergies.TIERS[t]
		draw_rect(Rect2(Vector2(x, y - 11), Vector2(10, 10)), c if t > 0 else Color(c, 0.4))
		_text(font, Vector2(x + 16, y), txt, 14, c if t > 0 else Color(c, 0.6), 3)
		y += 20.0
	_text(font, Vector2(x, y + 4), "TAB  Loadout     H  Synergies + Sets", 12, Color(1, 0.8, 0.9, 0.6), 3)


# Ascension powers (12 points of one colour): their charge or time left, above the abilities.
func _draw_ascensions(view: Vector2, font: Font) -> void:
	var rows := []
	var p = player
	if Run.syn("pink", 4):
		rows.append(["SPECTRUM OVERDRIVE", "pink", p.sovereign_time / 8.0 if p.sovereign_time > 0.0 else p.sovereign_charge, p.sovereign_time > 0.0, "PRESS G" if p.sovereign_charge >= 1.0 else "stand in light"])
	if Run.syn("purple", 4) and p.abilities:
		var ab = p.abilities
		var used := 0
		var have: Array = ab.filled()
		for k in have:
			if ab._od_used[k]:
				used += 1
		rows.append(["NEURAL OVERDRIVE", "purple", ab.overdrive_time / 8.0 if ab.overdrive_time > 0.0 else (1.0 if ab.overdrive_ready else used / maxf(1.0, have.size())), ab.overdrive_time > 0.0, "PRESS G" if ab.overdrive_ready else "use all your abilities"])
	if Run.syn("orange", 4):
		rows.append(["PHANTOM MODE", "orange", p.phantom_time / 8.0 if p.phantom_time > 0.0 else p.phantom_charge, p.phantom_time > 0.0, "DASH" if p.phantom_charge >= 1.0 else "keep moving"])
	if Run.syn("blue", 4):
		rows.append(["AEGIS MODE", "blue", p.aegis_time / 8.0 if p.aegis_time > 0.0 else p.aegis_charge, p.aegis_time > 0.0, "absorb damage"])
	if Run.syn("green", 4):
		rows.append(["REBIRTH", "green", p.rebirth_time / 8.0 if p.rebirth_time > 0.0 else p.immortal_reserve, p.rebirth_time > 0.0, "READY" if p.immortal_reserve >= 1.0 else "heal to fill"])
	if Run.syn("red", 4):
		rows.append(["ONSLAUGHT", "red", p.onslaught_time / 6.0 if p.onslaught_time > 0.0 else p.onslaught / 30.0, p.onslaught_time > 0.0, "%d / 30 hits" % p.onslaught])
	var y := view.y - 200.0 - rows.size() * 26.0
	for r in rows:
		var c: Color = ChipDB.COLORS[r[1]]
		var w := 260.0
		var x := view.x / 2.0 - w / 2.0
		var active: bool = r[3]
		var br := Rect2(Vector2(x, y), Vector2(w, 8))
		draw_rect(br.grow(2), Color(0, 0, 0, 0.75))
		var fc := c if not active else (Color(1, 1, 1) if int(Time.get_ticks_msec() / 120) % 2 == 0 else c)
		draw_rect(Rect2(br.position, Vector2(w * clampf(r[2], 0.0, 1.0), 8)), fc)
		var label: String = r[0] + ("  ACTIVE" if active else "  -  " + r[4])
		_text(font, Vector2(x, y - 4), label, 13, c, 3)
		y += 26.0
