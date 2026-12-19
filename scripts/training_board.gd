extends Node2D
## Hits enter once, after the dummy resolves modifiers. Keep unrounded values
## for sorting and shares, including fractional crits and delayed echoes.
const Metro = preload("res://scripts/metro_ui.gd")
const LABELS := {
	"echo":"DOUBLE EXPOSURE", "hot_swap":"HOT SWAP", "flash":"FLASH POINT",
	"perfect_step":"PERFECT STEP", "companion":"HIVE MIND",
	"short_circuit":"SHORT CIRCUIT", "turret":"SENTRY TURRET",
	"rail":"RAIL CANNON", "explosive":"SEEKER DRONE", "nanite":"NANITE CANISTER"
}
const WINDOW := 5.
var amounts := {}
var ranked := []
var total := 0.
var hits := 0
var ttk := -1.
var peak := 0.
var status := 0.
var crits := 0
var biggest := 0.
var clock := 0.
var recent := []
var rolling := 0.


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	position = get_viewport_rect().size*.5+Vector2(382,-476)


func source_name(info: Dictionary) -> String:
	var weapons: Dictionary = Run.CHARACTERS[Run.character].weapons
	var slot: String = info.get("weapon","")
	if weapons.has(slot): return weapons[slot].label
	if info.get("rupture",false): return "RUPTURE"
	if info.get("infect",false): return "CONTAGION"
	if info.get("dash",false) and info.get("ability",false): return "PHASE DASH"
	var id: String = info.get("source",info.get("kind","other"))
	return LABELS.get(id,id.replace("_"," ").to_upper())


func record(damage: float, info: Dictionary) -> void:
	var label := source_name(info)
	amounts[label] = amounts.get(label,0.)+damage
	total += damage
	hits += 1
	crits += int(info.get("crit",false))
	biggest = maxf(biggest,damage)
	recent.append(Vector2(clock,damage))
	rolling += damage
	peak = maxf(peak,rolling/WINDOW)
	if info.get("infect",false) or info.get("rupture",false) or info.get("dot",false) or info.get("environment",false): status += damage
	ranked = amounts.keys()
	ranked.sort_custom(func(a,b): return amounts[a]>amounts[b])
	queue_redraw()


func _physics_process(delta: float) -> void:
	clock += delta
	while recent and recent[0].x<=clock-WINDOW:
		rolling -= recent.pop_front().y
		if recent.is_empty(): rolling = 0.
		queue_redraw()


func _text(x: float,y: float,s: String,px: int,col := Metro.WHITE,width := -1.) -> void:
	var align := HORIZONTAL_ALIGNMENT_RIGHT if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(Metro.font(),Vector2(x,y),s,align,width,px,col)


func _draw() -> void:
	var cyan: Color = Metro.ROUTE[1]
	var soft := Color("b9aaca")
	Metro.frame(self,Rect2(0,0,520,740),18)
	_text(26,49,"DAMAGE REPORT",32,Metro.PINK)
	_text(28,94,"TOTAL DAMAGE",17,soft)
	_text(270,94,"DPS / LAST 5S",17,soft,218)
	_text(28,143,"%.1f"%total,32)
	_text(270,143,"%.1f"%(rolling/WINDOW),32,cyan,218)
	draw_line(Vector2(26,169),Vector2(494,169),Color("623757"),2)
	_text(28,206,"HITS  %d"%hits,17)
	_text(178,206,"CRITS  %d"%crits,17,Metro.ROUTE[2])
	_text(320,206,"MAX  %.1f"%biggest,17,Metro.WHITE,168)
	_text(28,265,"SOURCE",17,soft)
	_text(254,265,"DAMAGE",17,soft,117)
	_text(382,265,"SHARE",17,soft,106)
	if ranked.is_empty():
		_text(28,332,"HIT THE DUMMY TO BEGIN",22,cyan)
		_text(28,376,"TOP DAMAGE APPEARS FIRST",17,soft)
	for i in ranked.size():
		var label: String = ranked[i]
		var amount: float = amounts[label]
		var share := amount/total
		var y := 316.+i*minf(55.,350./ranked.size())
		var tint: Color = Metro.ROUTE[i%Metro.ROUTE.size()]
		Metro.stop(self,Vector2(37,y-8),tint,9.)
		_text(59,y,label,17,tint if i==0 else Metro.WHITE)
		_text(254,y,"%.1f"%amount,17,Metro.WHITE,117)
		_text(382,y,"%.1f%%"%(share*100),19,tint,106)
		draw_rect(Rect2(28,y+12,462,5),Color("342337"))
		draw_rect(Rect2(28,y+12,462*share,5),tint)
	draw_line(Vector2(26,647),Vector2(494,647),Color("623757"),2)
	_text(28,686,"ACCURACY  %.1f%%"%Run.training.accuracy(),17,cyan)
	_text(252,686,"TTK  "+("%.2f S"%ttk if ttk>=0. else "--"),17,cyan,235)
	_text(28,719,"PEAK  %.1f DPS"%peak,16,soft)
	_text(250,719,"STATUS  %.1f"%status,16,soft,237)
