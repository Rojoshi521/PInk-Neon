extends RefCounted
## The rank that unlocks a reward is also its permanent ID.
signal changed(hero: String)
const XP := [0,60,180,360,600,900,1300,1800,2400,3100,4000]
const KILL := 5
const WAVE := 25
const RIVAL := 50
const DISTRICT := 75
const BOSS := 150
const SLOTS := ["OUTFIT","DASH TRAIL","AURA"]
const TRACKS := [[0,2,5,8,10],[0,1,4,7],[0,3,6,9]]
const DEFAULTS := ["Streetwear","Neon pink","None"]
const NAMES := ["","Calling Card","Midnight","Satellites","Solar Flare","Icebreaker","Equalizer","Prism","Sunset","Crown","Headliner"]
const SIGNATURE := {"protagonist":"Royal Flush","photographer":"Golden Hour","volt":"Jade Emperor","swarm":"Queen Bee","hotwire":"Meltdown","highscore":"Perfect Game"}
const HUES := ["a3a5c4","","b599fc","","ff974e","63edff","55ffe6","f697ff","ff7192","ffd377","ffcf55"]
var points := {}
var equipped := {}
var path := ""
var dirty := false
var save_error := false

func rank(hero: String) -> int:
	return XP.bsearch(int(points.get(hero,0)),false)-1

func title(hero: String, slot: int, id: int) -> String:
	if id==0: return DEFAULTS[slot]
	return SIGNATURE[hero] if id==10 else NAMES[id]

func hue(hero: String, id: int) -> Color:
	return Run.CHARACTERS[hero].accent if HUES[id]=="" else Color(HUES[id])

func worn(hero: String, slot: int) -> int:
	return equipped.get(hero,[0,0,0])[slot]

func earn(hero: String, amount: int) -> bool:
	if amount<=0 or hero not in Run.CHARACTERS or rank(hero)==XP.size()-1: return false
	var old := rank(hero)
	points[hero] = mini(XP.back(),points.get(hero,0)+amount)
	dirty = true
	if rank(hero)==old: return false
	save()
	return true

func equip(hero: String, slot: int, id: int) -> bool:
	if hero not in Run.CHARACTERS or slot<0 or slot>=TRACKS.size() or id not in TRACKS[slot] or rank(hero)<id: return false
	if not equipped.has(hero): equipped[hero] = [0,0,0]
	equipped[hero][slot] = id
	dirty = true
	save()
	changed.emit(hero)
	return true

func restore(file: String):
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
	save_error = false
	dirty = false
	for hero in Run.CHARACTERS:
		var xp = cfg.get_value(hero,"xp",0)
		points[hero] = clampi(xp,0,XP.back()) if xp is int else 0
		var items = cfg.get_value(hero,"look",[])
		equipped[hero] = [0,0,0]
		if items is Array:
			for slot in mini(items.size(),TRACKS.size()):
				var id = items[slot]
				if id is int and id in TRACKS[slot] and id<=rank(hero): equipped[hero][slot] = id

func save():
	if not dirty or path.is_empty(): return
	var cfg := ConfigFile.new()
	for hero in Run.CHARACTERS:
		cfg.set_value(hero,"xp",points.get(hero,0))
		cfg.set_value(hero,"look",equipped.get(hero,[0,0,0]))
	save_error = cfg.save(path)!=OK
	dirty = save_error
	if save_error: push_warning("Could not save character mastery")

func style(mat: ShaderMaterial, hero: String, id: int):
	mat.set_shader_parameter("outfit",id)
	mat.set_shader_parameter("signature",Run.CHARACTERS[hero].accent)
	mat.set_shader_parameter("ghostline",hero in Run.ghost_riders and hero not in Run.ghost_off)

func trail(hero: String, id: int, t: float) -> Color:
	match id:
		1: return Color(Run.CHARACTERS[hero].accent,.72)
		4: return Color("ff5621").lerp(Color("fff470"),.5+.5*sin(t*30.))*Color(1,1,1,.75)
		7: return Color.from_hsv(fposmod(t*1.7,1.),.86,1.,.76)
	return Color(1.,.45,.8,.55)
