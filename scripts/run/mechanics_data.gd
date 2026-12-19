extends RefCounted
## Read-only base values. Never change the active character or install a chip to preview it.
const Director = preload("res://scripts/run/cell_director.gd")
const Abilities = preload("res://scripts/player_abilities.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const Augments = preload("res://scripts/run/augment_db.gd")
const Equipment = preload("res://scripts/run/equipment_db.gd")
const Difficulty = preload("res://scripts/run/difficulty.gd")
const Categories := ["Characters", "Enemies", "Lights", "Chips", "Augments", "Equipment", "City Events", "Special Terrain", "Synergies", "Rooms", "Districts", "Sets"]
const SET_TAB := 11
const Rooms = preload("res://scripts/run/secret_rooms.gd")
const SYNERGY_TAB := 8
const CityEvents = preload("res://scripts/run/city_events.gd")
const TACTICS := {
	"sold_out":["Sold Out","Dodge sideways when his feet lock. Attack the hatch while the cabinet is down.","Six-Pack releases every soda flavor below half health. Clear the green and blue helpers first."],
	"rummage":["Rummage","Follow the three striped tails to the real trash can.","Hit the rattling can to interrupt his dive and stun him. Decoys only shake."],
	"crescendo":["Crescendo","Step on a colored note to choose the piano attack. Stand still on green.","Play three distinct colors to stun him. The center column is safe during Final Chord."],
	"toxolotl":["Toxolotl","Keep moving on the bridges. Acid splashes stay on their own level.","Hold a glowing valve to flush the pool during healing, or damage his exposed gills."],
	"pinch":["Pinch","Watch the belts and sidestep the claw in front of a lit prize chute.","A jam opens the dome for 30% extra damage. Avoid the rim, belts and center during Jackpot."],
	"madame_static":["Madame Static","Dodge the solid beam. Copies have dashed smiles and dashed beams.","Hold the white relay to mute a broadcast. Stay on the center cross during Signal Lost."],
	"rival":["Corrupted Rivals","An elite version of another rider hunts you during a regular wave. Find the pink diamond on the minimap. Watch the red ring and the ability warning above their head.","At half health, Overload speeds up attacks by 25%. After an invasion, the next five rounds are safe from rivals."],
	"h1":["Henchman · Pistol","Fires single pistol shots while closing the distance.","Purple light triggers a rush and a quick burst of fire."],
	"h2":["Henchman · SMG","Fires five shots per burst. Move across his aim while he fires.","Close the distance or change cover during the pause between bursts."],
	"h3":["Henchman · Sniper","Tracks you with a laser, then locks his aim. Sidestep when the beam starts blinking.","Grenades can force you out of cover. Keep an escape route open."],
	"h4":["Henchman · Launcher","Lobs explosives at your last position. Leave the red circle before it detonates.","After a combat roll he fires immediately, skipping his usual aiming pause."],
	"hacker":["Hacker","Fires rapid bursts from a light machine gun.","Her grenade disables augments and equipment for 4 seconds. Move out of the blast radius."],
	"techie":["Techie","Sends drones after you.","Her line attack damages and slows you. Move sideways across the warning strip."],
	"mercenary":["Mercenary","Fires a spread of pellets. At close range several can hit at once.","Deploys a turret with its own health. Destroy it to remove the second firing angle."],
	"celebrity":["Celebrity","Projects sound blasts from her microphone.","Speeds up nearby enemies. Separate her from a crowd before it closes in."],
	"billionaire":["Billionaire","Fires a heavy gold pistol and drops extra scrap on defeat.","Calls in a henchman. Keep the new arrival in view while attacking him."],
	"hermit":["Hermit","Throws poison grenades that make it dangerous to stand still.","Enrages and charges into melee range. Dodge across his path."],
	"ruffian":["Ruffian","Glowing tattoos signal an energy shot from his hand.","Drinks a neon potion before releasing a large beam. Move off his line of fire."],
	"shinobi":["Shinobi","Throws shuriken at range.","Leaps toward you for a sword strike. Save a dash for the landing."],
	"gearhead":["Gearhead","Throws spinning wrenches.","Deploys a gravity turret that pulls you in before exploding. Move away early."],
	"contractor":["Contractor","Fires a long rifle from range.","Her robotic dog chases you and explodes. Shoot it before it reaches you."],
	"surge":["Surge","Fires neon bursts from her cybernetic arm.","Launches the arm as a rocket. Move across its flight path."],
	"brute":["Brute","Closes in and punches at short range.","Frenzy grants 35% temporary health and faster attacks for 5 seconds."],
	"wretch":["Wretch","Slashes with her claws.","Dashes toward you and inflicts poison on contact."],
	"rat":["Rat","Bites at close range.","Its electric tail can shock you from farther away. Back off during the windup."],
	"ferret":["Ferret","Swipes with her paws.","A successful bite slows your movement. Keep a dash available."],
	"cat":["Cat","Strikes with a cybernetic claw.","Spits a hairball in a straight line. Step sideways to dodge it."],
	"pigeon":["Pigeon","Turns around to launch droppings.","Flies over the arena and drops bombs. Move out of the flight path."],
	"toad":["Toad","Strikes from a distance with a long tongue punch.","Its boils burst in an area around it. Back away before they pop."],
	"crab":["Crab","Snaps its claws in melee range.","A mounted laser deals sustained damage. Break the beam with cover."],
	"moth":["Moth","Has no basic attack. Watch for the dive warning.","Dive-bombs your position for heavy damage and dies on impact."],
	"overseer":["Overseer","Fires deliberate, hard-hitting revolver shots.","Teleports on sight and again at half health. Expect a shot as soon as he reappears."],
	"addict":["Light Addict","Locks on with a helmet beam. Sidestep after his aim locks.","His helmet grants three random light buffs at once."],
	"mirror":["Mirror","Fires shards and creates copies of himself.","His reflective stance can return shots. Hold fire until the reflection ends."],
	"lamplighter":["Lamplighter","Fires a spread from twin blunderbusses.","Projects colored light from both shoulders for 6 seconds and can launch light sources into the arena."],
	"chemist":["The Chemist","Spits chemical globs and mixes two compounds for a 7-second boost.","Releases eight globs in a ring. Attack during the 2 seconds of exhaustion that follow."],
	"rusher":["Rusher","Moves with an orange speed boost and fires a shotgun.","Slides and chains dashes. Move out of his path and attack when he crashes into cover."],
	"blind_seer":["Blind Seer","Attacks through two orbiting drones. Each has 40 HP and rebuilds after 8 seconds.","Changes nearby lights and takes their buffs. Destroy both drones to blind her."],
	"clipper":["Clipper","Cycles through six light colors with his minigun.","Watch for locked bursts and sweeping fire. Move through the gaps and attack while he cools down."],
	"inventor":["The Inventor","Has no basic attack. Deploys machines and uses experimental serum.","Factory recharges in 5 seconds, serum in 7 and reactor in 9. Keep moving between deployments."],
	"bouncer":["Bouncer","Raises a sound shield, then lunges into a bash.","Frontal shots and melee lose 78% of their damage. Flank him or fire as he pulls the shield back."],
	"courier":["Courier","Skates sideways after tossing a timed package.","The parcel lands where you stood. Leave the flashing ring before it detonates."],
	"graffiti_artist":["Graffiti Artist","Paints a hot pink line across the street.","Cross early. The trail catches fire after a short delay and burns more than once."],
	"paramedic":["Paramedic","Heals an injured ally through a green tether. Fires a pulse if no one needs help.","Shoot through the green link or lure the patient out of reach. Medics cannot heal each other."],
	"gambler":["Gambler","Throws razor cards. Hearts fan out and Spades strike twice in a line.","Diamonds spread five ways. Clubs split into two volleys. Watch the announced suit."],
	"butcher":["Butcher","Fires a hook, reels you closer and swings a cleaver that causes bleeding.","Step off the line or dash past his shoulder before the swing."],
	"skater":["Skater","Launches a flying kickflip along a marked path.","Speeds up on grind rails. Cut across the line after the board dips."],
	"welder":["Welder","Sweeps a welding torch across a cone.","The metal stays hot after the flame passes. Leave the entire orange sector."],
	"magician":["Magician","Shuffles a bomb under three golden cups.","Follow the raised cup. The bomb flashes again just before the blast."],
	"armadillo":["Armadillo","Rolls into a ball and ricochets off walls.","The shell resists damage while rolling. A crash exposes it for 55% extra damage."],
	"jellyfish":["Jellyfish","Pulses twice and electrifies nearby water.","Move beyond the ring and out of connected puddles."],
	"chameleon":["Chameleon","Snaps a long tongue that slows its target.","Takes on the color of lights it touches. A hit or a windup breaks the camouflage."],
	"spider":["Spider","Crawls along walls and shoots sticky webbing before lunging.","Dodge across the web line. The bite follows the original aim."],
	"porcupine":["Porcupine","Fires two staggered fans of glowing quills.","Takes 55% extra damage while the quills grow back."],
	"anglerfish":["Anglerfish","Dangles a fake health pickup, then lunges with open jaws.","Look for a curved stalk above the case. Sidestep when the fish appears."],
	"kangaroo":["Kangaroo","Hops into a low strike and follows with a spring-loaded uppercut.","Move sideways through the first bounce to avoid the follow-up."],
	"conductor":["The Conductor","Alternates brass and violin shots in a three-beat pattern.","The middle volley fires between the paths of the first and final ones."],
	"tax_collector":["The Tax Collector","Fires a spread and draws loose Scrap into his briefcase.","Collect nearby Scrap first. He gains up to 30% armor and drops all stolen Scrap on defeat."],
	"undertaker":["The Undertaker","Fires a spectral volley and raises a nearby fallen enemy.","The echo lasts six seconds. Defeat the Undertaker to dispel it early."],
	"locksmith":["The Locksmith","Opens a portal for a guard and fires a spread of bolts.","Only one guard can be present. Close the portal by defeating the Locksmith."],
	"traffic_controller":["The Traffic Controller","Calls holographic cars through three lanes in sequence.","Watch the lane markers. Move into the first lane after the car passes."],
	"marionettist":["The Marionettist","Controls a diving puppet and a ranged puppet with glowing strings.","Shoot the puppets to disable their attacks. The puppeteer can still fire a bolt alone."],
	"rampage":["Rampage","Slams the ground and charges a powerful punch when his gauntlet glows red.","Blue activates a frontal shield. Orange boosts movement speed. Flank the shield and dodge across the punch."],
	"prism":["DJ Prism","Three clones fire pulses. Jump over Bass to avoid knockback. Spotlight slows by 30% for 1.5s. Dodge four rotating lasers.","Blackout cuts arena lights for 4s and disables augments for 2s. Equipment still works."],
	"rgb01":["RGB-01","Bites, dives and sweeps the floor. Rainbow breath applies multiple harmful light effects.","Avoid the mortar impacts and crystal nests. Watch for Meltdown as its health runs low."],
}

const Riders = preload("res://scripts/run/passive_strip.gd")
const RIDER_TIPS := {
	"protagonist":"Open with a pistol hit, then swap to the rifle. The first rifle hit can trigger a blast within 160 px of the target. Finish the kill to refill your pistol.",
	"photographer":"Use a wide cone to freeze a group, then narrow it for a critical hit. Each enemy loses its own focus when it leaves your cone. Double Exposure repeats the hit after 0.15s.",
	"volt":"Dash through a projectile toward its source to send a slash back. Leave a pool of colored light to slip past the crowd and close in on a lone enemy.",
	"swarm":"Hold right click to narrow your targeting cone from 56° to 36°. Stingers mark enemies for 5s. Finish a marked foe in a crowd to spread the bonus. Companion bees fire every 0.85s.",
	"hotwire":"Sweep across a group, then step into the middle for the fourth swing. The pulse reaches 340 px in every direction, including behind you.",
	"highscore":"Start with 100 energy. After 0.45s without firing, recover 40 per second. If depleted, reach 25 to fire again. Aim at pairs within 650 px of each other and collect drops within 15s.",
}


const AUGMENT_TIPS := {
	"protagonist":"Use Bullet Storm or Adrenal Surge during a weapon swap for a burst of fire. Repulsion and Mirror Field buy time to reload or heal.",
	"photographer":"Slow a crowd with Time Fracture, then line up Rupture through a marked target. Neural Echo can repeat a shot once you have another augment.",
	"volt":"Separate a target with Afterimage, dash through the crowd and finish the duel with Execution. Blackout cuts off enemy light buffs.",
	"swarm":"Spread Contagion alongside stinger marks. Turn enemies against their allies with Neural Hijack or False Reality while your bees keep firing.",
	"hotwire":"Pull a group together with Singularity and land Kinetic Slam in the middle. Use Mutation or Shield Surge to keep swinging at close range.",
	"highscore":"Use Velocity to collect boosts and Ricochet Array to chain kills. Reboot refreshes your other augments once you have more than one.",
}

const GEAR_TIPS := {
	"protagonist":"Cover a reload with the turret, hold a firing lane behind the barrier, or turn nearby lights to your side while you switch weapons.",
	"photographer":"Line up a piercing shot, slow a crowd to keep it in focus, or heal without giving up your firing position.",
	"volt":"Set a return point before a duel, step out of your own light to trigger Shadow Walker, or scramble calls for backup to keep a target isolated.",
	"swarm":"Send a drone after a priority target, intercept bullets before they reach Honeycomb, or interrupt enemy specials while your bees attack.",
	"hotwire":"Close the gap before Overclock expires, fight inside a nanite cloud, or arm Life Support before diving into a crowd.",
	"highscore":"Launch toward a power-up, shield a combo from incoming fire, or take the drone for rotating bonuses while moving.",
}

static func rider_rows(id: String, player) -> Array:
	var hero: Dictionary = Run.CHARACTERS[id]
	var rows := [["Base attack"," ".join(Riders.attack_lines(id))]]
	for key in hero.weapons:
		var w: Dictionary = hero.weapons[key]
		var rate := "swings" if id == "hotwire" else "shots"
		var line := "%s %s/s   ·   %d px range" % [str(w.shots_per_second).trim_suffix(".0"),rate,w.range]
		if id in ["protagonist","photographer","volt"]:
			line += "   ·   %d rounds   ·   %ss reload (R or empty)" % [player.get(key+"_mag"),player.get(key+"_reload")]
		rows.append([w.label,line])
	rows.append(["How to play",RIDER_TIPS[id]])
	rows.append(["Mastery   /   "+Run.mastery.SIGNATURE[id],
		"Press L after choosing a rider, or Tab then L during a run. Preview any reward by selecting its rank. Each challenge gives 300 XP and a cosmetic. Rank 30 unlocks your ultimate outfit and title."])
	rows.append(["Mastery prestige","Complete round 50, finish all three challenges and defeat the Architect. The locker remembers early clears and grants the rewards at rank 30. Master all six riders to earn Neon Legend."])
	var flow = preload("res://scripts/neon_flow.gd")
	rows.append(["Neon Flow   /   All riders","Hold Space to sprint after dashing. Tap Alt during a sprint to slide. Use Ctrl to vault or drop, V for a marked route, C to change routes and F on a street rail or vent. Slides, dashes and traversal block light effects until you land."])
	rows.append(["Chain moves within 3 seconds","Earn 1 point for a dash, vault, slide, drop or movement skill. Wall runs, grinds, ziplines and jump pads earn 2. Dodge an attack during a dash for 2 extra points. Get a kill within 1s of landing for 1 extra point."])
	rows.append(["Keeping your chain","The timer waits for you to land. Repeating a dash or reversing a route earns nothing. Damage costs 2 points. After 3s the meter drains one point at a time. Shooting keeps your chain intact."])
	for rank in range(1,7):
		var stats := PackedStringArray()
		for pair in [[flow.SPEED[rank]-1.,"speed"],[flow.POWER[rank]-1.,"damage"],[flow.RECHARGE[rank]-1.,"dash recharge"],[flow.CRIT[rank],"crit chance"]]:
			if pair[0]>0.: stats.append("+%d%% %s" % [roundi(pair[0]*100.),pair[1]])
		rows.append(["%s   /   %s   ·   %d points" % [flow.GRADE[rank],flow.TITLE[rank],flow.THRESHOLD[rank]],"   ·   ".join(stats)])
	rows.append(["S+   /   "+hero.name,"Overdrive lasts 8s, then resets the chain. Dash through enemies to slash them. Land from a traversal to release a shockwave. "+flow.RIDER_EFFECT[id]])
	for passive_id in hero.passives:
		var stat: Array = Run.PASSIVE_UPGRADES[passive_id]
		var base := Riders.format_effect(passive_id,stat[0],8.)
		rows.append([passive_id.capitalize()+"   /   Automatic",base+"\nFirst pink chip   ·   "+passive(passive_id)[1]])
	rows.append(["Neural augments   /   Five available, up to four equipped",AUGMENT_TIPS[id]])
	for key in Augments.BY_RIDER[id]:
		var ability := Augments.get_aug(key)
		var note := " Available after your first augment." if key in Augments.NEEDS_ANOTHER else ""
		rows.append([ability.name+"   /   %ds cooldown" % ability.cd,ability.desc+note])
	rows.append(["Starting equipment   /   Choose one",GEAR_TIPS[id]])
	for item in Equipment.STARTERS[id]:
		var gadget := Equipment.get_eq(item)
		rows.append([gadget.name+"   /   %ds cooldown" % gadget.cd,gadget.desc])
	rows.append(["Active abilities","Use Q for your chosen gadget and 1–4 for neural augments. Open Tab to check your upgraded passives."])
	return rows


static func catalog() -> Array:
	var player = preload("res://scripts/player.gd").new()
	var npc = preload("res://scripts/npc_wander.gd").new()
	var source = preload("res://scripts/light_effects.gd").new()
	# Outside the tree, Player._ready never parents the passive controller.
	player.add_child(player.passives)
	var hero_stats := [["HP + Shield",""],["Sprint","%d px/s" % player.sprint_speed],["Weapons",""]]
	var heroes := []
	for id in Run.CHARACTERS:
		var h: Dictionary = Run.CHARACTERS[id]
		var stats := hero_stats.duplicate(true)
		stats[0][1] = "%d + %d" % [player.max_health, player.starting_shield(id)]
		stats[2][1] = str(h.weapons.size())
		var effects := rider_rows(id,player)
		var keywords := PackedStringArray()
		for pair in effects:
			keywords.append_array(pair)
		keywords.append("Prestiges")
		for path in Run.PrestigeDB.PATHS[id]:
			keywords.append(Run.PrestigeDB.FORMS[path][0])
		heroes.append({"id":id,"name":h.name,"tint":h.accent,"tag":"Playable","stats":stats,"effects":effects,"desc":" ".join(keywords)})
	var foes := []
	for id in TACTICS:
		var row: Array = TACTICS[id]
		var is_boss: bool = id in Difficulty.BOSS_POOL
		var tag := "Elite" if id in Difficulty.ENDLESS_ELITES else "Standard"
		if id=="rival": tag = "Elite"
		if is_boss:
			tag = "Boss · Shuffled"
		foes.append({"id":id,"name":row[0],"tag":tag,"tint":Color("ffb354") if is_boss else (Color("ff62af") if tag == "Elite" else Color("69e6df"))})
	var lights := []
	var light_stats := [["Repeat","%d s" % source.repeat_time],["Exposure","+%d / s" % player.exposure_rate],["Threshold","100"]]
	for hue in Chips.COLORS:
		if hue != "corrupted":
			lights.append({"id":hue,"name":hue.capitalize()+" light","color":hue,"tag":"Light source",
				"stats":light_stats,"effects":light_rows(hue,player,npc)})
	player.free()
	npc.free()
	source.free()
	var chips := Chips.CHIPS.duplicate()
	for id in Run.Gold.ITEMS:
		var item: Array = Run.Gold.ITEMS[id]
		chips.append({"id":id,"name":item[0].to_upper(),"tag":"Legendary gold","color":"gold","tint":Run.Gold.COLOR,"desc":item[2]})
	var abilities := _rider_items(Augments.BY_RIDER,Augments.get_aug)
	var gadgets := _rider_items(Equipment.STARTERS,Equipment.get_eq)
	return [heroes,foes,lights,chips,abilities,gadgets,event_entries(city_chance()),terrain_entries(),synergy_entries(),journal_entries(),district_entries(),set_entries()]


static func set_entries() -> Array:
	var rows := []
	for n in Run.Sets.ALL:
		var data: Array = Run.Sets.ALL[n]
		var names: Array = data[1].map(func(id): return Chips.get_chip(id).name)
		if n==14: names.append_array(Run.Sets.SIGNATURE.values())
		rows.append({"id":str(n),"number":n,"name":data[0],"tag":Run.Sets.category(n),
			"desc":" ".join(names)+" "+data[2]+" "+data[3]+" "+" ".join(Run.Sets.hues(n)),
			"tint":preload("res://scripts/run/set_art.gd").colors(n)[0]})
	return rows


static func _rider_items(kits: Dictionary, lookup: Callable) -> Array:
	var entries := []
	for id in kits:
		for key in kits[id]:
			var item: Dictionary = lookup.call(key).duplicate()
			item.rider = id
			item.tag = Run.CHARACTERS[id].name+"   /   "+Chips.GROUP_NAMES[item.color]
			entries.append(item)
	return entries


static func legendary_rows(data: Dictionary) -> Array:
	var rows := [["Effect",data.desc]]
	if data.id == Run.Gold.UNLOCK:
		rows.append(["Unlock","Defeat the round 50 boss to add Corruption King to future runs."])
	rows.append_array([
		["Gold slots","Equip up to three different legendaries per run. When full, replace one or dismantle the new chip for 50 Scrap. Gold chips do not count toward color bonuses."],
		["Chests","Chip chests drop every even round through 48. The first four bosses also offer a choice of three legendary chips. Ordinary chest odds rise from 0.5% to 5% with difficulty."],
		["Special terrain","Check Gold Exchanges (150 Scrap), Slot Machines (3% jackpot) and Bounty Boards. In a Corporate Vault, defeat three elites and stay inside for 60 seconds without healing."],
		["Chip Fence","Trade five "+Run.Gold.ITEMS[data.id][1]+" chips for a chance at this chip. Three corrupted chips offer three unusual choices. Two gold chips offer five choices. Each trade grants one legendary."]
	])
	return rows


static func passive(id: String) -> Array:
	var stat: Array = Run.PASSIVE_UPGRADES[id]
	return [id.capitalize(),stat[2] % [str(stat[0]),str(stat[1])]]


static func light_rows(id: String, p, npc) -> Array:
	var effects := {
		"pink":["Reduces the next harmful light effect by %d%%. Adds 30 exposure." % roundi(100*(1-p.light_ward)),"Empowers the next light buff to %s× strength." % npc.light_empower],
		"red":["Take %d damage." % p.light_damage,"Shots deal %d%% more damage for %d seconds." % [roundi(npc.light_damage_boost*100),npc.light_damage_time]],
		"orange":["Movement speed drops by %d%% for %d seconds." % [roundi(p.light_slow*100),p.light_slow_time],"Move %d%% faster for %d seconds." % [roundi(npc.light_speed_boost*100),npc.light_speed_time]],
		"blue":["Weapon range drops by %d%% for %d seconds." % [roundi(p.light_range_cut*100),p.light_range_time],"Gain a shield that absorbs %d damage." % npc.light_shield],
		"purple":["Dash recharge takes %d× as long for %d seconds." % [p.light_cooldown_slow,p.light_cooldown_time],"Triggers a special ability. The effect depends on the enemy."],
		"green":["Holsters your weapon and cancels reloading. Draw your weapon again to fight.","Armor reduces incoming damage by %d%% for %d seconds. Repeated exposure refreshes the timer." % [roundi(npc.light_armor*100),npc.light_armor_time]],
	}
	var breaks := {"red":"Leaves fire, ignites oil and slime, and melts ice.","blue":"Freezes enemies, water and slime. Cools hot metal with a blast.",
		"green":"Heals nearby riders, makes gardens bloom or turns slime poisonous.","orange":"Knocks enemies back and shatters glass.",
		"purple":"Pulls enemies and spills inward for 3 seconds.","pink":"Repeats nearby reactions, including healing."}
	return [["On you",effects[id][0]],["On standard enemies",effects[id][1]],["Exposure","At 100 exposure, harmful effects become %d%% stronger until exposure falls below 70." % roundi((p.overexposed_mult-1)*100)],["Light sources","Effects repeat while inside. A color change triggers the new effect immediately. Bosses ignore ordinary light buffs."],["Travel","Dashes, wall runs, zip lines, grinds and jumps block light effects until landing. Velocity and the Thruster Pack also protect you."],["When destroyed",breaks[id]]]


static func chip_rows(data: Dictionary) -> Array:
	if data.has("bad"):
		return [["Benefit",data.desc],["Drawback",data.bad],["Limit","Once per run. Corrupted chips do not count toward color bonuses."]]
	var slot := Run.PASSIVE_CHIPS.find(data.id)
	var rows := []
	if slot >= 0:
		for h in Run.CHARACTERS.values():
			var effect := passive(h.passives[slot])
			rows.append([h.name+"  /  "+effect[0],effect[1]])
		return rows
	rows.append(["One copy",data.desc])
	var full := Chips.description(data,Run.STACK_LIMIT)
	if full != data.desc:
		rows.append(["%d copies" % Run.STACK_LIMIT,full])
	var synergy: Dictionary = Run.Synergies.SYNERGIES[data.color]
	for i in Run.Synergies.TIERS.size():
		rows.append(["%d %s points  /  %s" % [Run.Synergies.TIERS[i],data.color,synergy.tiers[i]],synergy.text[i]])
	return rows


# Read any inspector override without starting the level or rolling an event.
static func city_chance() -> float:
	var state: SceneState = load("res://scenes/levels/cell_run.tscn").get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) == &"CellDirector":
			for j in state.get_node_property_count(i):
				if state.get_node_property_name(i,j) == &"event_chance":
					return state.get_node_property_value(i,j)
	return Director.DEFAULT_EVENT_CHANCE


static func _percent(chance: float) -> String:
	return str(snappedf(chance,.01)).trim_suffix(".0")+"%"


static func event_entries(chance: float) -> Array:
	var notes := {
		"storm":["Lightning strikes your position every 4 seconds. The ring gives %.1f seconds of warning." % CityEvents.WARNING,"Bait enemies into the ring. Each bolt deals 115 damage to them and 18 to you."],
		"rain":["Neon rain adds 25% of the base augment recharge rate.","Stand in a glowing puddle to raise the bonus to 75%."],
		"flood":["Waves push fighters and loose Scrap along the street.","Watch the arrows and climb onto elevated terrain to stay dry."],
		"supply":["A drone drops a crate that knocks nearby enemies away. Press B at the flare and choose one of three packages.","You can still collect the shipment after combat until you continue."],
		"convoy":["An armored truck races toward your starting point with two escorts.","Destroy it before it escapes to bank 75 extra Scrap immediately. It can leave after four seconds and escapes after fourteen."],
		"market":["A dealer offers discounted upgrades, rare chips and contraband. Press B near the stall.","One purchase per visit. Spend Scrap before continuing."],
		"gang":["Vipers and Circuits hunt the nearest opponent, including each other.","Use the crossfire. This is your chance to call the Meatworks freight elevator."],
		"gridlock":["Red Light Rush brings Gridlock, a three-headed security hound, into a city wave at most once per run.","Leave the red circles. Move sideways when the amber lane appears. Attack after the green charge."],
		"train":["A train crosses the projected rails after three seconds. It deals 22 damage to you and 155 to enemies.","Lure pursuers onto the tracks and collect the Scrap left behind."],
		"ufo":["A tractor beam abducts a non-elite enemy caught under the saucer.","Enter the green beam to gain rapid fire, speed or faster dash recharge for 15 seconds. Once per event."]
	}
	var entries := []
	var odds := _percent(chance/CityEvents.EVENTS.size())
	for id in CityEvents.EVENTS:
		var data: Array = CityEvents.EVENTS[id]
		var note: Array = notes[id]
		entries.append({"id":id,"name":data[0],"tag":"City event","tint":data[2],"desc":note[0]+" "+note[1],
			"stats":[["This event",odds],["Any event",_percent(chance)],["No event",_percent(100.-chance)]],
			"effects":[["What happens",note[0]],["Field tip",note[1]],
				["Chance per eligible round","At most one event per round. None in round 1 or boss rounds 10, 20, 30, 40 and 50. Five different bosses are drawn each run."]]})
	return entries


const Station = preload("res://scripts/run/station_menu.gd")
const Stations = preload("res://scripts/run/station_db.gd")


const PAVEMENT := {
	"water":["Water","Current","Walk","Electricity travels through touching water tiles on the same floor. A rat shock or a live floor can charge the pool.","Step out before the connected grid flashes. Enemies in the water take damage too."],
	"oil":["Oil","Fire","Shoot","Shots and incendiary grenades ignite oil. Flames spread one tile at a time through connected slicks.","Fire lasts four seconds. Leave a gap between yourself and the burning tiles."],
	"ice":["Ice","Momentum","Walk","You slide farther and change direction more slowly. Enemies also have less grip.","Start a dash on ice for 45% more dash time."],
	"steam":["Steam grate","Stealth","Walk","Steam hides you and your enemies. Attacking reveals the attacker until they leave the steam.","Watch for movement near grates. Bullets still hit concealed characters."],
	"shock":["Electrified floor","Current","Timed","A flashing bolt warns you before the floor goes live every five seconds.","Get off the grid and out of connected water during the warning."],
	"gravity":["Gravity well","Pull","Walk","The purple spiral pulls you and enemies toward its center and bends passing bullets.","Dash across the pull or aim around the center."],
	"belt":["Conveyor belt","Motion","Walk","Moving chevrons carry you, enemies and loose pickups in the direction they point.","Look for dropped Scrap at the end of a belt."],
	"slime":["Slime","Drag","Walk","Slime slows movement and increases the force of knockback.","Push enemies out of cover or into a nearby hazard."],
	"heat":["Heated metal","Heat","Walk","An occupied panel heats up in two seconds. At full heat it damages anyone standing on it.","Step off to let the panel cool. Enemies heat it up too."],
	"glass":["Reflective glass","Ricochet","Shoot","Tracer rounds from either side bounce off the diagonal mirror stripe.","Use the stripe angle to redirect shots past cover."],
	"vent":["Air vent","Launch","F","Stand on the arrows and press F to ride an updraft to the platform above.","The vent lands you on a nearby raised deck."],
	"rail":["Neon rail","Grind","F","Press F on a pink rail to grind to its far end. Hold a direction to choose the exit.","Press F again to dismount early."],
	"hole":["Manhole","Travel","F","Press F to take an underground shortcut once a second manhole is built.","Orange rings on the minimap show connected entrances."],
}


const REACTION_TIPS := {
	"oil":"Each link raises damage, up to double at six. Your chains pay 3, 6 or 10 Scrap at four, five or six links. A kill adds one point to active Flow once per chain.",
	"water":"An Arc Mine stuns enemies in the pool. Fire creates cover, frost freezes the water and chemicals weaken armor. Step on a garden next to water to expand its reach.",
	"slime":"Fire makes burning sludge. Current stuns in pulses. Chemicals weaken armor. Freeze the sludge and shoot it to scatter shards.",
	"ice":"Fire melts ice into water. Electrify the puddle, or hit it with fire again to raise a steam cloud.",
	"shock":"Electricity overloads nearby metal, reverses flux fields and discharges healing stations. Shoot a blue transformer to set off a power surge.",
	"belt":"Shoot a tank at the intake to carry hazards down the belt. Shoot a toxic cloud to detonate it.",
	"heat":"Fire heats the plate instantly. Frost or electricity triggers a blast and disables it briefly.",
	"glass":"Explosions shatter the glass. Interrupt Crescendo by breaking a panel during a sonic attack.",
	"gravity":"Wells also pull in gas, fire and loose Scrap. Flux fields reverse the pull every two seconds.",
}


static func terrain_entries() -> Array:
	var entries := []
	for id in Stations.ITEMS.keys()+["exchange"]:
		var info := Stations.info(id)
		var price := "Free"
		var stats := [["Cost","0 Scrap"],["Uses","Once"],["Interact","E"]]
		var rows := []
		match id:
			"microchips","exchange":
				var gold: bool = id=="exchange"
				var cost := Run.Gold.PRICE if gold else Station.PRICE
				var reroll := Run.Gold.REROLL if gold else Station.REROLL
				price = "%d Scrap" % cost
				stats = [["Buy",price],["Reroll","%d Scrap" % reroll],["Purchases","One"]]
				rows = [
					["Stock","Choose one of three legendary chips at this rare gold machine." if gold else "Choose one of up to three microchips. If you buy Capacitor, pick the augment that gets the extra charge."],
					["Rerolls","Pay to refresh the offers before buying. Each reroll costs extra and leaves the machine open."],
					["Purchase","Buying a chip uses up this machine. Closing the menu keeps its current offers."]]
			"generator":
				rows = [["Overload","Cut power for the next wave. At most one working lamp stays on."],
					["Keep running","Add one option to the next chest. You still pick the usual number of chips. This option is available through round 47."]]
			"tuner":
				rows = [["Choose a color","Set the working lights on the next map piece to one color for a single round."],
					["Planning ahead","Pick a color that suits your build. Check the Lights tab for how each color affects you and your enemies."]]
			"vault":
				stats = [["Cost","0 Scrap"],["Standard","8 seconds"],["Corporate","60 seconds"]]
				rows = [["When to enter","Clear the wave, then choose one challenge before continuing."],
					["Standard vault","Defeat the guards and spend 8 seconds in the ring for a rare chip. Leaving pauses the timer."],
					["Corporate vault","Defeat three elites and stay inside for 60 seconds for a legendary chip. Healing stops inside. Leaving forfeits the reward."]]
			"beacon":
				rows = [["Summon an elite","After clearing a wave, activate the beacon before continuing to summon one Overseer."],
					["Reward","Defeat the Overseer to earn a rare chip. Win the fight to continue."]]
			"bounty":
				rows = [["Next round","Accept one challenge. Clear the next wave without dashing or finish in under 40 seconds to win a rare chip."],
					["Legendary contracts","Some boards offer a harder challenge for a legendary chip. Read the conditions before accepting. A failed contract still uses up the board."]]
			"fence":
				stats = [["Cost","0 Scrap"],["Sell one","+%d Scrap" % Station.SELL],["Uses","Repeatable"]]
				rows = [["Sell or fuse","Sell one copy or trade two same-color chips for a different chip of that color. Sold corrupted chips cannot drop again this run."],
					["Legendary fusion","Trade five same-color regular chips for a random legendary of that color, or three corrupted chips for a choice of three legendaries."],
					["Gold trade","Trade two legendaries for one of five new ones. Fusion consumes the chips you select."]]
			"rehab":
				price = "%d / %d Scrap" % [Station.SWAP,Station.UPGRADE]
				stats = [["Swap","%d Scrap" % Station.SWAP],["Upgrade","%d Scrap" % Station.UPGRADE],["Uses","Once"]]
				rows = [["Swap","Replace an installed augment with one of the offered alternatives. The replacement occupies the same slot."],
					["Upgrade","Reduce the selected augment's cooldown by 20% for this run. Each augment can be upgraded once."]]
			"workbench":
				price = "%d / %d Scrap" % [Station.UPGRADE,Station.LEVEL_THREE]
				stats = [["Level 2","%d Scrap" % Station.UPGRADE],["Level 3","%d Scrap" % Station.LEVEL_THREE],["Both levels","%d Scrap" % (Station.UPGRADE+Station.LEVEL_THREE)]]
				rows = [["Level 2","Reduce your equipped item's cooldown by 20% for this run."],
					["Level 3","Gain a second charge and an item-specific bonus. Buy both upgrades in order at the same bench or come back later."]]
			"slots":
				price = "%d Scrap" % Station.SPIN
				stats = [["Spin",price],["Jackpot","3%"],["Spins","One"]]
				rows = [["Prizes","Spin for a regular chip, a corrupted chip, a heal worth 35% of maximum health or an equipment level. If the prize is unavailable, receive 12 Scrap."],
					["Jackpot","A winning jackpot grants one random legendary chip. Each machine allows one spin."]]
		var words := price
		for pair in rows+stats:
			words += " "+pair[0]+" "+pair[1]
		entries.append({"id":id,"name":info[0],"caption":info[1],"price":price,"tag":"Special terrain","tint":Station.MINT if price=="Free" else Station.GOLD,"stats":stats,"effects":rows,"desc":words})
	for id in PAVEMENT:
		var item: Array = PAVEMENT[id]
		var rows := [["Interaction",item[3]],["Tactics",item[4]]]
		if id in REACTION_TIPS: rows.append(["Chain reactions",REACTION_TIPS[id]])
		entries.append({"id":id,"name":item[0],"price":item[2],"tag":"Street terrain","surface":true,
			"tint":Color(preload("res://scripts/map/terrain_paint.gd").COLORS[id]),
			"stats":[["Effect",item[1]],["Trigger",item[2]],["Location","City"]],
			"effects":rows,"desc":item[3]+" "+item[4]+" "+REACTION_TIPS.get(id,"")})
	return entries


static func synergy_entries() -> Array:
	var entries := []
	for hue in Run.Synergies.SYNERGIES:
		var data: Dictionary = Run.Synergies.SYNERGIES[hue]
		var words: String = data.sub+" "+" ".join(data.tiers)+" "+" ".join(data.text)
		for i in Run.Synergies.TIERS.size():
			words += " %d points %s" % [Run.Synergies.TIERS[i],Run.Synergies.TIER_NAMES[i]]
		entries.append({"id":hue,"name":data.title,"color":hue,"desc":words,"spectrum":data})
	return entries


static func district_entries() -> Array:
	var data := preload("res://scripts/run/districts.gd").DATA
	var entries := []
	for id in data:
		var info: Array = data[id]
		var found: bool = id in Run.discovered_districts
		var rows := [["Discovery","Each city round has a 5% chance to reveal a route. Listen for the hum and use E at the colored arrows."],
			["Travel","Unlock the entrance, clear the wave and enter before continuing. Use B beside an exit or chest. Up to two visits per run."]]
		if found:
			var event: Array = preload("res://scripts/run/district_event.gd").DATA[id]
			rows = [["Entry",info[4]],["Challenge",info[5]],[event[0],event[2]],["Reward",info[6]]]
			if id=="zero":
				rows.append(["Ghostline","When the city erased District 00, its architect saved one cell inside his chest. Every night he rides the black subway back to rebuild it."])
				rows.append(["The Architect","Leave the striped tiles before the lines close. Enter the safe block during Erasure. Deal 180 damage in four seconds during Rebuild to stun the Architect and double your damage."])
			if id=="zero" and not Run.ghost_riders.is_empty():
				rows.append(["Recovered fragment","The last train stops at 00:00."])
		entries.append({"id":id,"name":info[0] if found else "???   /   %02d" % (entries.size()+1),"found":found,
			"tint":info[1] if found else Color("988da7"),"art":info[3],"tag":"Hidden district","effects":rows,
			"stats":[["Route","%02d" % (entries.size()+1)],["Found","%d / 7" % Run.discovered_districts.size()],["Status","Visited" if found else "Hidden"]]})
	return entries


static func journal_entries() -> Array:
	var entries := []
	var known := Run.discovered_rooms
	for id in Rooms.ROOMS:
		var info: Array = Rooms.ROOMS[id]
		var found: bool = id in known
		var number := entries.size()+1
		var rows := [["Discovery","Explore new blocks and listen for a rising hum. Investigate unusual signs and objects with E. Use B beside an exit or chest."],
			["Tracking","Approach a hidden entrance to mark it on your minimap. Enter the room to reveal its name and reward here for future runs."]]
		if found:
			rows = [["Entry",info[6]],["Reward",info[7]],["Inside","Walk with WASD or click an action to approach the terminal. Press Esc to return to the city."]]
		entries.append({"id":id,"name":info[0] if found else "???   /   %02d" % number,"found":found,
			"tint":info[1] if found else Color("988da7"),"art":info[3],"tag":"Discovery journal","effects":rows,
			"stats":[["Room","%02d" % number],["Found","%d / %d" % [known.size(),Rooms.ROOMS.size()]],["Status","Visited" if found else "Hidden"]]})
	return entries
