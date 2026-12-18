extends RefCounted
## Stable set numbers are shared by the guide, effects, sounds and save data.
const DB = preload("res://scripts/run/chip_db.gd")
# Name, three distinct chip IDs, pair bonus, full passive.
const ALL := {
	1:["Lights Out",["blackout","darkwalker","nightcrawler"],"Breaking a light gives +10% speed for 3s.","Blind enemies in the broken light for 3s. Your first weapon hit on each blinded target always crits."],
	2:["Human Bullet",["dash","impact_dash","double_step"],"Dash attacks deal 25% more damage.","Dash through enemies to launch them. Slamming into a wall or another enemy deals 65 impact damage."],
	3:["Blood Bank",["vampire","transfusion","vitality"],"Heal 20% more from kills.","Store excess healing up to 40% of max HP. Below 25% HP, spend the reserve automatically."],
	4:["Bullet Hell",["ricochet","double_tap","trigger_finger"],"+10% projectile speed.","Every fifth basic attack fires six ricocheting shots in a ring at 50% damage."],
	5:["Emergency Protocol",["circuit_breaker","exit_plan","second_skin"],"Gain 15% speed for 3s on shield break.","Shield break deploys a decoy for 4s. It draws enemies, then releases a stunning EMP. 15s cooldown."],
	6:["Infinite Loop",["feedback_loop","overclock","neural_fusion"],"Reduce augment cooldowns by 5%.","Every third augment use drops a neural orb. Collect it to restore a random missing augment charge."],
	7:["Drive-By",["combat_roll","first_impression","marksman"],"25% tighter spread while moving.","Finish a wall run, zipline or grind to charge your next attack into a piercing 300% rail shot."],
	8:["Crash Override",["impact_dash","barrier","exit_plan"],"Gain 10 shield when you chain a second move.","Dash within 3s of a shield break to steal 10 shield per enemy crossed, up to 50."],
	9:["Photosynthetic Reactor",["photosynthesis","regenerator","lightborn"],"Receive 15% more healing in light.","Stay in light for 3s to grow a healing garden lasting 8s. 15s cooldown."],
	10:["Chain of Command",["chain_reaction","expansion","amplifier"],"+15% explosion radius.","Death blasts ignite barrels, coils and terrain. Each successive detonation adds 15% damage, up to 75%."],
	11:["Ghost Rider",["nightcrawler","slipstream","darkwalker"],"+15% dash distance in darkness.","Dash out of darkness to leave a shadow that copies your attacks for 3s at 40% damage."],
	12:["Adrenaline Junkie",["vampire","kinetic_recovery","momentum"],"Kills grant 10% speed for 2s.","At Flow A or above, kills extend the combo window, heal 2% HP and add 5% attack speed up to 30%. Hits reset the speed bonus."],
	13:["Crossfade",["lightborn","saturation_dampener","photonic_charge"],"Changing light colors removes 20% of current exposure.","Touch two different light colors within 4s to connect their emitters with a laser for 3s. Deals 60 damage per second."],
	14:["Signature Edition",["passive_1","passive_2","passive_3"],"Start each combat round with 2 Flow points.","Gain your rider’s fourth passive."],
	15:["Deadeye",["marksman","gunsmith","first_impression"],"Deal +15% damage to full-health enemies.","Aim at the red weak points to deal 300% weapon damage and stagger the target. Boss stagger is reduced."],
	16:["Hot Brass",["quickloader","extended_magazine","chain_reaction"],"Gain 20% attack speed for 2s after reloading.","Reload to toss a proximity explosive toward an enemy for 150 damage. Stingers, clamps and pixels trigger every 12 attacks."],
	17:["Speed Demon",["runner","momentum_drive","slipstream"],"+15% sprint speed.","Sprint for 3s to go supersonic. Run through enemies, damaging and knocking them aside until you stop."],
	18:["Rearview",["retreat","strafe","combat_roll"],"Firing no longer slows you.","Retreat from enemies to leave a slowing mine every 1.5s. Each deals 85 damage. Up to five mines."],
	19:["Time Capsule",["temporal_shift","persistence","extension"],"Stand still for 1s to gain 20% augment range.","Augments create a time bubble for 4s. Enemy movement and shots inside slow by 70%. 10s cooldown."],
	20:["Artificial Intelligence",["technician","capacitor","amplifier"],"Equipment cuts augment cooldowns by 1s.","A drone repeats your last offensive augment every 8s at half power."],
	21:["Fortress",["barrier","static_shield","cold_storage"],"Take 15% less damage while stationary.","Stand still for 2s to build three curved barriers with 60 HP each. They block enemy fire until broken or you move."],
	22:["Return to Sender",["recharge","jumpstart","full_circuit"],"Shield recharges 20% faster near enemies.","A full recharge sends nearby enemy bullets back toward their owners. 8s cooldown."],
	23:["Urban Forager",["metabolism","regenerator","pacemaker"],"Attract pickups from 40% farther away.","Every tenth kill drops a drink (+30% speed), protein (+25% weapon damage), injector (15% HP) or stimulant (+40% augment recharge). Buffs last 8s."],
	24:["Organ Harvest",["harvest","parasite","stem_cells"],"Elite kills restore 10% max HP.","Collect elite cores to gain armor, venom, haste or electric discharge based on the enemy. Keep up to two for 20s."],
	25:["Taste the Rainbow",["photonic_charge","double_tap","gunsmith"],"+15% weapon damage in light.","Light infuses attacks for 6s. Pink echoes, red burns, orange pierces and pushes, purple pulls, blue freezes and green poisons and steals life."],
	26:["Hardlight Architect",["afterglow","lightborn","barrier"],"Restore 10 shield when leaving light.","Leaving light builds a wall for 5s. It stops enemy bullets and damages enemies crossing it. You can pass through."],
	27:["Special Delivery",["dash","extension","expansion"],"Traversal gives your next augment +25% area.","Land from a wall run, zipline, grind or vent to detonate a neural bomb. It pulls enemies in and deals 150 damage."],
	28:["Life Support",["stem_cells","overclock","persistence"],"Gain 15% more healing from abilities.","Using an augment draws life from the nearest enemy for 4s. Maintain up to three tethers."],
	29:["Symbiotic Armor",["symbiosis","second_skin","regenerator"],"+10% health and shield regeneration.","At full HP, excess healing restores shield. At full shield, regeneration restores HP at half rate. Conversions cannot repeat."],
	30:["Gunmetal",["gunsmith","cold_storage","circuit_breaker"],"Deal +15% weapon damage above 75% shield.","Every 50 damage absorbed powers a retaliatory shell from your shoulder cannon."],
	31:["Bloodbath",["transfusion","ricochet","momentum"],"Critical hits cause bleeding for 3s.","Bleeding enemies spread the effect on death. Gain 3% crit chance per bleeding enemy, up to 30%."],
	32:["Wrecking Crew",["impact_dash","chain_reaction","expansion"],"Double damage to destructible terrain.","Dash through enemies or past destructibles to plant charges. After 2s they explode together and trigger terrain reactions."],
	33:["Pit Stop",["kinetic_recovery","jumpstart","metabolism"],"Restore 5 shield on completing traversal.","Chain three different moves to restore 10% HP, 25% shield and one dash, and refund 20% equipment cooldown. 12s cooldown."],
	34:["City Administrator",["blackout","technician","afterglow"],"Breaking lights cuts equipment cooldown by 2s.","Rebuild broken lights as friendly turrets firing their original color for 12s. Up to three turrets."],
	35:["Death Wish",["glass_cannon","berserker","system_failure"],"+20% crit chance below 40% HP.","Once per run, survive lethal damage at 1 HP for 5s. Double weapon damage, +50% fire rate and triple recharge. Kill five or deal 10% boss HP to return with 35% HP."],
	36:["Public Enemy",["wanted","black_market","high_roller"],"Elites drop 10 more Scrap.","Every five rounds a stronger hunter invades the next eligible street. Earn 30 Scrap + rare chip, 50 + equipment upgrade, a legendary, then 100 + legendary each hunt."]
}
const SIGNATURE := {
	"protagonist":"Akimbo   /   A holographic second gun fires alongside yours at 40% damage.",
	"photographer":"Long Exposure   /   Photograph an enemy to leave an image. Shoot the image to damage the original.",
	"volt":"Blade Storm   /   Three perfect dodges in a row summon eight orbiting blades.",
	"swarm":"Queen Bee   /   A permanent queen launches explosive workers.",
	"hotwire":"Meltdown   /   At full heat you emit a damaging electric field.",
	"highscore":"Player Two   /   A pixel partner attacks independently and fetches pickups."}


static func effect(n: int,hero: String) -> String:
	return SIGNATURE.get(hero,ALL[n][3]) if n==14 else ALL[n][3]


static func hues(n: int) -> Array:
	var colors := []
	for id in ALL[n][1]:
		var hue: String = DB.get_chip(id).color
		if hue not in colors: colors.append(hue)
	return colors


static func category(n: int) -> String:
	if n>=35: return "Corrupted"
	var colors := hues(n)
	return colors[0].capitalize() if colors.size()==1 else ("Dual color" if colors.size()==2 else "Triple color")


static func progress(owned: Dictionary) -> Dictionary:
	var counts := {}
	for n in ALL:
		var amount := 0
		for id in ALL[n][1]:
			if owned.has(id): amount += 1
		if amount: counts[n] = amount
	return counts


static func matching(id: String,counts: Dictionary) -> Array:
	var matches := []
	for n in ALL:
		if id in ALL[n][1]: matches.append(n)
	matches.sort_custom(func(a,b):return counts.get(a,0)>counts.get(b,0))
	return matches
