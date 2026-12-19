extends RefCounted
## One instance per campaign. Damage, pickups, and Flow use existing gameplay
## events. Only the director's combat clock advances on quiet frames.
const City = preload("res://scripts/archives/city.gd")
var director
var library
var player
var elapsed := 0.
var points := []
var foes := {}
var sources := {}
var weapons := {}
var tagged := {}
var discoveries := {"sets":{},"combos":{},"mutations":{},"links":{},"bosses":{}}
var districts := []
var notified := {}
var values := {"shots":0,"connected":0,"hits":0,"crits":0,"taken":0.,"prevented":0.,"healing":0.,"shields":0.,
	"biggest":0.,"peak":0.,"combo":0,"flow":0,"overdrive":0.,"chain":0,"scrap":0,"sets":0,"combos":0,
	"streak":0,"boss_time":0.,"bosses":0,"kills":0}
var source := ""
var current_combo := 0
var flawless := 0
var round_hits := 0
var round_damage := 0.
var round_time := 0.
var drive_start := -1.
var buckets := PackedFloat64Array()
var rolling := 0.
var bucket := 0
var damage_goal := INF
var peak_goal := INF
var hit_goal := INF
var hit_count := 0
var critical_count := 0
var biggest := 0.
var peak := 0.

func start(d,db):
	director = d
	library = db
	if db.records.has("damage"): damage_goal = db.records.damage.value
	if db.records.has("peak"): peak_goal = db.records.peak.value
	if db.records.has("biggest"): hit_goal = db.records.biggest.value
	player = d._player()
	buckets.resize(10)
	player.damage_source_recorded.connect(_hurt)
	player.shield_absorbed.connect(_soaked)
	player.circuit_breaker_triggered.connect(_blocked)
	player.flow.promoted.connect(_rank)
	player.flow.completed.connect(_move)
	Run.chips_changed.connect(_set_change)
	_set_change()

func detach():
	if is_instance_valid(player):
		player.damage_source_recorded.disconnect(_hurt)
		player.shield_absorbed.disconnect(_soaked)
		player.circuit_breaker_triggered.disconnect(_blocked)
		player.flow.promoted.disconnect(_rank)
		player.flow.completed.disconnect(_move)
	Run.chips_changed.disconnect(_set_change)
	director = null
	player = null
	library = null

func wave():
	_update_point()
	notice("round",Run.round_num)
	round_hits = Run.hits_taken
	round_time = elapsed
	round_damage = Run.damage_total
	points.append({"round":Run.round_num,"damage":0.,"seconds":0.,"cleared":false})

func advance(delta: float):
	elapsed += delta
	if drive_start>=0.:
		if player.flow.drive<=0.:
			_best("overdrive",elapsed-drive_start)
			drive_start = -1.
	if current_combo and player.flow.points==0: current_combo = 0

func _best(key: String,amount):
	if amount<=values[key]: return
	values[key] = amount
	notice(key,amount)

func notice(key: String,amount: float):
	if notified.has(key) or not library.records.has(key) or not library.beats(key,amount): return
	notified[key] = true
	director.archive_notice = library.RECORDS[key].to_upper()
	director.archive_notice_time = 2.8

func _set_change():
	var count := 0
	for id in Run.set_counts:
		if Run.chip_set(id):
			discoveries.sets[id] = true
			count += 1
	_best("sets",count)

func block(piece: Dictionary):
	var m: String = piece.get("mutation","")
	if m: discoveries.mutations[m] = true
	for id in piece.get("mutation_links",{}).values(): discoveries.links[id] = true
	for key in piece.get("unlocks",[]):
		if library.Bonuses.PAIRS.has(key) or library.Bonuses.TRIOS.has(key):
			discoveries.combos[key] = true
			values.combos += 1
	notice("combos",values.combos)

func _update_point():
	if not points: return
	points.back().damage = Run.damage_total-round_damage
	points.back().seconds = elapsed-round_time

func cleared():
	_update_point()
	if not points: return
	points.back().cleared = true
	flawless = flawless+1 if Run.hits_taken==round_hits else 0
	_best("streak",flawless)

func _rank(rank: int):
	values.flow = maxi(values.flow,rank)
	if rank==6: drive_start = elapsed

func _move(_kind: String,accepted: bool):
	if accepted:
		current_combo = current_combo+1 if player.flow.points else 1
		_best("combo",current_combo)

func shot(info: Dictionary):
	values.shots += 1
	info.archive_shot = values.shots
	var label: String = Run.CHARACTERS[Run.character].weapons.get(info.weapon,{}).get("label",info.weapon)
	weapons[label] = weapons.get(label,0)+1

func contact(info: Dictionary):
	if info.has("archive_shot") and not tagged.has(info.archive_shot):
		tagged[info.archive_shot] = true
		values.connected += 1

func dealt(amount: float,info: Dictionary):
	hit_count += 1
	if info.get("crit",false): critical_count += 1
	biggest = maxf(biggest,amount)
	# A fixed, ten-bucket trailing second is independent of hit count.
	var now := int(elapsed*10.)
	if now-bucket>=10:
		rolling = 0.
		buckets.fill(0.)
		bucket = now
	while bucket<now:
		bucket += 1
		rolling -= buckets[bucket%10]
		buckets[bucket%10] = 0.
	rolling += amount
	buckets[bucket%10] += amount
	peak = maxf(peak,rolling)
	if biggest>hit_goal:
		hit_goal = INF
		notice("biggest",biggest)
	if peak>peak_goal:
		peak_goal = INF
		notice("peak",peak)
	if Run.damage_total>damage_goal:
		damage_goal = INF
		notice("damage",Run.damage_total)

func _blocked(amount: float,_who: String):
	values.prevented += amount

func _soaked(amount: float,who: String):
	values.prevented += amount
	_incoming(amount,who)

func _hurt(amount: float,kind: String,who: String):
	if amount<=0.: return
	values.taken += amount
	source = who if who and who!="Unknown" else kind.capitalize()
	_incoming(amount,who)

func _incoming(amount: float,who: String):
	var key: String = sources.get(who,"")
	if key: foes[key].damage += amount

func identify(actor,origin: String):
	# Several guards share one display name. Attribute an actual hit to the
	# instance that inflicted it even if a different variant spawned later.
	if is_instance_valid(actor) and actor.has_meta("archive_key"):
		sources[origin] = actor.get_meta("archive_key")

func encounter(actor):
	if actor.has_meta("archive_key") or actor.has_meta("borrowed"): return
	var key: String = actor.get_meta("roster_id","")
	var title: String = actor.display_name
	var group := "Elite" if actor.is_elite else "Enemy"
	if actor.get("boss_id"):
		key = actor.boss_id
		group = "Boss"
	elif key=="gridlock": group = "Boss"
	elif actor.get("rival") and actor.get("hero"):
		key = "rival/"+actor.hero
		group = "Rival"
	elif not key: key = title
	if key in ["h1","h2","h3","h4"]: title += " "+key.right(1)
	sources[actor.display_name] = key
	actor.set_meta("archive_key",key)
	actor.set_meta("archive_start",elapsed)
	actor.set_meta("archive_hits",Run.hits_taken)
	if not foes.has(key):
		foes[key] = {"name":title,"group":group,"seen":0,"kills":0,"deaths":0,"damage":0.,"time":0.,"flawless":0,"best":0.}
	foes[key].seen += 1

func killed(actor,info: Dictionary):
	if actor.has_meta("archive_down") or actor.has_meta("borrowed"): return
	actor.set_meta("archive_down",true)
	encounter(actor)
	var key: String = actor.get_meta("archive_key")
	var foe: Dictionary = foes[key]
	var duration := maxf(.001,elapsed-actor.get_meta("archive_start"))
	var clean: bool = Run.hits_taken==actor.get_meta("archive_hits")
	foe.kills += 1
	foe.time += duration
	foe.flawless += int(clean)
	if not foe.best or duration<foe.best: foe.best = duration
	values.kills += 1
	notice("kills",values.kills)
	if foe.group=="Boss":
		values.bosses += 1
		notice("bosses",values.bosses)
		if clean and key in library.Diff.BOSS_POOL: discoveries.bosses[key] = true
		if values.boss_time==0 or values.boss_time>duration:
			values.boss_time = duration
			notice("boss_time",duration)
	if info.get("environment",false):
		var chain: Dictionary = info.get("chain",{})
		if chain:
			chain.archive_kills = chain.get("archive_kills",0)+1
			_best("chain",chain.archive_kills)

func snapshot(outcome: String) -> Dictionary:
	_update_point()
	if drive_start>=0.: _best("overdrive",elapsed-drive_start)
	var data := values.duplicate()
	data.hits = hit_count
	data.crits = critical_count
	data.biggest = biggest
	data.peak = peak
	var lost := outcome=="Lost"
	if lost and sources.has(source):
		var f: Dictionary = foes[sources[source]]
		f.deaths += 1
		source = f.name
	var build: Dictionary = Run.training.capture()
	for color in Run.training.HUES: build.tiers[color] = Run.tier(color)
	build.sets = Run.set_counts.duplicate()
	build.focus = Run.chip_focus
	var rows: Array = Run.damage_rows.values().duplicate(true)
	rows.sort_custom(func(a,b):return a.damage>b.damage)
	var duration := maxf(.001,elapsed)
	if outcome=="Won": notice("fastest",duration)
	data.merge({"hero":Run.character,"outcome":outcome,"round":Run.round_num,"stamp":Time.get_datetime_string_from_system(false,true),
		"seconds":duration,"fastest":duration if outcome=="Won" else 0.,"cause":(source if source else "Unknown") if lost else "",
		"damage":Run.damage_total,"dps":Run.damage_total/duration,"accuracy":100.*values.connected/maxi(values.shots,1),
		"rows":rows,"build":build,"foes":foes,"weapons":weapons,"discovered":discoveries,"points":points,
		"history":director.history.duplicate(true),"districts":districts,"seed":director.rng.seed,
		"city":City.capture(director,player,lost)})
	return data
