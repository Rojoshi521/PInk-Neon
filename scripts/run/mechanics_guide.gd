extends Control
const Metro = preload("res://scripts/metro_ui.gd")
signal closed

const Data = preload("res://scripts/run/mechanics_data.gd")
const SetArt = preload("res://scripts/run/set_art.gd")
const Art = preload("res://scripts/run/choice_art.gd")
const PINK := Color("ff5ea3")
const MINT := Color("62ebdf")
const WHITE := Color("fff5fc")
const SOFT := Color("c6bfdc")
const PANEL := Color("18152a")
const LINE := Color("443953")
var live := false
var from_pause := false
var start_synergies := false
var catalog := []
var category := 0
var index := 0
var tabs: Array[Button] = []
var entries := []
var search := LineEdit.new()
var list := VBoxContainer.new()
var scroll := ScrollContainer.new()
var detail := Control.new()
var count_label: Label


func _style(fill: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(1)
	style.border_color = edge
	style.set_border_width_all(2)
	return style


func _place(parent: Control, node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size
	parent.add_child(node)


func _panel(parent: Control, rect: Rect2, fill: Color, edge := Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",_style(fill,edge))
	_place(parent,p,rect)
	Metro.panel(p,12 if rect.size.y > 600 else 6)
	return p


func _label(parent: Control, value: String, rect: Rect2, px: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	if value == "PINK NEON" or value in ["/    MECHANICS","/    SYNERGIES"] or px >= 39:
		label.add_theme_font_size_override("font_size",mini(px,int(rect.size.x/(maxi(1,value.length())*.77))))
		label.add_theme_font_override("font",Metro.font())
	_place(parent,label,rect)
	return label


func _button(value: String) -> Button:
	var b := Button.new()
	MenuAudio.watch(b)
	b.text = value
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",24)
	b.add_theme_color_override("font_color",SOFT)
	b.add_theme_color_override("font_hover_color",Metro.INK)
	b.add_theme_stylebox_override("normal",_style(PANEL,LINE))
	b.add_theme_stylebox_override("hover",_style(Metro.PINK,PINK))
	b.add_theme_stylebox_override("pressed",_style(Color("522443"),PINK))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,MINT))
	return b


func _ready():
	catalog = Data.catalog()
	if live:
		catalog[Data.SET_TAB].sort_custom(func(a,b): return Run.set_counts.get(a.number,0)>Run.set_counts.get(b.number,0))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color("090618fa")
	_place(self,dim,Rect2(0,0,1920,1080))
	_label(self,"PINK NEON",Rect2(100,47,200,42),26,PINK)
	_label(self,"/    MECHANICS",Rect2(291,43,620,50),35,WHITE)
	_label(self,"← →   Categories     ↑ ↓   Entries     F   Search     PgUp / PgDn   Read     Tab   Resume" if live and not from_pause else "← →   Categories      ↑ ↓   Entries      F   Search      PgUp / PgDn   Read",Rect2(640,48,840,42),20,SOFT)
	var destination := "PAUSE" if from_pause else ("LOADOUT" if live else "MAIN MENU")
	var back := _button("‹   "+destination+"     ESC")
	_place(self,back,Rect2(1510,38,310,62))
	back.pressed.connect(func(): closed.emit())
	var tab_x := 100.
	var widths := [164,137,119,111,146,154,165,205,154,112,152,110]
	for i in Data.Categories.size():
		var tab := _button("  "+Data.Categories[i].to_upper())
		Metro.button(tab,i%11,11 if i in [0,4,5,6,7,8,10] else 12)
		_place(self,tab,Rect2(tab_x,132,widths[i]-12,69))
		tab_x += widths[i]
		tab.pressed.connect(_switch.bind(i))
		tabs.append(tab)
	_panel(self,Rect2(100,226,522,788),Color("100e20"),LINE)
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size",24)
	var field := _style(PANEL,LINE)
	field.set_content_margin_all(14)
	search.add_theme_stylebox_override("normal",field)
	_place(self,search,Rect2(122,249,478,65))
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_s):
		if list.get_child_count(): list.get_child(0).grab_focus())
	count_label = _label(self,"",Rect2(128,326,448,35),18,MINT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_place(self,scroll,Rect2(120,372,482,618))
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",7)
	scroll.add_child(list)
	_place(self,detail,Rect2(650,226,1170,788))
	if start_synergies:
		show_synergies()
	else:
		_switch(0)
		if live:
			_select(Run.CHARACTERS.keys().find(Run.character))


func show_synergies():
	_switch(Data.SYNERGY_TAB)
	var best := 0
	for i in entries.size():
		if Run.synergy_points(entries[i].id)>Run.synergy_points(entries[best].id):
			best = i
	_select(best)


func _prestiges(hero: String):
	var gallery := preload("res://scripts/run/prestige_menu.gd").new()
	gallery.hero = hero
	gallery.live = live
	add_child(gallery)


func _input(event: InputEvent):
	if not is_visible_in_tree() or is_queued_for_deletion(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event is InputEventKey and event.pressed and not search.has_focus():
		match event.keycode:
			KEY_LEFT, KEY_RIGHT:
				_switch(posmod(category + (1 if event.keycode == KEY_RIGHT else -1),tabs.size()))
			KEY_UP, KEY_DOWN:
				if entries.size():
					_select(posmod(index + (1 if event.keycode == KEY_DOWN else -1),entries.size()))
					scroll.ensure_control_visible(list.get_child(index))
			KEY_F:
				search.grab_focus()
			KEY_PAGEUP, KEY_PAGEDOWN:
				if not entries.is_empty() and category!=Data.SYNERGY_TAB:
					var bar = detail.get_child(-1).get_v_scroll_bar()
					bar.value += bar.page * (.85 if event.keycode == KEY_PAGEDOWN else -.85)
			_:
				return
		get_viewport().set_input_as_handled()


func _switch(next: int):
	if is_node_ready():
		MenuAudio.play("page")
	category = next
	for i in tabs.size():
		tabs[i].add_theme_color_override("font_color",Metro.INK if i == next else SOFT)
		tabs[i].add_theme_stylebox_override("normal",_style(Metro.PINK,PINK) if i == next else _style(PANEL,LINE))
	search.placeholder_text = "Search "+Data.Categories[next].to_lower()
	search.text = ""
	_filter("")


func _tint(row: Dictionary) -> Color:
	var hue: String = row.get("color","")
	return row.get("tint",Data.Chips.ink(hue) if Data.Chips.COLORS.has(hue) else MINT)


func _filter(value: String):
	for child in list.get_children():
		child.free()
	entries.clear()
	for row in catalog[category]:
		var words := "%s %s %s %s" % [row.name,row.get("tag",""),row.get("color",""),row.get("desc","")]
		if category == 1:
			words += " " + " ".join(Data.TACTICS[row.id])
		if not value.strip_edges().is_empty() and words.findn(value.strip_edges()) < 0:
			continue
		var caption: String = row.caption if category==7 and row.id in ["microchips","workbench"] else row.name
		if category==Data.SET_TAB:
			caption = "     "+caption+("   ·   %d/3" % Run.set_counts.get(row.number,0) if live else "")
		if category==Data.SYNERGY_TAB:
			caption = row.id.to_upper()+"    /    "+row.spectrum.sub if not live else "%s    /    %d %s" % [row.id.to_upper(),Run.synergy_points(row.id),"point" if Run.synergy_points(row.id)==1 else "points"]
		var b := _button(("        " if category==Data.SYNERGY_TAB else "      ")+caption)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0,84 if category==Data.SYNERGY_TAB else (48 if category==7 else 60))
		b.clip_text = true
		b.add_theme_font_size_override("font_size",20 if category==Data.SYNERGY_TAB else 22)
		b.pressed.connect(_select.bind(entries.size()))
		list.add_child(b)
		if category==7:
			var cost := _label(b,row.price,Rect2(0,0,172,48),19,_tint(row))
			cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cost.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT,PRESET_MODE_KEEP_SIZE,16)
			var normal := _tint(row)
			b.mouse_entered.connect(func(): cost.add_theme_color_override("font_color",Metro.INK))
			b.mouse_exited.connect(func(): cost.add_theme_color_override("font_color",Metro.INK if b.get_index()==index else normal))
		if category==Data.SET_TAB:
			var number: int = row.number
			b.draw.connect(func():SetArt.emblem(b,Vector2(30,30),number,21.))
		elif category==Data.SYNERGY_TAB:
			var hue := _tint(row)
			b.draw.connect(func(): Metro.stop(b,Vector2(19,42),hue,10))
		else:
			Metro.marker(b,entries.size(),17)
		entries.append(row)
	count_label.text = "%02d  /  %02d     %s" % [entries.size(),catalog[category].size(),Data.Categories[category].to_upper()]
	scroll.scroll_vertical = 0
	index = -1
	_select(0)


func _select(i: int):
	if i == index:
		return
	if index >= 0:
		MenuAudio.play("page")
		var old := list.get_child(index)
		old.add_theme_color_override("font_color",SOFT)
		if category==7:
			old.get_child(0).add_theme_color_override("font_color",_tint(entries[index]))
		old.add_theme_stylebox_override("normal",_style(PANEL,LINE))
	for node in detail.get_children():
		node.free()
	_panel(detail,Rect2(0,0,1170,788),PANEL,LINE)
	if entries.is_empty():
		_label(detail,"No matches. Try a different search.",Rect2(60,80,1000,64),30,SOFT)
		return
	index = i
	var row: Dictionary = entries[i]
	var tint := _tint(row)
	var selected := list.get_child(i)
	selected.add_theme_color_override("font_color",Metro.INK)
	if category==7:
		selected.get_child(0).add_theme_color_override("font_color",Metro.INK)
	selected.add_theme_stylebox_override("normal",_style(Metro.PINK,Metro.PINK))
	if category==Data.SET_TAB:
		_set_detail(row)
		return
	if category==Data.SYNERGY_TAB:
		_synergy_detail(row,tint)
		return
	var stage := _panel(detail,Rect2(40,34,308,273),Color("100f21"),tint.darkened(.5))
	stage.clip_contents = true
	var stats := []
	var rows := []
	match category:
		0:
			var hero: Dictionary = Run.CHARACTERS[row.id]
			var sprite := AnimatedSprite2D.new()
			sprite.sprite_frames = load(hero.frames)
			sprite.offset = Vector2(0,-210)
			sprite.position = Vector2(154,246)
			sprite.scale = Vector2.ONE * .48
			stage.add_child(sprite)
			sprite.play("idle_s")
			stats = row.stats
			rows = row.effects
		1:
			_enemy(stage,row,stats,rows)
		2:
			stage.draw.connect(func():
				for j in range(12,0,-1):
					stage.draw_circle(Vector2(154,136),j*10,Color(tint,.056))
				stage.draw_arc(Vector2(154,136),68,0,TAU,80,tint,5,true)
				stage.draw_circle(Vector2(154,136),37,tint)
				stage.draw_circle(Vector2(154,136),23,WHITE))
			stats = row.stats
			rows = row.effects
		9,10:
			if row.found:
				var art: Sprite2D
				if category==9:
					art = Data.Rooms.Marker.entrance(row.id,row.id in ["clinic","roof","market"],212)
				else:
					var districts = preload("res://scripts/run/districts.gd")
					art = districts.Gate.sprite(row.id,true,196)
				art.position = Vector2(154,136)
				stage.add_child(art)
			else:
				var unknown := _label(stage,"?",Rect2(0,0,308,273),92,SOFT)
				unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rows = row.effects
			stats = row.stats
		7:
			if row.get("surface",false):
				var art := Node2D.new()
				stage.add_child(art)
				var tile := {"kind":row.id,"axis":Vector2i.RIGHT,"charge":0.,"burn":0.,"heat":.75}
				art.draw.connect(func():
					preload("res://scripts/map/terrain_paint.gd").floor_tile(art,tile,Vector2(154,136),1.,false))
			else:
				var machine := Data.Station.Art.sprite("station_"+row.id,252,Vector2(.5,.5))
				var height := machine.get_rect().size.y*machine.scale.y
				if height>220:
					machine.scale *= 220./height
				machine.position = Vector2(154,136)
				stage.add_child(machine)
			stats = row.stats
			rows = row.effects
		6:
			stage.draw.connect(_event_icon.bind(stage,row.id,tint))
			stats = row.stats
			rows = row.effects
		_:
			if row.color == "gold":
				stage.draw.connect(func(): preload("res://scripts/run/gold_picker.gd").icon(stage,row.id,Vector2(154,136),232,0.))
			else:
				var icon := Art.new()
				icon.setup(["chip","augment","equipment"][category-3],row,232)
				icon.position = Vector2(38,20)
				stage.add_child(icon)
			if row.color == "gold":
				stats = [["Color","Gold"],["Max copies","1"],["Effect","Passive"]]
				rows = Data.legendary_rows(row)
			elif category == 3:
				stats = [["Color",row.color.capitalize()],["Max copies","1" if row.has("bad") else str(Run.STACK_LIMIT)],["Effect","Passive"]]
				rows = Data.chip_rows(row)
			else:
				stats = [["Key","Q" if category == 5 else "1 – 4"],["Cooldown","%s s" % row.cd],["Upgraded","%s s" % String.num(row.cd*.8,1)]]
				rows = [["Effect",row.desc]]
				var damage = Data.Abilities.DAMAGE.get(row.id)
				if damage != null:
					var unit: String = {"life_drain":"per second","contagion":"per second","nanite_canister":"per second","sentry_turret":"per shot","ricochet_array":"per orb","rail_cannon":"per beam"}.get(row.id,"per hit")
					rows.append(["Base damage","%s %s" % [damage,unit]])
				elif row.id == "rupture":
					rows.append(["Base damage","2.5× weapon damage"])
				if row.target != "":
					rows.append(["Target","Point at "+("an enemy" if row.target == "enemy" else "a light source")+" before activating."])
				if category == 4:
					var when := "after the first augment" if row.id in Data.Augments.NEEDS_ANOTHER else "from the start of a run"
					rows.append(["Exclusive augment","Available to %s %s." % [Run.CHARACTERS[row.rider].name,when]])
				if category == 5:
					rows.append(["Starting equipment", "Available to %s at the start of a run." % Run.CHARACTERS[row.rider].name])
					rows.append(["Level 3","Gain a second charge. "+Data.Abilities.equipment_bonus_for(row.color)])
	var tag: String = row.get("tag",Data.Chips.GROUP_NAMES.get(row.get("color",""),""))
	_label(detail,tag.to_upper(),Rect2(393,41,720,40),22,tint)
	_label(detail,row.name.to_upper(),Rect2(390,86,745,67),39 if row.name.length() > 21 else 47,WHITE)
	for k in stats.size():
		var x := 392 + k*248
		_panel(detail,Rect2(x,184,232,118),Color("100f21"))
		_label(detail,stats[k][0].to_upper(),Rect2(x+17,197,211,36),18,SOFT)
		_label(detail,stats[k][1],Rect2(x+17,232,211,52),29,tint)
	if category==0:
		var gallery_button := _button("   PRESTIGES")
		gallery_button.name = "Prestiges"
		Metro.button(gallery_button,3,18)
		_place(detail,gallery_button,Rect2(893,33,234,54))
		gallery_button.pressed.connect(_prestiges.bind(row.id))
		for tab in [4,5]:
			var strip := preload("res://scripts/run/equipment_strip.gd").new()
			strip.name = "Augments" if tab==4 else "Equipment"
			strip.position = Vector2(40,323+(tab-4)*62)
			detail.add_child(strip)
			strip.setup(row.id,1090,true,"augment" if tab==4 else "equipment")
			strip.inspected.connect(_show_item.bind(tab),CONNECT_DEFERRED)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.add_theme_font_size_override("normal_font_size",22 if category==0 else (23 if category>=6 else 25))
	body.add_theme_font_size_override("bold_font_size",22)
	body.add_theme_color_override("default_color",WHITE)
	body.add_theme_constant_override("line_separation",3 if category>=6 else 5)
	body.selection_enabled = true
	_place(detail,body,Rect2(44,458,1080,291) if category==0 else Rect2(44,347,1080,402))
	var blocks := PackedStringArray()
	for pair in rows:
		blocks.append("[color=#%s][b]%s[/b][/color]\n%s" % [tint.to_html(false),pair[0].to_upper(),pair[1]])
	body.text = "\n\n".join(blocks)


func _show_item(id: String, tab: int) -> void:
	_switch(tab)
	for i in entries.size():
		if entries[i].id==id:
			_select(i)
			scroll.ensure_control_visible(list.get_child(i))
			break


func _enemy(stage: Control, data: Dictionary, stats: Array, rows: Array):
	var info: Array = Data.TACTICS[data.id]
	if data.id=="rival":
		var rivals = Data.Director.Rivals
		var sprite := preload("res://scripts/run/rival_art.gd").new("protagonist").guide()
		sprite.position = Vector2(154,246)
		sprite.scale = Vector2.ONE*.9
		stage.add_child(sprite)
		stats.append_array([["First round",str(rivals.FIRST)],["Chance","%d%%" % rivals.CHANCE],["Bounty","Chip or %d scrap" % rivals.SCRAP]])
		rows.append_array([["Invasion",info[1]],["Overload",info[2]],["Bonus bounty","Open the wave chest. Install the corrupted chip or salvage it for scrap, then take the normal reward."]])
		for id in rivals.PROFILES:
			var profile: Dictionary = rivals.PROFILES[id]
			rows.append([Run.CHARACTERS[id].name+"   /   "+Run.ChipDB.get_chip(profile.chip).name,profile.tip])
		return
	var boss: bool = data.id in Data.Director.CellDB.BossCells.SPECS
	var foe
	if boss:
		foe = Data.Director.ArenaBoss.new()
		var arena := Node2D.new()
		stage.add_child(arena)
		foe.setup(data.id,arena)
		foe.max_health = foe.HEALTH[data.id]
	else:
		foe = load(Data.Director.ENEMY_SCENES[data.id]).instantiate()
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.position = Vector2(154,246)
	stage.add_child(foe)
	if foe.is_in_group("npc"):
		foe.remove_from_group("npc")
	foe.nameplate.hide()
	foe.facing = "s"
	foe.anim_action = "idle"
	foe._update_animation(0.)
	foe.sprite.pause()
	foe.scale = Vector2.ONE * minf(1.45,225. / foe.nameplate_height)
	stats.append(["Base health","%d HP" % foe.max_health])
	stats.append(["Chase speed","%d px/s" % foe.chase_speed])
	stats.append(["Armor","%d%%" % roundi(foe.armor*100)])
	rows.append(["Attack",info[1]])
	rows.append(["Abilities",info[2]])
	var values := PackedStringArray()
	for prop in foe.get_property_list():
		var key: String = prop.name
		if not (prop.usage & PROPERTY_USAGE_EDITOR):
			continue
		if key == "shoot_damage" and data.id not in ["h1","h2","hacker","overseer","billionaire","contractor","mercenary","rusher","techie","celebrity","blind_seer","hermit","surge","mirror","clipper","chemist","lamplighter","ruffian","gearhead","shinobi"]:
			continue
		if key.ends_with("_damage") or key.ends_with("_cooldown"):
			var label := "Shot damage" if key == "shoot_damage" else key.capitalize()
			values.append(label+"  "+str(foe.get(key)).trim_suffix(".0")+(" s" if key.ends_with("_cooldown") else ""))
	if values.size():
		rows.append(["Base stats","    ·    ".join(values)])
	rows.append(["Combat timer","Each minute adds %s%% to base health and %s%% to base damage." % [Data.Difficulty.HEALTH_PER_MINUTE*100,Data.Difficulty.DAMAGE_PER_MINUTE*100]])


# Eleven-pixel transit display symbols, one scanline per mask.
const EVENT_ICONS := {
	"rain":[0x70,0xf8,0x3fc,0x7ff,0x7fe,0,0x222,0x444,0,0x222,0x444],
	"flood":[0,0,0xcc,0x1fe,0x333,0,0xcc,0x1fe,0x333,0,0],
	"convoy":[0,0,0x7e0,0x7f8,0x7ec,0x7fe,0x7ff,0x7ff,0x198,0x198,0],
	"market":[0,0x1fc,0x3fe,0x7ff,0x555,0x222,0x222,0x3fe,0x3fe,0x3fe,0],
	"gang":[0,0x401,0x603,0x306,0x18c,0xf8,0x70,0x1dc,0x306,0x603,0],
	"gridlock":[0x401,0x673,0x7ff,0x5fd,0x3fe,0x36c,0x1fc,0xaa,0x70,0x20,0],
	"train":[0xfc,0x1fe,0x102,0x102,0x1fe,0x1fe,0x1b6,0x1fe,0xcc,0x1fe,0x303],
	"storm":[0x01C,0x038,0x070,0x0E0,0x1FE,0x3FC,0x038,0x070,0x0E0,0x1C0,0x180],
	"supply":[0x0F8,0x104,0x202,0x7FF,0x222,0x124,0x0F8,0x0D8,0x088,0x0D8,0x0F8],
	"ufo":[0x70,0xf8,0x1fc,0x3fe,0x7ff,0x555,0x1fc,0x88,0x104,0x202,0x401]
}


func _event_icon(stage: Control, id: String, tint: Color):
	var center := Vector2(154,136)
	for i in range(10,0,-1):
		stage.draw_circle(center,12*i,Color(tint,.04))
	for i in 4:
		stage.draw_arc(center,108,i*PI/2+.08,(i+1)*PI/2-.08,36,tint,4,true)
	for y in 11:
		for x in 11:
			if EVENT_ICONS[id][y] & (1<<(10-x)):
				stage.draw_rect(Rect2(center+Vector2(x-5,y-5)*13-Vector2(6,6),Vector2(12,12)),tint.lerp(WHITE,.45-y*.04))


func _set_detail(row: Dictionary):
	var n: int = row.number
	var recipe: Array = Run.Sets.ALL[n]
	var count: int = Run.set_counts.get(n,0) if live else 0
	var col: Color = row.tint
	var crest := _panel(detail,Rect2(36,32,200,180),Color("100d20"),LINE)
	crest.draw.connect(func():SetArt.emblem(crest,Vector2(100,90),n,81.))
	_label(detail,"SET %02d     /     %s"%[n,row.tag.to_upper()],Rect2(269,40,850,35),20,col)
	_label(detail,row.name.to_upper(),Rect2(266,79,857,72),44,WHITE)
	_label(detail,("%d / 3 INSTALLED"%count if count<3 else "SET COMPLETE") if live else "Collect three different chips in a single run.",Rect2(269,154,850,45),23,MINT)
	for i in 3:
		var id: String = recipe[1][i]
		var data: Dictionary = Run.ChipDB.get_chip(id)
		var active: bool = live and Run.has(id)
		var hue := Run.ChipDB.ink(data.color)
		var tile := _panel(detail,Rect2(36+i*371,242,355,173),Color("100d20"),hue if active else LINE)
		tile.draw.connect(func():SetArt.chip(tile,id,Vector2(49,56),31.))
		_label(tile,"INSTALLED" if active else (data.color.to_upper() if not live else "MISSING"),Rect2(102,17,238,34),16,MINT if active else SOFT)
		var title: String = Run.chip_details(id).name if live else data.name
		var px := mini(22,int(230./maxf(1.,ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)*22))
		_label(tile,title,Rect2(102,52,238,35),px,hue)
		var btn := _button("  VIEW CHIP")
		_place(tile,btn,Rect2(17,105,321,48))
		btn.pressed.connect(_show_item.bind(id,3))
	for i in 2:
		var ink := MINT if count>=2+i else col
		_label(detail,["2 / 3    PAIR BONUS","3 / 3    SET PASSIVE"][i]+("     •    ACTIVE" if count>=2+i else ""),Rect2(42,440+i*105,1040,43),21,ink)
		if i==0: _label(detail,recipe[2],Rect2(42,488,1070,42),23,WHITE)
	var body := RichTextLabel.new()
	body.add_theme_font_size_override("normal_font_size",23)
	body.text = Run.Sets.effect(n,Run.character) if live or n!=14 else "\n".join(Run.Sets.SIGNATURE.values())
	_place(detail,body,Rect2(42,593,1088,161))


func _synergy_detail(row: Dictionary, tint: Color):
	var data: Dictionary = row.spectrum
	var counts := Run.Synergies.TIERS
	var n := Run.synergy_points(row.id) if live else 0
	var tier := Run.tier(row.id) if live else 0
	_label(detail,data.title,Rect2(44,24,690,60),43,tint)
	_label(detail,data.sub,Rect2(46,85,650,36),24,WHITE)
	var progress := "Each tier keeps earlier bonuses."
	if live:
		progress = "All tiers active" if tier==counts.size() else "%d more for %s" % [counts[tier]-n,Run.Synergies.TIER_NAMES[tier].capitalize()]
	var note := _label(detail,progress,Rect2(626,40,495,45),24,WHITE)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for step in counts.back():
		var lit: bool = not live or step<n
		var bar := ColorRect.new()
		bar.color = tint if lit else Color("443953")
		_place(detail,bar,Rect2(730+step*33,96,27,10))
	for i in counts.size():
		var active := live and tier>i
		var y := 143+i*139
		var box := _panel(detail,Rect2(42,y,1086,124),tint.darkened(.68) if active else Color("100f21"),tint if active else LINE)
		var tag: String = Run.Synergies.TIER_NAMES[i]
		_label(box,"%d POINTS" % counts[i],Rect2(22,14,185,42),28,tint)
		_label(box,tag,Rect2(22,60,188,40),20,SOFT)
		var heading: String = data.tiers[i]
		if active:
			heading += "    /    ACTIVE"
		elif live and i==tier:
			heading += "    /    NEXT"
		_label(box,heading,Rect2(221,9,840,36),23,tint)
		var bonus := _label(box,"",Rect2(221,45,832,68),21,WHITE)
		bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bonus.text = data.text[i]
		box.name = "Tier%d" % i
		bonus.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var sources := "Regular chips, active augments and equipment add 1 point each. Gold and corrupted chips add 0."
	if live:
		sources = "Chips  %d     +     Active augments  %d     +     Equipment  %d     =     %d %s points" % [
			Run.count(row.id), Run.augment_points(row.id), Run.equipment_points(row.id), n, row.id]
	_label(detail,sources,Rect2(44,704,1085,53),21,SOFT)
