extends RefCounted
## Each permanent branch is keyed by its passive, never by a display name.
## Root bonus and description, then two independent stat upgrades.
const BRANCHES := {
	"quickdraw":[5,"Switching weapons grants another 5% damage for 2 seconds.",
		["Fast Hands","reload",.12,"+12% reload speed."],["Hair Trigger","fire_rate",.06,"+6% fire rate."]],
	"encore":[10,"Kills refill an extra 10% of the stowed magazine.",
		["Deep Pockets","mag",.15,"+15% magazine capacity."],["Second Wind","heal_recv",.15,"+15% healing received."]],
	"hot_swap":[10,"Dual-weapon blasts deal 10 more damage.",
		["Deadeye","crit",.04,"+4% critical chance."],["Crossfire","dmg",.06,"+6% weapon damage."]],
	"freeze_frame":[-1,"Freeze Frame recharges 1 second sooner, even with pink chips.",
		["Shutter Speed","reload",.14,"+14% reload speed."],["Tripod","spread",-.15,"15% less weapon spread."]],
	"perfect_focus":[2,"Focused targets gain 2% more critical chance per second. The cap stays at 25%.",
		["Prime Lens","crit_dmg",.12,"+12% critical damage."],["Viewfinder","crit",.04,"+4% critical chance."]],
	"double_exposure":[10,"The echo repeats an additional 10% of the original hit.",
		["Rapid Capture","fire_rate",.07,"+7% fire rate."],["Afterimage","dash_cd",-.09,"9% shorter dash cooldown."]],
	"perfect_step":[12,"Dodging a projectile adds 12 damage to the returning slash.",
		["Footwork","dash_cd",-.1,"10% shorter dash cooldown."],["Long Stride","dash_dist",.1,"+10% dash distance."]],
	"lone_wolf":[7,"Deal another 7% damage when exactly one enemy is nearby.",
		["Duelist","crit",.05,"+5% critical chance."],["Wind Cut","fire_rate",.07,"+7% fire rate."]],
	"shadow_walker":[.5,"Stay invisible for another 0.5 seconds after leaving colored light.",
		["Ghost Walk","move",.07,"+7% movement speed."],["Night Guard","max_shield",.12,"+12% maximum shield."]],
	"hive_mind":[1,"Raise the companion limit by one bee. The magazine stays at six.",
		["Worker Rush","reload",.12,"Stingers return 12% faster."],["Launch Bay","fire_rate",.07,"+7% fire rate."]],
	"honeycomb":[-1,"The barrier recharges 1 second sooner.",
		["Wax Plating","max_shield",.12,"+12% maximum shield."],["Rebuild","shield_regen",.16,"+16% shield regeneration."]],
	"pollination":[5,"Marked enemies take another 5% damage.",
		["Venom","dmg",.06,"+6% weapon damage."],["Drift","move",.06,"+6% movement speed."]],
	"overclock":[1,"Each Overclock stack adds another 1% attack speed.",
		["Heat Sink","mag",.15,"Overclock lasts 15% longer between swings."],["High Voltage","fire_rate",.06,"+6% attack speed."]],
	"scrap_metal":[5,"Restore 5 more shield every five kills.",
		["Salvage","max_shield",.14,"+14% maximum shield."],["Steel Frame","max_health",.1,"+10% maximum health."]],
	"short_circuit":[12,"Every fourth swing adds 12 damage to its pulse.",
		["Live Wire","dmg",.06,"+6% weapon damage."],["Surge Drive","move",.07,"+7% movement speed."]],
	"combo_counter":[1,"Each kill adds another 1% damage to your combo. The cap stays at 50%.",
		["Speedrun","move",.07,"+7% movement speed."],["Bonus Round","crit",.04,"+4% critical chance."]],
	"power_up":[1,"Arcade boosts last 1 second longer.",
		["Battery Pack","mag",.15,"+15% maximum energy."],["Turbo Mode","fire_rate",.07,"+7% fire rate."]],
	"extra_life":[10,"Revive with another 10% of maximum health. Still once per run.",
		["Heart Tank","max_health",.1,"+10% maximum health."],["Continue","heal_recv",.15,"+15% healing received."]]
}

const PATHS = preload("res://scripts/run/specializations.gd").PATHS
const SIZE := 9
const PARENTS := [[],[0],[0],[1],[1],[2],[2],[3,4],[5,6]]


func ready(hero: String, branch: String, i: int) -> bool:
	if i == 0:
		return true
	for parent in PARENTS[i]:
		if owns(hero,branch,parent):
			return true
	return false


func title(branch: String, i: int) -> String:
	if i == 0:
		return branch.replace("_"," ").capitalize()
	return BRANCHES[branch][i+1][0] if i < 3 else PATHS[branch][i-3][0]


func description(branch: String, i: int) -> String:
	if i == 0:
		return BRANCHES[branch][1]
	return BRANCHES[branch][i+1][3] if i < 3 else PATHS[branch][i-3][2]


var earned := {}
var learned := {}
var path := ""
var save_error := false


func restore(file: String, characters: Dictionary) -> void:
	path = file
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path):
		return
	if cfg.load(path) != OK:
		save_error = true
		path = ""
		return
	for hero in characters:
		earned[hero] = maxi(0,int(cfg.get_value(hero,"points",0)))
		var saved = cfg.get_value(hero,"skills",[])
		learned[hero] = []
		if saved is Array:
			for branch in characters[hero].passives:
				for i in SIZE:
					var key := key_for(branch,i)
					if key in saved and available(hero) > 0 and ready(hero,branch,i):
						learned[hero].append(key)


func _save() -> void:
	if path.is_empty():
		return
	var cfg := ConfigFile.new()
	for hero in earned:
		cfg.set_value(hero,"points",earned[hero])
		cfg.set_value(hero,"skills",learned.get(hero,[]))
	save_error = cfg.save(path+".tmp") != OK or DirAccess.rename_absolute(path+".tmp",path) != OK
	if save_error:
		push_warning("Skill progress could not be saved.")


func award(hero: String) -> void:
	earned[hero] = earned.get(hero,0)+1
	_save()


func refund(hero: String) -> int:
	# The balance is earned minus learned. Never credit earned a second time.
	var previous: Array = learned.get(hero,[])
	if previous.is_empty():
		return 0
	learned[hero] = []
	_save()
	if save_error:
		learned[hero] = previous
		return 0
	return previous.size()


func available(hero: String) -> int:
	return earned.get(hero,0)-learned.get(hero,[]).size()


func key_for(branch: String, index: int) -> String:
	if index >= 3:
		return branch+"."+PATHS[branch][index-3][1]
	return branch if index == 0 else branch+"."+BRANCHES[branch][index+1][1]


func owns(hero: String, branch: String, index := 0) -> bool:
	return key_for(branch,index) in learned.get(hero,[])


func unlock(hero: String, branch: String, index: int) -> bool:
	if index < 0 or index >= SIZE or available(hero) < 1 or owns(hero,branch,index):
		return false
	if not ready(hero,branch,index):
		return false
	if not learned.has(hero):
		learned[hero] = []
	learned[hero].append(key_for(branch,index))
	_save()
	return true


func bonus(hero: String, branch: String) -> float:
	return BRANCHES[branch][0] if owns(hero,branch) else 0.


func modifiers(hero: String, branches: Array) -> Dictionary:
	var mods := {}
	for branch in branches:
		for i in range(3,SIZE):
			if owns(hero,branch,i):
				mods["skill_"+PATHS[branch][i-3][1]] = true
		for i in [1,2]:
			if owns(hero,branch,i):
				var leaf: Array = BRANCHES[branch][i+1]
				mods[leaf[1]] = mods.get(leaf[1],0.)+leaf[2]
	return mods
