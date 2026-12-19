extends RefCounted
## Only the live city director starts a session. The locker, workshop,
## training dummies and rival copies must never advance the player's goals.
var active := false
var hero := ""
var run_id := -1
var round_id := -1
var quick := 0.
var hot := 0.
var dash_kills := 0
var objects := 0
var infections := {}
var untouched := true
var pistol_only := true
var pistol_hit := false
var hp_loss := false
var damage_remainder := 0.
var starting_xp := 0

func begin():
	if run_id!=Run.set_run or hero!=Run.character:
		hero = Run.character
		run_id = Run.set_run
		round_id = -1
		dash_kills = 0
		objects = 0
		damage_remainder = 0.
		starting_xp = Run.mastery.points.get(hero,0)
		Run.mastery.add(hero,"runs")
	if round_id!=Run.round_num:
		round_id = Run.round_num
		infections.clear()
	active = true
	quick = 0.
	hot = 0.
	untouched = true
	hp_loss = false
	pistol_only = true
	pistol_hit = false

func step(dt: float,heat: int):
	if not active: return
	if quick>0.: quick -= dt
	if hero=="hotwire" and hot<15.:
		var prev := floori(hot)
		hot = minf(15.,hot+dt) if heat>=10 else 0.
		if floori(hot)>prev: record(0,floori(hot))

func record(index: int,amount: int):
	if active: Run.mastery.challenge(hero,index,amount,true)

func progress(rider: String,index: int):
	if active and hero==rider: Run.mastery.challenge(hero,index,1)

func terrain():
	if active and hero=="hotwire":
		objects += 1
		record(2,objects)

func infected(n):
	if active and hero=="swarm" and infections.size()<20:
		infections[n.get_instance_id()] = true
		record(1,infections.size())

func dealt(amount: float,info: Dictionary):
	if not active: return
	damage_remainder += amount
	var whole := int(damage_remainder)
	if whole>0:
		Run.mastery.add(hero,"damage",whole)
		damage_remainder -= whole
	if info.get("crit",false):
		Run.mastery.add(hero,"crits")
		progress("photographer",1)

func boss_damage(info: Dictionary):
	if not active or hero!="protagonist": return
	if info.get("weapon","")=="pistol": pistol_hit = true
	elif info.get("player",false) or info.has("controlled_by"): pistol_only = false

func killed(foe,info: Dictionary,p):
	if not active: return
	if info.get("controlled_by")=="neural_hijack": progress("swarm",2)
	if not info.get("player",false) and not info.has("controlled_by"): return
	Run.mastery.add(hero,"kills")
	match hero:
		"protagonist":
			if quick>0.: progress(hero,0)
		"volt":
			if info.get("dash",false) or info.get("kind","") in ["perfect_step","dash_trail","flow_slash"] or info.get("source","")=="phase_dash":
				dash_kills += 1
				record(2,dash_kills)
		"swarm":
			if p.trio.pollen.has(foe): progress(hero,0)
		"hotwire":
			if info.get("kind")=="collision" or info.get("chip_set")==2: progress(hero,1)
		"highscore":
			if info.get("ricocheted",false): progress(hero,2)

func boss(id: String):
	if not active: return
	Run.mastery.add(hero,"bosses")
	if id=="architect":
		Run.mastery.add(hero,"architect")
		if Run.mastery.stat(hero,"architect")==1: Run.mastery.milestone(hero,2)
	if pistol_hit and pistol_only: progress("protagonist",2)
	if not hp_loss: progress("photographer",2)
	if Run.extra_life_used: progress("highscore",1)

func clear_round(won: bool):
	if not active: return
	if untouched: progress("volt",1)
	Run.mastery.add(hero,"rounds")
	if Run.round_num>Run.mastery.stat(hero,"best"):
		Run.mastery.add(hero,"best",Run.round_num-Run.mastery.stat(hero,"best"))
	if won:
		Run.mastery.add(hero,"wins")
		if Run.mastery.stat(hero,"wins")==1: Run.mastery.milestone(hero,0)
	active = false
