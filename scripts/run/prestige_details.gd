extends Control
## Read-only comparison of one path's contribution to the build.
const DB = preload("res://scripts/run/prestige_db.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const SOFT := Color("c6bdd8")
const GOLD := Color("ffda74")
const NOTES := {
	"crit":"Adds percentage points to your chance of a critical hit.",
	"crit_dmg":"Increases the damage multiplier on critical hits.",
	"fire_rate":"Increases how often you can attack.",
	"mag":"Increases magazine size, rounded to whole rounds.",
	"dash_cd":"Reduces the wait between dashes.",
	"move":"Increases movement speed.",
	"spread":"Tightens both aimed and hip-fire shots.",
	"ability_area":"Expands the reach of area-based augments.",
	"ability_cd":"Shortens the wait between augment uses.",
	"light_res":"Weakens harmful light effects. Resistance caps at 90%.",
	"dmg":"Increases the damage of your attacks.",
	"armor":"Reduces bullet, explosive and melee damage.",
	"max_health":"Raises your maximum HP.",
	"heal_recv":"Increases the health you recover from healing.",
	"ability_dmg":"Increases damage dealt by augments.",
	"max_shield":"Raises the amount of shield you can hold.",
	"shield_regen":"Increases shield recovery per second.",
	"equip_cd":"Shortens the wait between equipment uses."
}
var form := ""
var live := false

func show_form(id: String, current_rider: bool):
	form = id
	live = current_rider
	size = Vector2(1036,704)
	queue_redraw()

func _line(text: String, x: int, y: int, px: int, color: Color, w: int = 0, led := false):
	var font: Font = Metro.font() if led else ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font,Vector2(x,y),text,align,w if w else -1,px,color)

func _draw():
	var data: Array = DB.FORMS[form]
	var tint := Color(data[2])
	Metro.frame(self,Rect2(Vector2.ZERO,size),16)
	_line("PRESTIGE BONUSES",42,63,29,tint,0,true)
	_line("Choose one path after clearing round 10. These bonuses last for the run.",42,106,24,SOFT)
	draw_rect(Rect2(31,136,974,52),tint.darkened(.83))
	_line("STAT",51,170,18,SOFT,0,true)
	for i in 3:
		_line(["PRESTIGE","EXTRA","TOTAL"][i],419+i*193,170,18,[Metro.WHITE,tint,GOLD][i],193,true)
	var y := 235
	for stat in data[5]:
		var base := DB.bonus(form,stat,false)
		var total := DB.bonus(form,stat,true)
		var hive: bool = form=="queen" and stat=="mag"
		_line("Hive capacity" if hive else DB.STATS[stat],51,y,28,Metro.WHITE)
		for i in 3:
			var value := DB.format_bonus(stat,[base,total-base,total][i])
			_line(value,419+i*193,y,29,[Metro.WHITE,tint,GOLD][i],193)
		_line("Increases the size of your swarm." if hive else NOTES[stat],51,y+37,22,SOFT)
		draw_line(Vector2(42,y+59),Vector2(994,y+59),Color(tint,.23),2)
		y += 109
	_line("TRANSCENDENCE",42,462,26,GOLD,0,true)
	_line("Both bonuses grow by %d%%. The total column includes that extra gain." % roundi((DB.TRANSCENDENCE_MULT-1.)*100),42,508,24,Metro.WHITE)
	for i in 2:
		var hue: String = data[i+3]
		var color := Run.ChipDB.ink(hue)
		var x := 42+486*i
		draw_rect(Rect2(x,534,464,58),color.darkened(.83))
		Metro.stop(self,Vector2(x+27,563),color,9)
		var amount := "%d / %d" % [Run.synergy_points(hue),DB.POINTS] if live else str(DB.POINTS)
		_line(hue.to_upper()+"   "+amount+" POINTS",x+52,571,20,color,0,true)
	_line("Keep both colors at %d+ synergy points to stay Transcendent." % DB.POINTS,42,632,24,Metro.WHITE)
	_line("Matching chips, active augments and equipped gear each count for one point.",42,669,22,SOFT)
