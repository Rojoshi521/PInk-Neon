extends RefCounted
## Persistent sim presets, course records and cosmetic awards. The active loadout
## and both progression profiles are replaced only for the lifetime of a visit.
enum Area { RANGE, CHIPS, ENEMIES, COURSE, BOSSES, TERRAIN, RIDER, CUSTOM, TRIALS }
const AREAS := ["Firing Range","Microchip Lab","Enemy Simulator","Movement Course","Boss Chamber","Terrain Lab","Character Lab","Custom Arena","Challenges"]
const LEVELS := ["Beginner","Advanced","Expert"]
const CHALLENGES := [
	["Sharpshooter","Land 20 consecutive critical weapon hits.",20,0,"Crosshair"],
	["Untouchable","Survive 60 seconds without being hit.",60,2,"Ghost Protocol"],
	["Speed Demon","Finish the expert course in under 45 seconds.",45,3,"Afterburner"],
	["Chain Reaction","Defeat 20 targets with one environmental chain.",20,5,"Catalyst"],
	["Overdrive","Reach S+ Neon Flow in under 10 seconds.",10,3,"Velocity"],
	["One Man Army","Defeat 100 enemies in 60 seconds.",100,2,"Centurion"],
	["Boss Slayer","Defeat a boss without being hit.",1,4,"Giant Killer"],
	["Perfect Execution","Defeat all six corrupted rivals in a row.",6,2,"Last Rider"]]
const ASSISTS := ["god","ammo","energy","cooldowns","dashes","freeze","slow"]
const TOOLS := ["water","oil","ice","shock","gravity","belt","slime","heat","flux","clinic","garden","vent","rail","steam","glass"]
const FLOORS := ["Water","Oil","Ice","Electric floor","Gravity well","Conveyor","Slime","Heated metal","Flux field","Healing station","Regen garden","Launch vent","Grind rail","Steam","Glass"]
const HUES := ["pink","red","blue","orange","purple","green"]
const FLAGS := ["God mode","Infinite ammo","Infinite energy","Instant cooldowns","Infinite dashes","Freeze enemies","Half speed"]
const DEFAULTS := {"area":0,"trial":-1,"hp":0,"armor":0,"shield":0,"motion":0,"resist":0,"regen":true,
	"distance":310,"dummies":1,"enemy":"h1","count":6,"level":1,"elite":0,"behavior":2,"incoming":100,
	"loop":false,"rival":"","boss":"","second":"","attack":"","phase":100,"cells":1,"event":"","mutation":"",
	"light":"","seed":4545,"course":0,"ghost":true,"placements":{},"tool":"water","brush":0,"axis":0,
	"god":false,"ammo":false,"energy":false,"cooldowns":false,"dashes":false,"freeze":false,"slow":false}
var path := ""
var save_error := false
var awards := []
var seen := []
var records := {}
var ghosts := {}
var builds := {}
var scenarios := {}
var last_run := {}
var active := false
var switching := false
var original := {}
var cfg := {}
var kit := {}
var room
var shots := 0
var connected := {}
var history := {}
var trial_backup := {}

func restore(file: String):
	path = file
	var data := ConfigFile.new()
	var err := data.load(file)
	if err==ERR_FILE_NOT_FOUND: return
	if err!=OK:
		path = ""
		save_error = true
		return
	for key in ["awards","seen","records","ghosts","builds","scenarios","last_run","history"]:
		var value = data.get_value("facility",key,null) if data.has_section_key("facility",key) else null
		if typeof(value)==typeof(get(key)): set(key,value)

func save():
	if path.is_empty(): return
	var data := ConfigFile.new()
	for key in ["awards","seen","records","ghosts","builds","scenarios","last_run","history"]:
		data.set_value("facility",key,get(key))
	save_error = data.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK
	if save_error: push_warning("Unable to save training records")

func encounter(id: String):
	if active or id in seen: return
	seen.append(id)
	save()

func remember_run():
	if active or not Run.loadout_done: return
	last_run = capture()
	save()

func starter(hero: String) -> Dictionary:
	return {"hero":hero,"augments":Run.AugDB.BY_RIDER[hero].slice(0,4),"equipment":Run.EqDB.STARTERS[hero][0],
		"gear":1,"chips":[],"gold":[],"upgrades":{},"capacitors":[],"prestige":"","transcend":false,
		"skills":Run.skills.learned.get(hero,[]).duplicate(),"look":Run.mastery.equipped.get(hero,[]).duplicate(),"tiers":{}}

func capture() -> Dictionary:
	var b := starter(Run.character)
	b.focus = Run.chip_focus
	b.augments = Run.augments.duplicate()
	b.equipment = Run.equipment
	b.gear = Run.equipment_level
	b.chips = Run.chips.duplicate()
	b.gold = Run.gold.duplicate()
	b.capacitors = Run.capacitor_slots.duplicate()
	b.upgrades = Run.upgraded_augments.duplicate()
	b.prestige = Run.prestige
	b.transcend = Run.transcendent
	if active: b.tiers = kit.tiers.duplicate()
	return b

func enter(hero: String):
	if active: return
	cfg = DEFAULTS.duplicate(true)
	kit = starter(hero)
	trial_backup.clear()
	original.clear()
	for prop in Run.get_property_list():
		if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or prop.name=="training": continue
		var value = Run.get(prop.name)
		original[prop.name] = value.duplicate(true) if value is Array or value is Dictionary else value
	active = true
	Run.skills = Run.skills.get_script().new()
	Run.mastery = Run.mastery.get_script().new()
	Run.mastery.preview = true
	Run.mastery.points = original.mastery.points.duplicate(true)
	Run.mastery.history = original.mastery.history.duplicate(true)
	Run.mastery.equipped = original.mastery.equipped.duplicate(true)

func prepare(host):
	room = host
	switching = false
	shots = 0
	connected.clear()
	var hero: String = kit.hero
	Run.skills.earned[hero] = 27
	Run.skills.learned[hero] = kit.skills.duplicate()
	Run.new_run(hero,kit.get("focus",""))
	Run._skill_mods = Run.skills.modifiers(hero,Run.CHARACTERS[hero].passives)
	Run.round_num = cfg.level
	# Live stats scale with elapsed combat, not round index. Approximate one minute per round.
	Run.combat_seconds = float(cfg.level-1)*60.
	Run.augments = kit.augments.duplicate()
	Run.equipment = kit.equipment
	Run.equipment_level = kit.gear
	Run.upgraded_augments = kit.upgrades.duplicate()
	Run.prestige = kit.prestige
	Run.gold = kit.gold.duplicate()
	for id in kit.chips:
		if not Run.ChipDB.get_chip(id).is_empty():
			var i := Run.capacitor_slots.size()
			Run._install(id,kit.capacitors[i] if i<kit.capacitors.size() else 0)
	Run.mastery.equipped[hero] = kit.look.duplicate()
	Run.loadout_done = true
	Run._rebuild()

func leave():
	room = null
	Engine.time_scale = 1.
	if switching: return
	active = false
	# Restore backing data after the temporary player and its signal handlers leave.
	for key in ["skills","mastery","character","loadout_done","augments","equipment"]:
		Run.set(key,original[key])
	for key in original:
		if key not in ["skills","mastery","character","loadout_done","augments","equipment"]:
			Run.set(key,original[key])
	original.clear()

func eligible_boss(id: String) -> bool:
	return id!="" and (id in seen or (id=="architect" and not Run.ghost_riders.is_empty()))

func start_trial(i: int,chosen := ""):
	if i==6 and not eligible_boss(chosen): return
	if cfg.trial<0:
		trial_backup = {"cfg":cfg.duplicate(true),"kit":kit.duplicate(true)}
	cfg = DEFAULTS.duplicate(true)
	cfg.area = CHALLENGES[i][3]
	cfg.trial = i
	# Trials keep the player's build but use fixed, unassisted encounters.
	match i:
		0:
			cfg.dummies = 3
			cfg.distance = 520
		1:
			cfg.count = 14
			cfg.loop = true
			cfg.level = 8
		2: cfg.course = 2
		3:
			cfg.count = 24
			cfg.behavior = 0
		4: cfg.course = 2
		5:
			cfg.count = 25
			cfg.loop = true
		6: cfg.boss = chosen
		7:
			cfg.count = 0
			cfg.rival = Run.CHARACTERS.keys()[0]

func stop_trial():
	if not trial_backup: return
	cfg = trial_backup.cfg
	kit = trial_backup.kit
	trial_backup = {}

func award(index: int):
	if index<0 or index>=CHALLENGES.size() or index in awards: return
	awards.append(index)
	save()

func add_shot(info: Dictionary):
	shots += 1
	info.practice_id = shots

func contact(info: Dictionary):
	if info.has("practice_id") and not connected.has(info.practice_id):
		connected[info.practice_id] = true
		if room: room.shot_landed(info.get("crit",false),info.practice_id)

func accuracy() -> float:
	return 100.*connected.size()/maxi(1,shots)

func assisted() -> bool:
	return ASSISTS.any(func(k):return cfg[k]) or cfg.incoming!=100
