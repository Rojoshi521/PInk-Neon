extends RefCounted
## Resolve the finishing hit once, before shield and death callbacks discard context.
const NEON := Color("ff389f")
const PALETTE := {
	"bullet":NEON,"melee":Color("ff7447"),"shock":Color("6aeaff"),"fire":Color("ff8b34"),
	"poison":Color("91f542"),"ice":Color("a9f8ff"),"gravity":Color("bc69ff"),
	"laser":Color("ff5286"),"dash":Color("ffe270"),"crash":Color("ffd489"),
	"blast":Color("ffae44"),"crit":NEON,"shatter":Color("77dfff"),"shield":Color("4094ff"),
	"armor":Color("ffc954"),"plate":Color("ffdfac"),"vapor":Color("ff60ce")}
const MUTANTS := ["rat","ferret","cat","pigeon","toad","crab","moth","armadillo","jellyfish",
	"chameleon","spider","porcupine","anglerfish","kangaroo","wretch"]
const HEAVY := ["brute","butcher","bouncer","armadillo","overseer","hermit","gearhead","convoy"]
const FINALS := {
	"rampage":Color("ff6248"),"rummage":Color("b0f739"),"madame_static":Color("6bedff"),
	"prism":Color("fa53d7"),"rgb01":Color("64ffbd"),"sold_out":Color("ffbc33"),
	"pinch":Color("ff526c"),"toxolotl":Color("91ff5d"),"crescendo":Color("bb95ff"),
	"architect":Color("82f7ff"),"gridlock":Color("ff454f")}


static func identity(n) -> String:
	if "boss_id" in n: return str(n.boss_id)
	if n.has_meta("roster_id"): return n.get_meta("roster_id")
	if "truck" in n: return "convoy" if n.truck else "gridlock"
	if "kind" in n and n.kind is String: return n.kind
	return n.get_script().resource_path.get_file().get_basename()


static func material(id: String) -> String:
	if id in FINALS: return "boss"
	if id in MUTANTS: return "mutant"
	if id in ["invention","mercenary_turret","convoy","turret","drone","robot","robot_dog","mech"]: return "machine"
	return "human"


static func impact(info: Dictionary,frozen: bool) -> String:
	var source: String = info.get("source","")
	var kind: String = info.get("kind","")
	var element: String = info.get("impact","")
	var infusion: String = info.get("infusion","")
	if element in PALETTE: return element
	if element in ["current","neuro","overload","discharge","arc","transformer"]: return "shock"
	if frozen or element in ["frost","freeze"] or infusion=="blue": return "ice"
	if source=="singularity" or element in ["pull","implosion"] or infusion=="purple": return "gravity"
	if info.get("dash",false) or kind=="dash_trail": return "dash"
	if info.get("electric",false) or kind=="short_circuit": return "shock"
	if element in ["chemical","toxic","blight","contamination","corrosion"] or infusion=="green" or source=="contagion" or kind=="nanite": return "poison"
	if source in ["rail_cannon","rupture"] or kind in ["laser","beam","rail","rail_cannon"] or info.get("chip_set",0) in [7,13,26]: return "laser"
	if element in ["inferno","napalm","heat","burn","fuel"] or infusion=="red": return "fire"
	if info.get("blast_fx",false) or kind in ["explosive","chain_reaction","barrel"] or element in ["thermal","detonation"]: return "blast"
	if info.get("incendiary",false): return "fire"
	if kind in ["melee","drop"] or source=="execution" or info.get("clamp",false): return "melee"
	return "bullet"


static func overkill(damage: float,remaining: float) -> int:
	if remaining<=0.: return 0
	var ratio := damage/remaining
	if ratio>=5.: return 4
	if ratio>=3.: return 3
	if ratio>=2.: return 2
	if ratio>=1.5: return 1
	return 0


static func finish_style(kind: String,critical: bool,tier: int) -> String:
	if tier>=4: return "vapor"
	if tier>=3: return "crit"
	if critical and kind in ["bullet","melee"]: return "crit"
	return kind


static func stop_ms(critical: bool,heavy: bool,elite_kill: bool,boss_kill: bool) -> int:
	if boss_kill: return 150
	if elite_kill: return 60
	if heavy: return 35
	return 20 if critical else 0


static func hue(kind: String,rider: String,critical: bool) -> Color:
	if critical: return NEON
	if kind in ["bullet","melee"]:
		match rider:
			"photographer": return Color("ffd27b")
			"volt": return Color("bcff3c")
			"swarm": return Color("54afff")
			"hotwire": return Color("ff4533")
			"highscore": return Color("c984ff")
	return PALETTE.get(kind,NEON)
