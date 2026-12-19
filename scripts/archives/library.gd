extends RefCounted
## The index contains summaries and lifetime totals. Only the selected runs
## are read in full. No scene objects or resources are ever serialized.
const Session = preload("res://scripts/archives/session.gd")
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
const Mutations = preload("res://scripts/map/mutations.gd")
const Diff = preload("res://scripts/run/difficulty.gd")
const LIMIT := 100
const FIRST := 46
const GOALS := [
	["City Survivor","Finish 100 runs","After Hours","Animated calling card",5],
	["Millionaire","Collect 1,000,000 Scrap","Gold Standard","Golden nameplate",14],
	["Untouchable","Defeat every regular boss without being hit","Hologram","Holographic aura",2],
	["Speed Freak","Win in under 35 minutes","Spectrum","Rainbow dash trail",1],
	["City Planner","Discover every cell combination","City Lights","Skyline calling card",5],
	["Exterminator","Eliminate 100,000 enemies","Eradicator","Animated kill effect",7],
	["Circuit Breaker","Activate every complete microchip set","Circuit","Circuit cursor",8],
	["Neon Immortal","Win with all six riders","Immortal","Six rider outfits",0],
	["Master Architect","Discover all mutations and their links","Signal Loss","Glitch nameplate",14],
	["Living Legend","Earn the other nine archive achievements","Living Legend","Animated title",13]]
const RECORDS := {"fastest":"Fastest victory","damage":"Highest damage","kills":"Most kills","biggest":"Largest hit",
	"combo":"Longest Flow combo","overdrive":"Longest Overdrive","chain":"Largest chain","scrap":"Most Scrap",
	"sets":"Most full sets","combos":"Cell combinations","streak":"Flawless rounds","boss_time":"Fastest boss",
	"peak":"Peak DPS","round":"Highest round","bosses":"Most bosses"}
const LOW := ["fastest","boss_time"]
const COUNTS := ["kills","damage","shots","connected","crits","hits","taken","healing","shields","prevented","scrap","bosses","seconds"]
var entries := []
var riders := {}
var enemies := {}
var records := {}
var awards := []
var discovered := {"sets":{},"combos":{},"mutations":{},"links":{},"bosses":{},"wins":{}}
var lifetime := {"runs":0,"finished":0,"scrap":0,"kills":0}
var path := ""
var error := ""
var pending := {}
var serial := 0
var live
var last_awards := []
var last_records := []

static func clock(seconds: float) -> String:
	var s := maxi(0,int(seconds))
	return "%02d:%02d"%[s/60,s%60] if s<3600 else "%d:%02d:%02d"%[s/3600,(s/60)%60,s%60]

static func number(n: float) -> String:
	var s := str(roundi(n))
	var i := s.length()-3
	while i>0:
		s = s.insert(i,",")
		i -= 3
	return s

static func value(key: String,n: float) -> String:
	if key=="fastest" or key=="seconds": return clock(n)
	if key in ["boss_time","overdrive"]: return "%.2f s"%n
	if key in ["peak","biggest","dps"]: return "%.1f"%n
	return number(n)

func _read(file: String) -> Dictionary:
	var f := FileAccess.open(file,FileAccess.READ)
	if not f: return {}
	var data = f.get_var(false)
	f.close()
	return data if data is Dictionary else {}

func _write(file: String,data: Dictionary) -> bool:
	var f := FileAccess.open(file+".tmp",FileAccess.WRITE)
	if not f: return false
	f.store_var(data,false)
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(file+".tmp",file)==OK

func restore(folder: String):
	path = folder
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		path = ""
		error = "Archive folder unavailable. New runs are in memory only."
		return
	if not FileAccess.file_exists(path+"/index.dat"): return
	var state := _read(path+"/index.dat")
	if state.get("version")!=1:
		path = ""
		error = "Archive index unreadable. Original files preserved."
		return
	for key in ["entries","riders","enemies","records","awards","discovered","lifetime","serial"]:
		if typeof(state.get(key))==typeof(get(key)): set(key,state[key])

func _file(id: int) -> String:
	return path+"/run_%d.dat"%id

func fetch(id: int) -> Dictionary:
	if pending.has(id): return pending[id]
	if path.is_empty(): return {}
	var row := _read(_file(id))
	if row.get("id")!=id or not row.has("build"):
		error = "Run details unavailable. The summary is still saved."
		return {}
	return row

func save() -> bool:
	if not path: return false
	var state := {"version":1}
	for key in ["entries","riders","enemies","records","awards","discovered","lifetime","serial"]:
		state[key] = get(key)
	for id in pending.keys():
		if not _write(_file(id),pending[id]):
			error = "Could not save run details. Close and reopen Archives to retry."
			return false
		pending.erase(id)
	if not _write(path+"/index.dat",state):
		error = "Could not save archive index. Changes remain in memory."
		return false
	error = ""
	return true

func favorite(id: int):
	for entry in entries:
		if entry.id==id:
			entry.star = not entry.star
			_trim()
			return

func rename_build(id: int,new_name: String):
	var title := new_name.strip_edges().left(32)
	for entry in entries:
		if entry.id==id:
			entry.title = title
			save()
			return

func _trim():
	# Always keep the most recent 100, plus older favorites.
	var removed := []
	for i in range(entries.size()-1,LIMIT-1,-1):
		if entries[i].star: continue
		var id: int = entries[i].id
		pending.erase(id)
		removed.append(id)
		entries.remove_at(i)
	if save():
		for id in removed:
			if FileAccess.file_exists(_file(id)): DirAccess.remove_absolute(_file(id))

func begin(d):
	if Run.training.active or live or not Run.loadout_done: return
	last_awards.clear()
	last_records.clear()
	live = Session.new()
	live.start(d,self)

func finish(d,outcome: String):
	if not live or Run.training.active or live.director!=d: return
	var session = live
	live = null
	var row: Dictionary = session.snapshot(outcome)
	session.detach()
	commit(row)

func commit(row: Dictionary):
	serial += 1
	row.id = serial
	var entry := {"id":serial,"star":false,"title":""}
	for key in ["hero","outcome","stamp","round","seconds","damage","kills","cause","bosses","flow","scrap","dps","peak","taken","healing","sets","accuracy","combos"]:
		entry[key] = row[key]
	entries.push_front(entry)
	pending[serial] = row
	lifetime.runs += 1
	lifetime.finished += int(row.outcome!="Abandoned")
	lifetime.kills += row.kills
	lifetime.scrap += row.scrap
	if row.outcome=="Won": discovered.wins[row.hero] = true
	for group in row.discovered: discovered[group].merge(row.discovered[group])
	_merge_rider(row)
	for key in row.foes:
		var f: Dictionary = row.foes[key]
		if not enemies.has(key):
			enemies[key] = f.duplicate(true)
			continue
		var old: Dictionary = enemies[key]
		for stat in ["seen","kills","deaths","damage","time","flawless"]: old[stat] += f[stat]
		if f.best>0 and (old.best==0 or f.best<old.best): old.best = f.best
	last_records.clear()
	for key in RECORDS:
		if row[key]>0 and beats(key,row[key]):
			records[key] = {"value":row[key],"hero":row.hero,"id":serial,"stamp":row.stamp}
			last_records.append(key)
	last_awards.clear()
	for i in GOALS.size():
		var goal := progress(i)
		if i not in awards and goal.x>=goal.y:
			awards.append(i)
			last_awards.append(i)
			Run.mastery.unlocked.emit(row.hero,GOALS[i][0].to_upper()+"   /   "+GOALS[i][2].to_upper())
	_trim()

func beats(key: String,n: float) -> bool:
	if not records.has(key): return true
	return n<records[key].value if key in LOW else n>records[key].value

func _merge_rider(row: Dictionary):
	if not riders.has(row.hero):
		riders[row.hero] = {"runs":0,"wins":0,"round":0,"best":0.,"best_id":0,"weapons":{},"augments":{},"causes":{}}
	var h: Dictionary = riders[row.hero]
	h.runs += 1
	h.wins += int(row.outcome=="Won")
	h.round = maxi(h.round,row.round)
	for stat in COUNTS: h[stat] = h.get(stat,0)+row[stat]
	if row.damage>=h.best:
		h.best = row.damage
		h.best_id = row.id
	if row.outcome=="Lost": h.causes[row.cause] = h.causes.get(row.cause,0)+1
	for key in row.weapons: h.weapons[key] = h.weapons.get(key,0)+row.weapons[key]
	for id in row.build.augments:
		if not id: continue
		if not h.augments.has(id): h.augments[id] = [0,0]
		h.augments[id][0] += 1
		h.augments[id][1] += int(row.outcome=="Won")

func progress(i: int) -> Vector2i:
	match i:
		0: return Vector2i(lifetime.finished,100)
		1: return Vector2i(lifetime.scrap,1000000)
		2: return Vector2i(discovered.bosses.size(),Diff.BOSS_POOL.size())
		3: return Vector2i(int(records.has("fastest") and records.fastest.value<2100.),1)
		4: return Vector2i(discovered.combos.size(),Bonuses.PAIRS.size()+Bonuses.TRIOS.size())
		5: return Vector2i(lifetime.kills,100000)
		6: return Vector2i(discovered.sets.size(),Run.Sets.ALL.size())
		7: return Vector2i(discovered.wins.size(),Run.CHARACTERS.size())
		8: return Vector2i(discovered.mutations.size()+discovered.links.size(),Mutations.DATA.size()+Mutations.LINKS.size())
	return Vector2i(awards.size()-int(9 in awards),9)
