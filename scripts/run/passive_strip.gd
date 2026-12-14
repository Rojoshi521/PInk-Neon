extends Control
const Metro = preload("res://scripts/metro_ui.gd")
## The carriage previews permanent upgrades. Tab uses installed passive chips.
const Icons = preload("res://scripts/run/passive_icons.gd")
const PINK := Color("ff74bb")
const BIOS := {
	"protagonist": "Alternate pistol and rifle to refill ammo and trigger blasts.",
	"photographer": "Line up targets and hold focus for precise, high-damage shots.",
	"volt": "Dash through danger and isolate targets with a rapid-fire SMG.",
	"swarm": "Launch %d homing bees and grow a hive of companions." % Run.HIVE_SIZE,
	"hotwire": "Brawl up close with %d° clamp sweeps. Keep swinging to build speed." % Run.CLAMP_ARC,
	"highscore": "Bounce shots around corners and chain kills for arcade boosts.",
}
const EFFECTS := {
	"quickdraw": "Switch weapons for +{v}% damage for 2 seconds.",
	"encore": "Each kill refills {v}% of your stowed magazine.",
	"hot_swap": "Hit a foe with both weapons within 3s for a {v} damage blast. 5s cooldown per foe.",
	"freeze_frame": "Focus on {v} for 0.5s to freeze them for 1.5s (0.5s for elites). {cd}s cooldown.",
	"perfect_focus": "Gain {v}% critical chance per second against each foe in focus, up to 25%.",
	"double_exposure": "Every fifth hit repeats for {v}% of its damage.",
	"perfect_step": "Dash through a projectile to return a slash for {v} damage. Once per dash.",
	"lone_wolf": "Deal {v}% more damage with exactly one enemy nearby.",
	"shadow_walker": "Leave colored light to turn invisible for {v}s. 8s cooldown.",
	"hive_mind": "Every 5 kills adds a companion bee, up to {v} companions.",
	"honeycomb": "Charge a barrier that blocks one hit every {v}s.",
	"pollination": "Marked foes take {v}% more damage. On death, marks spread to 3 nearby foes.",
	"overclock": "Each swing grants {v}% attack speed, up to 10 stacks. Stop attacking to cool down.",
	"scrap_metal": "Restore {v} shield every 5 kills.",
	"short_circuit": "Every fourth swing deals {v} damage to nearby enemies.",
	"combo_counter": "Gain {v}% damage per kill, up to 50%. Taking damage breaks the combo.",
	"power_up": "Every 10 kills drops a speed, fire rate or damage boost lasting {v}s.",
	"extra_life": "Once per run, revive with {v}% health and 2s of invulnerability.",
}
var hero := ""
var live := false


func show_hero(id: String, in_run := false) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hero = id
	live = in_run
	visible = hero != ""
	queue_redraw()


func effect(id: String, stacks: int) -> String:
	var value := Run.passive_value(id) if live else float(Run.PASSIVE_UPGRADES[id][0])
	var cooldown := Run.flash_cooldown(stacks) if live else 8. + Run.skills.bonus(hero,"freeze_frame")
	if not live and id != "freeze_frame":
		value += Run.skills.bonus(hero,id)
	var amount := String.num(value,1).trim_suffix(".0")
	if id == "freeze_frame":
		amount += " foe" if value == 1 else " foes"
	var text: String = EFFECTS[id].replace("{v}",amount).replace("{cd}",str(int(cooldown)))
	for index in range(3,Run.skills.SIZE):
		if not Run.skills.owns(hero,id,index):
			continue
		match Run.skills.PATHS[id][index-3][1]:
			"flash_draw": text = text.replace("2 seconds","3 seconds")
			"long_fuse": text = text.replace("within 3s","within 6s")
			"chain_fuse": text = text.replace("5s cooldown","2s cooldown")
			"fast_shutter": text = text.replace("for 0.5s to","for 0.25s to")
			"stop_motion": text = text.replace("1.5s (0.5s","2.25s (0.75s")
			"sharp_eye": text = text.replace("25%","40%")
			"contact_sheet": text = text.replace("fifth","fourth")
			"burn_in": text = text.replace(amount+"%",str(int(value)+25)+"%")
			"sharpen": text = text.replace(amount+" damage",str(int(value)+20)+" damage")
			"twin_hunt": text = text.replace("exactly one enemy","one or two enemies")
			"fade": text = text.replace("8s cooldown","5s cooldown")
			"brood": text = text.replace("5 kills","4 kills")
			"crosswind": text = text.replace("3 nearby","6 nearby")
			"scrapper": text = text.replace("5 kills","4 kills")
			"triple_beat": text = text.replace("fourth","third")
			"save_state": text = text.replace("breaks","halves")
			"high_roller": text = text.replace("50%","75%")
			"prize_drop": text = text.replace("10 kills","7 kills")
			"spawn_guard": text = text.replace("2s of","4s of")
	return text


func _draw() -> void:
	if hero.is_empty():
		return
	var data: Dictionary = Run.CHARACTERS[hero]
	var accent: Color = data.accent
	var font := ThemeDB.fallback_font
	Metro.frame(self,Rect2(Vector2.ZERO,size),10 if live else 19)
	draw_line(Vector2(20,54),Vector2(size.x-20,54),Metro.PINK,2)
	draw_string(Metro.font(),Vector2(22,39),data.name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,26,accent.lightened(.19))
	var intro: String = "PASSIVES    /    CURRENT EFFECTS" if live else BIOS[hero]
	var spent: int = Run.skills.learned.get(hero,[]).size()
	if live:
		if Run.grid_bonus: intro += "   /   GRID +1"
		if Run.sky_bonus: intro += "   /   SKYWAY +1 DASH +15%"
		if Run.growth_bonus: intro += "   /   HP +25%"
	if live and spent:
		intro += "    /    %d %s" % [spent,"SKILL" if spent == 1 else "SKILLS"]
	draw_string(font,Vector2(236,38),intro,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("ede6fa"))
	var w := (size.x-24)/3
	for i in 3:
		var x := 12+i*w
		var id: String = data.passives[i]
		var n := Run.copies(Run.PASSIVE_CHIPS[i]) if live else 0
		var tint := PINK if n else accent
		draw_rect(Rect2(x,61,w-8,size.y-75), Color("34122c") if n else Color(Metro.GLASS,.55))
		draw_line(Vector2(x+16,90),Vector2(x+16,size.y-20),Color(Metro.ROUTE[i],.4),3)
		Metro.stop(self,Vector2(x+16,90),Metro.ROUTE[i])
		Icons.draw(self,id,Vector2(x+56,90),40,tint)
		draw_string(Metro.font(),Vector2(x+81,97),Icons.LABELS[id][0],HORIZONTAL_ALIGNMENT_LEFT,-1,18 if live else 22,Metro.WHITE)
		if Run.skills.owns(hero,id):
			draw_line(Vector2(x+35,111),Vector2(x+76,111),accent,3)
		if n:
			draw_string(font,Vector2(x+w-126,91),"PINK ×%d" % n,HORIZONTAL_ALIGNMENT_RIGHT,100,17,PINK)
		draw_multiline_string(font,Vector2(x+34,128),effect(id,n),HORIZONTAL_ALIGNMENT_LEFT,w-50,18,-1,Color("e0dcf1"))
