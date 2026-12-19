extends RefCounted
## The pair (slot, reward) is stable across save versions. Older outfits,
## trails and auras are kept as bonus unlocks at their original ranks.
signal changed(hero: String)
signal unlocked(hero: String, message: String)
const XP := [0,60,180,360,600,900,1300,1800,2400,3100,4000,
	5000,6100,7300,8600,10000,11500,13100,14800,16600,18500,
	20500,22600,24800,27100,29500,32000,34600,37300,40100,43000]
const KILL := 5
const WAVE := 25
const RIVAL := 50
const DISTRICT := 75
const BOSS := 150
const BONUS := 300
const MAX_RANK := 30
enum Slot { OUTFIT, TRAIL, AURA, WEAPON, SHOT, CARD, PORTRAIT, FINISH, POINTER, CRIT, NUMBER, VICTORY, ENTRY, TITLE, PLATE, AUG1, AUG2, AUG3, AUG4, AUG5 }
const SLOTS := ["OUTFIT","DASH TRAIL","AURA","WEAPON","PROJECTILES","CALLING CARD","PORTRAIT","KILL EFFECT","CURSOR","CRITICAL HIT","DAMAGE NUMBERS","VICTORY","ENTRANCE","TITLE","NAMEPLATE","AUGMENT I","AUGMENT II","AUGMENT III","AUGMENT IV","AUGMENT V"]
const TRACKS := [[0,2,5,8,10,15,25,30,35,36,37,53],[0,1,4,7,18,32,49],[0,3,6,9,14,28,33,48],
	[0,5,13,20,29,31],[0,6],[0,1,46,50],[0,7,24],[0,9,51],[0,11,52],[0,17],[0,23,37],[0,21],[0,27],[0,30,37,38,39,40,41,42,43,44,45,55],[0,34,47,54],
	[0,12],[0,16],[0,19],[0,22],[0,26]]
const DEFAULTS := ["Streetwear","Neon pink","None"]
const RANK_SLOT := [0,5,0,2,1,3,4,6,0,7,0,8,15,3,2,0,16,9,1,17,3,11,18,10,6,0,19,12,2,3,0,3,1,2,14,0,0,0]
const NAMES := ["","Calling Card","Midnight","Satellites","Solar Flare","Chrome","Tracer","Portrait","Sunset","Final Cut","Headliner",
	"Target Lock","I","Hologram","Orbit","After Hours","II","Break Point","Light Speed","III","Gold Standard",
	"Victory Lap","IV","Score Type","Live Portrait","Nightfall","V","Arrival","Constellation","Live Circuit","Ultimate",
	"Trophy","Slipstream","Halo","Marquee","Champion","Corrupted","Neon Legend"]
const SIGNATURE := {"protagonist":"Royal Flush","photographer":"Golden Hour","volt":"Jade Emperor","swarm":"Queen Bee","hotwire":"Meltdown","highscore":"Perfect Game"}
const MOTIF := {"protagonist":"Ace","photographer":"Solar","volt":"Jade","swarm":"Hive","hotwire":"Reactor","highscore":"Arcade"}
const TITLES := {"protagonist":"The Dealer","photographer":"The Visionary","volt":"The Last Blade","swarm":"The Sovereign","hotwire":"The Forgemaster","highscore":"The Record Holder"}
const GOLD := {"protagonist":"ffcf57","photographer":"ffdf94","volt":"55ffad","swarm":"ffbb32","hotwire":"ff6129","highscore":"e094ff"}
const Augments = preload("res://scripts/run/augment_db.gd")
const CAST_NAMES := {
	"protagonist":["Royal Shuffle","High Stakes","House of Mirrors","Full House","Second Deal"],
	"photographer":["Shattered Negatives","Crosshair","Split Exposure","Aperture","Double Take"],
	"volt":["Jade Dragon","Ghost Step","Spirit Procession","Final Stroke","Eclipse"],
	"swarm":["Fireflies","Puppet Strings","Phantom Hive","Gathering Pollen","Iridescence"],
	"hotwire":["Magma Fault","Reactor Core","Shock Rings","Rising Sparks","Containment"],
	"highscore":["Speed Lines","Pinball Fever","Rainbow Road","Replay","Continue?"]}
const GOALS := {
	"protagonist":[["Quick Draw","Get kills within 2s of switching weapons.",100],["Double Tap","Trigger Hot Swap.",250],["Dead Man's Hand","Defeat a boss using only the pistol.",1]],
	"photographer":[["Picture Perfect","Freeze five enemies with one Freeze Frame.",5],["Headshot","Land critical hits.",500],["Long Exposure","Defeat a boss without taking damage.",1]],
	"volt":[["Untouchable","Dodge projectiles with Perfect Step.",100],["Ghost Walker","Clear a round without getting hit.",1],["Blade Runner","Get dash kills in a single run.",25]],
	"swarm":[["Hive Mind","Eliminate marked enemies.",500],["Patient Zero","Infect distinct enemies in one round.",20],["Puppet Master","Get kills through Neural Hijack.",50]],
	"hotwire":[["Overheated","Hold maximum Overclock for 15s straight.",15],["Wrecking Ball","Eliminate enemies with collision damage.",100],["Demolition Crew","Destroy terrain objects in one run.",50]],
	"highscore":[["Combo King","Build a 50-kill combo.",50],["Insert Coin","Defeat a boss after using Extra Life.",1],["Pinball Wizard","Get kills with ricocheting projectiles.",100]]
}
const PRESTIGE := ["Complete round 50","Finish all three challenges","Defeat the Architect"]
const STATS := ["runs","wins","kills","bosses","rivals","districts","rounds","damage","crits","casts","best","c0","c1","c2","architect"]
var points := {}
var equipped := {}
var history := {}
var path := ""
var dirty := false
var save_error := false
var legend := false
var preview := false
var session = preload("res://scripts/run/mastery_session.gd").new()

func rank(hero: String) -> int:
	return XP.bsearch(int(points.get(hero,0)),false)-1

func title(hero: String, slot: int, id: int) -> String:
	if id>=46: return Run.archives.GOALS[id-46][2]
	if id>=38: return Run.training.CHALLENGES[id-38][4]
	if id==0: return DEFAULTS[slot] if slot<3 else "Standard"
	if id==37: return "Neon Legend"
	if id==30: return TITLES[hero] if slot==Slot.TITLE else SIGNATURE[hero]
	if id==10: return SIGNATURE[hero]+" Classic"
	if slot==Slot.TRAIL and id in [1,7]: return "Calling Card" if id==1 else "Prism"
	if slot==Slot.OUTFIT and id==5: return "Icebreaker"
	if slot==Slot.AURA and id in [6,9]: return "Equalizer" if id==6 else "Crown"
	if slot>=Slot.AUG1: return CAST_NAMES[hero][slot-Slot.AUG1]
	if id in [2,3,4,8]: return NAMES[id]
	if id==36: return "Corrupted "+Run.CHARACTERS[hero].name
	return MOTIF[hero]+" "+NAMES[id]

func hue(hero: String, id: int) -> Color:
	if id>=46: return Color("ffcd5d") if id in [47,53,55] else Color("70faff")
	if id>=38: return Color.from_hsv(float(id-38)/8.,.63,1.)
	if id==0: return Color("b3b1c9")
	if id==36: return Color("ff3465")
	if id in [20,25,28,29,30,34,35]: return Color(GOLD[hero])
	if id>=31: return Color("66ffe2")
	if id in [2,13,15,18,24]: return Color("d6a1ff")
	return Run.CHARACTERS[hero].accent

func worn(hero: String, slot: int) -> int:
	if not equipped.has(hero) or slot<0 or slot>=equipped[hero].size(): return 0
	return equipped[hero][slot]

func stat(hero: String, key: String) -> int:
	return history[hero].get(key,0) if history.has(hero) else 0

func add(hero: String, key: String, value := 1):
	if not history.has(hero): history[hero] = {}
	history[hero][key] = maxi(0,stat(hero,key)+value)
	dirty = true

func feat(hero: String, index: int) -> bool:
	if index==0: return stat(hero,"wins")>0
	if index==2: return stat(hero,"architect")>0
	for i in 3:
		if stat(hero,"c"+str(i))<GOALS[hero][i][2]: return false
	return true

func complete(hero: String) -> bool:
	return rank(hero)==MAX_RANK and feat(hero,0) and feat(hero,1) and feat(hero,2)

func refresh_legend():
	var previous := legend
	legend = true
	for h in SIGNATURE:
		if not complete(h):
			legend = false
			return
	if not previous: unlocked.emit(Run.character,"NEON LEGEND")

func milestone(hero: String,index: int):
	if rank(hero)==MAX_RANK:
		var id := 34+index
		unlocked.emit(hero,"PRESTIGE "+["I","II","III"][index]+"   /   "+title(hero,RANK_SLOT[id],id).to_upper())
		refresh_legend()

func owns(hero: String, id: int) -> bool:
	if id<0 or id>55 or not SIGNATURE.has(hero): return false
	if preview: return true
	if id>=46: return id-46 in Run.archives.awards
	if id>=38: return id-38 in Run.training.awards
	if id<=30: return rank(hero)>=id
	if id<=33: return stat(hero,"c"+str(id-31))>=GOALS[hero][id-31][2]
	if id<=36: return rank(hero)==MAX_RANK and feat(hero,id-34)
	return legend

func earn(hero: String, amount: int) -> bool:
	if amount<=0 or hero not in SIGNATURE or rank(hero)==MAX_RANK: return false
	var old := rank(hero)
	points[hero] = mini(XP.back(),points.get(hero,0)+amount)
	dirty = true
	if rank(hero)==old: return false
	if rank(hero)==MAX_RANK:
		for i in 3:
			if feat(hero,i): milestone(hero,i)
		refresh_legend()
	save()
	return true

func challenge(hero: String,index: int,value: int,record := false):
	if value<=0 or owns(hero,31+index): return
	var key := "c"+str(index)
	var prior := stat(hero,key)
	var goal: Array = GOALS[hero][index]
	var progress := mini(goal[2],value if record else prior+value)
	if progress<=prior: return
	add(hero,key,progress-prior)
	if progress==goal[2]:
		var was_max := rank(hero)==MAX_RANK
		var promoted := earn(hero,BONUS)
		if was_max and feat(hero,1): milestone(hero,1)
		save()
		unlocked.emit(hero,goal[0].to_upper()+"   +300 XP" if not was_max else goal[0].to_upper()+"   /   COMPLETE")
		if promoted:
			var level := rank(hero)
			unlocked.emit(hero,"MASTERY %02d  /  %s"%[level,title(hero,RANK_SLOT[level],level).to_upper()])

func equip(hero: String, slot: int, id: int) -> bool:
	if slot<0 or slot>=TRACKS.size() or id not in TRACKS[slot] or not owns(hero,id): return false
	if not equipped.has(hero): equipped[hero] = []
	while equipped[hero].size()<TRACKS.size(): equipped[hero].append(0)
	equipped[hero][slot] = id
	dirty = true
	save()
	changed.emit(hero)
	return true

func restore(file: String,ghost_riders := []):
	path = file
	var cfg := ConfigFile.new()
	var status := cfg.load(path)
	if status!=OK and status!=ERR_FILE_NOT_FOUND:
		save_error = true
		path = ""
		push_warning("Cannot read mastery profile. Original file preserved.")
		return
	points.clear()
	equipped.clear()
	history.clear()
	save_error = false
	dirty = false
	for hero in SIGNATURE:
		var xp = cfg.get_value(hero,"xp",0)
		points[hero] = clampi(xp,0,XP.back()) if xp is int else 0
		var stats = cfg.get_value(hero,"stats",{})
		history[hero] = {}
		if stats is Dictionary:
			for key in STATS:
				if stats.get(key) is int: history[hero][key] = maxi(0,stats[key])
		# Ghostline is the one rider-specific boss clear recorded by the old journal.
		if hero in ghost_riders and stat(hero,"architect")==0:
			add(hero,"architect")
	legend = true # Loading an existing profile should not announce a new unlock.
	refresh_legend()
	for hero in SIGNATURE:
		var items = cfg.get_value(hero,"look",[])
		equipped[hero] = []
		for slot in TRACKS.size():
			var id = items[slot] if items is Array and slot<items.size() else 0
			equipped[hero].append(id if id is int and id in TRACKS[slot] and owns(hero,id) else 0)

func save():
	if not dirty or path.is_empty(): return
	var cfg := ConfigFile.new()
	for hero in SIGNATURE:
		cfg.set_value(hero,"xp",points.get(hero,0))
		cfg.set_value(hero,"look",equipped.get(hero,[]))
		cfg.set_value(hero,"stats",history.get(hero,{}))
	save_error = cfg.save(path)!=OK
	dirty = save_error
	if save_error: push_warning("Could not save character mastery")

func style(mat: ShaderMaterial, hero: String, id: int):
	mat.set_shader_parameter("outfit",id)
	mat.set_shader_parameter("signature",Run.CHARACTERS[hero].accent)
	mat.set_shader_parameter("regalia",Color(GOLD[hero]))
	mat.set_shader_parameter("ghostline",hero in Run.ghost_riders and hero not in Run.ghost_off)

func trail(hero: String, id: int, t: float) -> Color:
	match id:
		49: return Color.from_hsv(fposmod(t*4.25,1.),.98,1.,.94)
		18: return Color(Run.CHARACTERS[hero].accent.lerp(Color.WHITE,.5+.5*sin(t*27.)),.87)
		32: return Color(Color(GOLD[hero]).lerp(Color("883fff"),.5+.5*sin(t*18.)),.84)
		1: return Color(Run.CHARACTERS[hero].accent,.72)
		4: return Color("ff5621").lerp(Color("fff470"),.5+.5*sin(t*30.))*Color(1,1,1,.75)
		7: return Color.from_hsv(fposmod(t*1.7,1.),.86,1.,.76)
	return Color(1.,.45,.8,.55)
