extends RefCounted
const TRANSCENDENCE_MULT := 1.25
const REQUIRED_TIER := 2
const POINTS := preload("res://scripts/run/synergies.gd").TIERS[REQUIRED_TIER-1]
## Stable indices are also used for the animated costume layers.
const PATHS := {
	"protagonist":["deadeye","bulletstorm","phantom"],
	"photographer":["oracle","paparazzi","negative"],
	"volt":["shogun","shinobi","dragon"],
	"swarm":["queen","plague","warden"],
	"hotwire":["meltdown","juggernaut","tesla"],
	"highscore":["jackpot","glitch","master"],
}
# Name, specialty, secondary neon, synergy pair, base stat bonuses.
const FORMS := {
	"deadeye":["Deadeye","Precision","ffcf60","red","purple",{"crit":.15,"crit_dmg":.35}],
	"bulletstorm":["Bulletstorm","Sustained fire","fd6842","red","orange",{"fire_rate":.28,"mag":.4}],
	"phantom":["Phantom Trigger","Evasion","61f5ff","orange","pink",{"dash_cd":-.22,"move":.16}],
	"oracle":["Oracle","Long range","79fcfa","purple","red",{"spread":-.3,"crit_dmg":.5}],
	"paparazzi":["Paparazzi","Flash photography","ff6cb9","pink","purple",{"ability_area":.35,"ability_cd":-.15}],
	"negative":["Negative","Darkroom","b98bff","pink","red",{"dmg":.22,"light_res":.3}],
	"shogun":["Shogun","Front line","ffd269","red","green",{"dmg":.24,"armor":12.}],
	"shinobi":["Shinobi","Ambush","cc75ff","orange","pink",{"crit":.16,"dash_cd":-.2}],
	"dragon":["Dragonheart","Regeneration","6fffe3","green","blue",{"max_health":.25,"heal_recv":.35}],
	"queen":["Hive King","Colony growth","ffcf54","red","purple",{"mag":1.,"fire_rate":.15}],
	"plague":["Plague Doctor","Contagion","aeff54","green","purple",{"ability_dmg":.3,"ability_area":.25}],
	"warden":["Warden","Interception","65fff2","blue","green",{"max_shield":.45,"shield_regen":.35}],
	"meltdown":["Meltdown","Overheating","ffb730","red","orange",{"fire_rate":.3,"dmg":.12}],
	"juggernaut":["Juggernaut","Heavy armor","ffdc94","blue","green",{"max_health":.3,"armor":20.}],
	"tesla":["Tesla","High voltage","65e9ff","purple","red",{"ability_dmg":.35,"ability_cd":-.15}],
	"jackpot":["Jackpot","High stakes","ffcb42","red","orange",{"crit":.18,"fire_rate":.18}],
	"glitch":["Glitch","Distortion","34fff6","pink","purple",{"move":.15,"ability_cd":-.2}],
	"master":["Game Master","Arcade control","ff72bf","purple","blue",{"equip_cd":-.25,"ability_area":.35}],
}
const STATS := {"crit":"Crit chance","crit_dmg":"Crit damage","fire_rate":"Attack speed","mag":"Capacity","dash_cd":"Dash cooldown","move":"Move speed","spread":"Base spread","ability_area":"Augment area","ability_cd":"Augment cooldown","light_res":"Light resistance","dmg":"Attack damage","armor":"Armor","max_health":"Max health","heal_recv":"Healing received","ability_dmg":"Augment damage","max_shield":"Max shield","shield_regen":"Shield regen","equip_cd":"Equipment cooldown"}

static func bonus(id: String, stat: String, ascended: bool) -> float:
	return FORMS[id][5][stat] * (TRANSCENDENCE_MULT if ascended else 1.)

static func format_bonus(stat: String, value: float) -> String:
	var amount := value if stat=="armor" else value*100.
	return ("+" if value>0 else "")+String.num(amount,2).trim_suffix(".0")+("" if stat=="armor" else "%")

static func attuned(id: String, build) -> bool:
	var row: Array = FORMS[id]
	return build.tier(row[3]) >= REQUIRED_TIER and build.tier(row[4]) >= REQUIRED_TIER

