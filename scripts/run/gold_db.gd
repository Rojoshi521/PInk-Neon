extends RefCounted
const COLOR := Color("ffcf4b")
const CAP := 3
const SALVAGE := 50
const PRICE := 150
const REROLL := 30
const CHANCE := [.005,.01,.02,.03,.05]
const UNLOCK := "corruption_king"
# Gold IDs live outside the ordinary microchip and synergy pools.
const ITEMS := {
	"bullet_heaven":["Bullet Heaven","red","Every fifth attack launches 12 spectral projectiles in a ring."],
	"overkill":["Overkill","red","Excess damage from a kill transfers to the nearest enemy."],
	"gold_chain":["Chain Reaction","red","Slain enemies explode for 30% of their max health. Blasts can chain."],
	"black_hole":["Black Hole","purple","Every tenth attack creates a singularity that pulls enemies in and explodes."],
	"satellite":["Satellite Strike","purple","Every 12s a laser strikes the densest group of enemies nearby."],
	"time_debt":["Time Debt","blue","Lethal damage rewinds you 5 seconds. Recharges in 90s."],
	"mirror_universe":["Mirror Universe","blue","50% chance to reflect incoming bullets for triple damage."],
	"vampire_lord":["Vampire Lord","green","Heal for 5% of enemy health damage dealt. Excess becomes temporary shield."],
	"parasite":["Parasite","green","15% chance to raise a slain non-boss as a spectral ally for 15 seconds."],
	"gold_afterimage":["Afterimage","orange","Each dash leaves a clone that copies attacks for 3 seconds."],
	"digital_twin":["Digital Twin","orange","A holographic companion copies your attacks for 40% damage."],
	"copy_paste":["Copy Paste","purple","Augments repeat at full power after 0.5s without spending another charge."],
	"neon_god":["Neon God","pink","Colored light grants all five light benefits together."],
	"gambler":["The Gambler","pink","Each attack rolls between 25% and 400% damage."],
	"corruption_king":["Corruption King","pink","Keep corrupted chip benefits without their penalties. Choose both High Roller rewards."]
}
const CONTRACTS := {
	"clean":["Untouchable","Finish the next wave without taking damage, including shield hits."],
	"speed":["Speedrunner","Clear the next wave in 20 seconds."],
	"danger":["Living Dangerously","Stay below 30% health for the entire next wave."],
	"lights":["Lights Out","Finish the next wave without a light buff."],
	"elite":["Overachiever","Defeat three additional elites in the next wave."],
	"pure":["Purist","Finish the next wave without using an augment or equipment."]
}
const ODDITIES := ["time_debt","parasite","gold_afterimage","copy_paste","neon_god","gambler","corruption_king"]

static func draw(count: int, owned: Array, unlocked: bool, filter := "") -> Array:
	var pool := []
	for id in ITEMS:
		if id in owned or (id == UNLOCK and not unlocked):
			continue
		if filter == "corrupted":
			if id not in ODDITIES:
				continue
		elif filter != "" and ITEMS[id][1] != filter:
			continue
		pool.append(id)
	pool.shuffle()
	return pool.slice(0,count)

