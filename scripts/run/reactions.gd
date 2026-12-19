extends RefCounted
## Owned by the current street or arena. A chain follows its initiator through
## delayed barrels, surfaces and fields. No timers or nodes per floor tile.
const ISO := Vector2(1,2)
const DELAY := .20
const REACH := 8
const MAX_STEPS := 32
const MAX_QUEUE := 192
const MAX_FIELDS := 32
const TITLES := ["","","SPARK","CATALYST","VOLATILE","CRITICAL MASS","CHAIN REACTION"]
const BONUS := [1.,1.,1.10,1.25,1.40,1.60,2.]
const SCRAP := [0,0,0,0,3,6,10]
const LABELS := {"inferno":"Burning oil","melt":"Meltdown","steam":"Steam cloud",
	"napalm":"Napalm","current":"Electrocution","neuro":"Neuroshock","overload":"Overload",
	"freeze":"Flash freeze","brittle":"Brittle sludge","thermal":"Thermal shock",
	"contamination":"Contamination","corrosion":"Corrosive sludge","blight":"Blight",
	"bloom":"Bloom","gas":"Toxic cloud","detonation":"Gas explosion","shatter":"Shards",
	"pulse":"Healing pulse","fire":"Fire","chemical":"Chemical spill","toxic":"Poison gas",
	"well":"Gravity surge","push":"Kinetic blast","echo":"Spectral echo","redirect":"Flux reversal",
	"fuel":"Fuel spill","frost":"Frost leak","relay":"Conveyor","barrel":"Barrel",
	"arc":"Electric arc","surge":"Power surge","discharge":"Grid overload"}
const ELEMENT := {"red":"fire","blue":"frost","green":"growth","orange":"push","purple":"well","pink":"echo"}
const SPREAD := {"inferno":"fire","napalm":"fire","freeze":"frost","contamination":"chemical",
	"corrosion":"chemical","thermal":"blast","blight":"toxic","bloom":"growth","overload":"electric"}
const MOVEABLE := ["fire","chemical","toxic","fuel","frost"]
const PROTECTED := ["rail","vent","hole"]
var street
var queue := []
var active := {}
var fields := []
var flashes := []
var open := {}
var next_id := 0
var visible_chain := {}
var notice_until := 0.
var epoch := 0
var boss_cd := 0.
var field_tick := 0.


func _init(owner):
	street = owner


func combat() -> bool:
	return street.director!=null and street.director.phase==street.director.Phase.FIGHT


func begin(key: Vector2i, credit: bool) -> Dictionary:
	next_id += 1
	return {"id":next_id,"epoch":epoch,"origin":key,"credit":credit and (not street.director or combat()),"count":0,"seen":{},
		"pending":0,"due":0.,"paid":false,"flow":false,"at":Vector2.ZERO,"lift":0.}


func valid(chain: Dictionary,key: Vector2i) -> bool:
	if not chain or chain.epoch!=epoch or chain.count>=MAX_STEPS: return false
	var offset: Vector2i = (key-chain.origin).abs()
	return offset.x+offset.y<=REACH


func step(chain: Dictionary, key: Vector2i, token: String, lift: float) -> bool:
	if not valid(chain,key): return false
	var stamp := str(key)+token
	if chain.seen.has(stamp): return false
	chain.seen[stamp] = true
	chain.count += 1
	chain.multiplier = mult(chain)
	chain.at = street.world_center(key)
	chain.lift = lift
	chain.due = street.clock+.48
	if chain.credit and not chain.paid:
		open[chain.id] = chain
		if combat() and chain.count in [2,4,6]:
			var p = street.director._player()
			if p and p.get("sfx"): p.sfx.cue("critical_hit",.22,.85+.09*chain.count)
		if chain.count>=2 and (not visible_chain or street.clock>=notice_until or chain.count>=visible_chain.count):
			visible_chain = chain
			notice_until = street.clock+1.35
	return true


static func mult(chain: Dictionary) -> float:
	return BONUS[mini(6,chain.get("count",0))]


func settle(force := false):
	for chain in open.values():
		if not force and (chain.pending>0 or chain.due>street.clock): continue
		if not force and fields.any(func(z): return is_same(z.chain,chain) and z.velocity.length_squared()>1.): continue
		open.erase(chain.id)
		if chain.paid: continue
		chain.paid = true
		if not combat(): continue
		var amount: int = SCRAP[mini(6,chain.count)]
		if amount>0:
			var run = street.get_node("/root/Run")
			run.scrap += amount
			run.scrap_collected.emit(amount)
			chain.reward = amount
			visible_chain = chain
			notice_until = street.clock+1.35


func reset():
	epoch += 1
	for z in fields: stop_source(z)
	open.clear()
	queue.clear()
	fields.clear()
	flashes.clear()
	for t in active.values(): restore(t)
	active.clear()
	visible_chain = {}
	boss_cd = 0.
	field_tick = 0.


func restore(t: Dictionary):
	t.kind = t.original
	for prop in ["original","reaction","expires","chain","current_chain","next_pulse","heated_until"]:
		t.erase(prop)
	t.burn = 0.
	t.charge = 0.
	t.heat = 0.
	street.revision += 1


func change(t: Dictionary, reaction: String, chain: Dictionary, duration: float, kind := "") -> bool:
	if t.get("reaction","")==reaction or not step(chain,t.key,reaction,t.lift): return false
	if not t.has("original"): t.original = t.kind
	t.kind = kind if kind!="" else t.original
	t.reaction = reaction
	t.chain = chain
	t.expires = street.clock+duration
	t.next_pulse = street.clock
	t.erase("heated_until")
	t.erase("current_chain")
	t.burn = 0.
	t.charge = 0.
	t.heat = 0.
	active[t.key] = t
	street.revision += 1
	return true


func flash(pos: Vector2, lift: float, kind: String, radius := 158.):
	if flashes.size()>=18: flashes.pop_front()
	flashes.append({"pos":pos-Vector2.DOWN*lift,"kind":kind,"radius":radius,"start":street.clock})


func enqueue(key: Vector2i, element: String, lift: float, chain: Dictionary, delay := DELAY):
	if queue.size()>=MAX_QUEUE or not valid(chain,key): return
	var mark := str(key)+"@"+element
	if chain.seen.has(mark): return
	chain.seen[mark] = true
	chain.pending += 1
	queue.append([street.clock+delay,key,element,lift,chain])


func spread(t: Dictionary, element: String, chain: Dictionary, delay := DELAY):
	for direction in street.NEIGHBORS:
		var key: Vector2i = t.key+direction
		var next: Dictionary = street.tiles.get(key,{})
		if next and next.lift==t.lift:
			enqueue(key,element,t.lift,chain,delay)


func radiate(t: Dictionary,chain: Dictionary):
	for dir in street.NEIGHBORS:
		var next: Dictionary = street.tiles.get(t.key+dir,{})
		if next and t.lift==next.lift and next.kind in ["ice","oil","slime"]:
			enqueue(next.key,"fire",t.lift,chain)
	ignite_clouds(street.world_center(t.key),t.lift,157.,chain)


func react(t: Dictionary, element: String, chain: Dictionary):
	if not t or not valid(chain,t.key) or t.kind in PROTECTED: return
	var pos: Vector2 = street.world_center(t.key)
	var old: String = t.get("reaction","")
	if element=="frost" and t.burn>street.clock:
		enqueue(t.key,"quench",t.lift,chain,.32)
		return
	if element=="quench" and t.burn>street.clock:
		if change(t,"steam",chain,5.,"steam"): flash(pos,t.lift,"steam")
		return
	if old=="brittle" and element in ["impact","blast","fire","push"]:
		if change(t,"shatter",chain,5.,"ice"):
			burst(pos,t.lift,"shatter",230.,46.,chain)
		return
	if old in ["thermal","shatter","overload"]: return
	if t.kind=="flux" and element=="fire" and arena_boss("rgb01"):
		element = "electric"
	if t.kind in ["belt","flux","gravity"] and element in MOVEABLE:
		relay(t,element,chain)
		return
	if t.kind=="flux" and element in ["electric","blast","push"]:
		if change(t,"redirect",chain,6.): flash(pos,t.lift,"redirect")
		return
	var reaction := ""
	var replacement := ""
	var duration := 7.
	match element:
		"fire":
			match t.kind:
				"oil":
					if t.burn>street.clock: return
					reaction = "inferno"
					duration = 5.
				"ice":
					reaction = "melt"
					replacement = "water"
				"water":
					reaction = "steam"
					replacement = "steam"
					duration = 5.
				"slime": reaction = "napalm"
				"heat":
					if t.heat>=1. or not step(chain,t.key,"heat",t.lift): return
					t.heat = 1.
					t.chain = chain
					t.heated_until = street.clock+2.
					radiate(t,chain)
					return
				"glass": reaction = "shatter"
		"electric":
			match t.kind:
				"water","shock":
					street.conduct(t.key,chain)
					return
				"slime": reaction = "neuro"
				"heat": reaction = "overload"
				"clinic": reaction = "pulse"
				"glass": return
		"frost":
			match t.kind:
				"water":
					reaction = "freeze"
					replacement = "ice"
				"slime":
					reaction = "brittle"
					replacement = "ice"
				"heat": reaction = "thermal"
		"chemical","toxic":
			match t.kind:
				"water": reaction = "contamination"
				"slime": reaction = "corrosion"
				"heat": reaction = "corrosion"
				"garden": reaction = "blight"
		"growth","water":
			if t.kind=="garden": reaction = "bloom"
			elif element=="growth" and t.kind=="slime": reaction = "blight"
		"fuel":
			if t.kind in ["oil","slime"]: react(t,"fire",chain)
			return
		"blast","push":
			if t.kind=="glass": reaction = "shatter"
			elif t.kind=="oil": react(t,"fire",chain)
	if not reaction or not change(t,reaction,chain,duration,replacement): return
	flash(pos,t.lift,reaction)
	match reaction:
		"inferno","napalm":
			t.burn = street.clock+(4. if reaction=="inferno" else 7.)
			if street.director and not street.director.arena: street.director.life.blast(pos,105.,t.lift)
			ignite_clouds(pos,t.lift,163.,chain)
		"melt":
			spread(t,"water",chain)
			if t.get("wired",false): enqueue(t.key,"electric",t.lift,chain)
		"blight":
			add_field(pos,t.lift,"blight",222.,duration,chain)
		"freeze":
			burst(pos,t.lift,"freeze",157.,12.,chain)
		"overload","thermal","shatter":
			burst(pos,t.lift,reaction,286.,56.,chain)
			if reaction=="thermal": t.erase("heated_until")
			if reaction=="shatter": interrupt("crescendo",chain)
		"pulse":
			var rider = street.director._player() if street.director else null
			if rider and within(rider,pos,t.lift,435.): rider.heal(rider.max_health*.25)
			flash(pos,t.lift,reaction,435.)
	if SPREAD.has(reaction):
		spread(t,SPREAD[reaction],chain,.32 if reaction=="inferno" else DELAY)


func within(actor, pos: Vector2, lift: float, r: float) -> bool:
	return is_instance_valid(actor) and actor.get("dead")!=true and absf(actor.height-lift)<24. and ((actor.global_position-pos)*ISO).length_squared()<=r*r


func targets() -> Array:
	if not combat(): return []
	var actors: Array = street.get_tree().get_nodes_in_group("npc").filter(func(n): return n.get("height")!=null and n.get_world_2d()==street.get_world_2d())
	var p = street.director._player()
	if p and not p._vaulting and p.thrust_time<=0.: actors.append(p)
	return actors


func deal(actor, kind: String, power: float, chain: Dictionary, dir := Vector2.ZERO):
	if actor.dead or not actor.has_method("hit"): return
	var player: bool = actor.is_in_group("player")
	var boss: bool = actor.get("is_boss")==true or actor.get("boss_id")!=null
	var crack := false
	if not player:
		if kind in ["current","neuro","freeze","frost"] and "frozen_time" in actor:
			var hold := 1.65 if kind=="freeze" else (.46 if kind in ["neuro","frost"] else .22)
			actor.frozen_time = maxf(actor.frozen_time,hold*(.2 if boss else (.55 if actor.get("is_elite")==true else 1.)))
		if kind in ["corrosion","contamination","chemical"] and "armor_break_timer" in actor:
			crack = actor.armor_break_timer<=0.
			actor.armor_break_timer = maxf(actor.armor_break_timer,2.)
			if "weak_timer" in actor: actor.weak_timer = maxf(actor.weak_timer,2.)
		if kind in ["blight","toxic"] and "stasis_timer" in actor and not boss:
			actor.stasis_timer = maxf(actor.stasis_timer,.5)
		if kind in ["push","thermal","overload","detonation"] and actor.has_method("stagger"):
			actor.stagger(.08 if boss else .36,dir*(80. if boss else 460.))
	if power<=0.: return
	var info := {"kind":"hazard","source_name":LABELS.get(kind,kind.capitalize()),"environment":true,
		"player":not player and chain.get("credit",false),"chain":chain}
	info.impact = kind
	if crack: info.crack = true
	if player and kind in ["toxic","blight","contamination","corrosion","chemical"] and actor.has_method("poison_immune") and actor.poison_immune(): return
	if kind in ["current","neuro","overload","discharge","arc"]: info.electric = not player
	if kind in ["inferno","fire","napalm","detonation","thermal","heat"]: info.incendiary = true
	var hit := power*(.35 if player else mult(chain))
	if info.player and street.director and street.director.mutations.amplified(actor.global_position): hit *= 1.5
	actor.hit(hit,actor.global_position-Vector2.DOWN*(actor.height+72.),dir,info)


func burst(pos: Vector2,lift: float,kind: String,radius: float,damage: float,chain: Dictionary):
	if chain.get("credit",false) and street.is_inside_tree():
		var rider = street.get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets") and rider.sets.pair(10):
			radius *= 1.15
			damage *= rider.sets.reaction_mult()
	flash(pos,lift,kind,radius)
	for actor in targets():
		if within(actor,pos,lift,radius):
			deal(actor,kind,damage,chain,pos.direction_to(actor.global_position))
	if kind in ["thermal","overload","detonation","push"] and combat():
		preload("res://scripts/effects/barrel_burst.gd").damage_barrels(street,pos,radius,lift,damage,chain.credit,chain)


func contact(actor,t: Dictionary):
	var kind: String = t.get("reaction","")
	var strength: float = street.damage(t)
	if t.charge>street.clock: kind = "current"
	elif t.burn>street.clock and kind!="napalm": kind = "inferno"
	elif kind in ["contamination","corrosion"]: strength = 7.
	elif kind=="neuro" and street.clock>=t.next_pulse: strength = 12.
	elif t.heat>=1.: kind = "heat"
	if strength>0.:
		deal(actor,kind,strength,t.get("current_chain" if kind=="current" else "chain",{}))


func advance(delta: float):
	for i in range(queue.size()-1,-1,-1):
		if i>=queue.size(): break # A winning blast can clear the arena mid-tick.
		var item: Array = queue[i]
		if street.clock<item[0]: continue
		queue.remove_at(i)
		var chain: Dictionary = item[4]
		chain.pending -= 1
		var t: Dictionary = street.tiles.get(item[1],{})
		if t and t.lift==item[3]:
			react(t,item[2],chain)
	for key in active.keys():
		var t: Dictionary = active[key]
		if not is_same(t,street.tiles.get(key)):
			active.erase(key)
		elif street.clock>=t.expires:
			restore(t)
			active.erase(key)
		elif t.reaction=="neuro" and street.clock>=t.next_pulse+.3:
			t.next_pulse = street.clock+.9
		elif t.reaction=="bloom" and combat():
			var p = street.director._player()
			if p and within(p,street.world_center(key),t.lift,365.) and street.world_key(p.global_position)!=key:
				p.heal(p.max_health*.05*delta)
	while flashes and street.clock-flashes[0].start>.66: flashes.pop_front()
	if fields: update_fields(delta)
	if open: settle()
	if visible_chain and street.clock>=notice_until: visible_chain = {}


# Small, local searches keep a reaction independent of the size of the city.
func nearby(pos: Vector2, lift: float, radius: float) -> Array:
	var center: Vector2i = street.world_key(pos)
	var reach := ceili(radius/217.8)+1
	var result := []
	for x in range(-reach,reach+1):
		for y in range(-reach,reach+1):
			var t: Dictionary = street.tiles.get(center+Vector2i(x,y),{})
			if t and absf(t.lift-lift)<12. and ((street.world_center(t.key)-pos)*ISO).length_squared()<=radius*radius:
				result.append(t)
	return result


func area(pos: Vector2,lift: float,radius: float,element: String,chain: Dictionary):
	if element in ["fire","blast"]: ignite_clouds(pos,lift,radius,chain)
	if element in ["toxic","fuel"]:
		for t in nearby(pos,lift,radius):
			if t.burn>street.clock or t.heat>=1.:
				ignite_clouds(pos,lift,radius,chain)
				break
	if element=="frost":
		for zone in fields:
			if zone.kind=="fire" and absf(zone.lift-lift)<12. and ((zone.pos-pos)*ISO).length()<=radius:
				zone.until = street.clock
				stop_source(zone)
	for t in nearby(pos,lift,radius):
		react(t,element,chain)


func add_field(pos: Vector2,lift: float,kind: String,radius: float,seconds: float,chain: Dictionary,source = null):
	if fields.size()>=MAX_FIELDS: stop_source(fields.pop_front())
	fields.append({"pos":pos,"lift":lift,"kind":kind,"radius":radius,"until":street.clock+seconds,
		"chain":chain,"source":source,"last":street.world_key(pos),"velocity":Vector2.ZERO})


func stop_source(zone: Dictionary):
	if is_instance_valid(zone.source):
		zone.source.duration = 0.
		zone.source.queue_free()


func shoot_cloud(shot,point: Vector2):
	for z in fields:
		if z.kind not in ["toxic","fuel"] or shot.height<z.lift or shot.height-z.lift>155.: continue
		if ((z.pos-point)*ISO).length()<=z.radius*.7:
			ignite_clouds(point,z.lift,8.,begin(street.world_key(point),shot.info.get("player",false)))
			return
	var boss = arena_boss("toxolotl")
	if not boss or not boss.arcade: return
	for z in boss.arcade.zones:
		if z.kind!="acid": continue
		var lift := 54. if z.upper else 0.
		if shot.height>=lift and shot.height-lift<=155. and ((street.world_center(z.tile)-point)*ISO).length()<=105.:
			ignite_clouds(point,lift,8.,begin(z.tile,shot.info.get("player",false)))
			return


func ignite_clouds(pos: Vector2,lift: float,radius: float,chain: Dictionary):
	for zone in fields.duplicate():
		if zone.kind not in ["toxic","fuel"] or not fields.has(zone) or zone.until<=street.clock or absf(zone.lift-lift)>=12.: continue
		if ((zone.pos-pos)*ISO).length()>radius+zone.radius*.7: continue
		var key: Vector2i = street.world_key(zone.pos)
		if not step(chain,key,"gas"+str(zone.pos),lift): continue
		fields.erase(zone)
		stop_source(zone)
		burst(zone.pos,lift,"detonation",zone.radius+150.,85.,chain)
		for t in nearby(zone.pos,lift,zone.radius+90.): enqueue(t.key,"fire",lift,chain)
		ignite_clouds(zone.pos,lift,zone.radius+100.,chain)
	var boss = arena_boss("toxolotl")
	if boss and boss.arcade:
		for zone in boss.arcade.zones.duplicate():
			if zone.kind!="acid" or zone.upper!=(lift>27.): continue
			var center: Vector2 = street.world_center(zone.tile)
			if ((center-pos)*ISO).length()>radius+105.: continue
			if step(chain,zone.tile,"acid",lift):
				boss.arcade.zones.erase(zone)
				burst(center,lift,"detonation",300.,85.,chain)


func leak(pos: Vector2,lift: float,kind: String,credit: bool):
	if kind in ["drum","transformer"] or not combat(): return
	var chain := begin(street.world_key(pos),credit)
	add_field(pos,lift,kind,164.,5.,chain)
	area(pos,lift,180.,kind,chain)


func barrel(fx, pos: Vector2,chain: Dictionary) -> Dictionary:
	var key: Vector2i = street.world_key(pos)
	if not chain: chain = begin(key,fx.player_credit)
	if not step(chain,key,"barrel"+str(fx.get_instance_id()),fx.lift): return {}
	var element: String = {"drum":"push","fuel":"fire","transformer":"electric"}.get(fx.kind,fx.kind)
	if fx.kind=="transformer": flash(pos,fx.lift,"overload",fx.radius)
	if fx.kind in ["toxic","fire"]:
		add_field(pos,fx.lift,fx.kind,fx.radius,fx.duration,chain,fx)
	area(pos,fx.lift,fx.radius+80.,element,chain)
	if fx.kind=="fuel":
		# Four smaller fires at the blast perimeter. Do not bridge floors.
		for dir in street.NEIGHBORS:
			var spot: Vector2 = street.world_center(key+dir)
			var match_floor: Array = street.CB.WalkableScript.level_height(street.get_tree(),spot)
			if absf(match_floor[0]-fx.lift)<12.:
				add_field(spot,fx.lift,"fire",110.,3.,chain)
	return chain


func lamp(pos: Vector2,lift: float,hue: String,credit: bool):
	if not combat() or not ELEMENT.has(hue): return
	var key: Vector2i = street.world_key(pos)
	var chain := begin(key,credit)
	var element: String = ELEMENT[hue]
	step(chain,key,"lamp",lift)
	flash(pos,lift,element,350.)
	if element=="push":
		area(pos,lift,365.,"push",chain)
		burst(pos,lift,"push",365.,21.,chain)
	elif element=="well":
		add_field(pos,lift,"well",435.,3.,chain)
	elif element=="echo":
		for t in nearby(pos,lift,480.):
			var kind: String = t.get("reaction","")
			if t.charge>street.clock: kind = "current"
			if not kind or not step(chain,t.key,"echo",lift): continue
			var at: Vector2 = street.world_center(t.key)
			if kind in ["bloom","pulse"]:
				var p = street.director._player()
				if p and within(p,at,lift,365.): p.heal(p.max_health*.15)
			else:
				burst(at,lift,kind,235.,32.,chain)
			spread(t,SPREAD.get(kind,"electric" if kind=="current" else "blast"),chain)
		for zone in fields.duplicate():
			if absf(zone.lift-lift)<12. and ((zone.pos-pos)*ISO).length()<480.:
				if step(chain,street.world_key(zone.pos),"echo field",lift):
					add_field(zone.pos,lift,zone.kind,zone.radius*1.2,2.,chain)
	else:
		area(pos,lift,390.,element,chain)
		if element=="fire": add_field(pos,lift,"fire",190.,2.5,chain)
		if element=="frost":
			for actor in targets():
				if not actor.is_in_group("player") and within(actor,pos,lift,255.): deal(actor,"freeze",0.,chain)
		if element=="growth" and chain.count==1:
			add_field(pos,lift,"bloom",205.,4.,chain)
	# The dance floor maps the live lamp colour to the nearest bank of tiles.
	if arena_boss("prism"):
		var banks := nearby(pos,lift,1050.)
		if banks:
			banks.sort_custom(func(a,b): return (street.world_center(a.key)-pos).length_squared()<(street.world_center(b.key)-pos).length_squared())
			var tile: Dictionary = banks[0]
			match hue:
				"red":
					if tile.kind=="ice": react(tile,"fire",chain)
					add_field(street.world_center(tile.key),lift,"fire",210.,4.,chain)
				"blue":
					if tile.kind=="water": react(tile,"frost",chain)
					burst(street.world_center(tile.key),lift,"freeze",250.,16.,chain)
				"pink","purple":
					street.conduct(tile.key,chain)


func relay(t: Dictionary,element: String,chain: Dictionary):
	if not step(chain,t.key,"carry",t.lift): return
	var pos: Vector2 = street.world_center(t.key)
	add_field(pos,t.lift,element,130.,2.2,chain)
	flash(pos,t.lift,"relay" if t.kind=="belt" else "redirect")
	if t.kind=="belt":
		enqueue(t.key+t.axis,element,t.lift,chain,.42)
	else:
		spread(t,element,chain)


func update_fields(delta: float):
	field_tick -= delta
	var pulse := field_tick<=0.
	if pulse: field_tick += .42
	var actors := targets() if pulse else []
	for z in fields.duplicate():
		if z.until<=street.clock or not fields.has(z):
			fields.erase(z)
			continue
		if z.kind=="well":
			for actor in actors:
				pull(actor,z.pos,z.lift,z.radius,1.)
			for gas in fields:
				if gas.kind in MOVEABLE and absf(gas.lift-z.lift)<12. and ((gas.pos-z.pos)*ISO).length()<z.radius:
					gas.velocity = (z.pos-gas.pos).limit_length(75.)*4.
			continue
		var t: Dictionary = street.at(z.pos,z.lift)
		if t and t.kind=="belt": z.velocity = street.center(t.axis).normalized()*260.
		elif t and t.kind in ["gravity","flux"]:
			z.velocity = (street.world_center(t.key)-z.pos).limit_length(50.)*4.*street.polarity(t)
		if z.velocity!=Vector2.ZERO:
			var next: Vector2 = z.pos+z.velocity*delta
			var floor_data: Array = street.CB.WalkableScript.level_height(street.get_tree(),next)
			if absf(floor_data[0]-z.lift)>12.: z.velocity = Vector2.ZERO
			else:
				z.pos = next
				if not t or t.kind!="belt": z.velocity = z.velocity.move_toward(Vector2.ZERO,240.*delta)
				if is_instance_valid(z.source): z.source.global_position = z.pos-Vector2.DOWN*z.lift
		if not pulse: continue
		var key: Vector2i = street.world_key(z.pos)
		if key!=z.last:
			z.last = key
			if t: react(t,z.kind,z.chain)
			if z.kind=="fire": ignite_clouds(z.pos,z.lift,z.radius,z.chain)
		# Full barrel clouds already apply their own periodic damage.
		if is_instance_valid(z.source): continue
		for actor in actors:
			if within(actor,z.pos,z.lift,z.radius):
				if z.kind=="bloom":
					if actor.is_in_group("player"): actor.heal(actor.max_health*.02)
				else:
					deal(actor,z.kind,0. if z.kind=="fuel" else 6.,z.chain)


func pull(actor,pos: Vector2,lift: float,radius: float,sign_value: float):
	if not within(actor,pos,lift,radius) or not actor.has_method("_can_step") or actor.get("boss_id")!=null or actor.get("is_boss")==true: return
	var offset: Vector2 = (pos-actor.global_position).limit_length(66.)*sign_value
	if actor._can_step(offset):
		actor.move_and_collide(offset)
		actor._update_height()


func attract(t: Dictionary,actors: Array,loose: Array):
	var pos: Vector2 = street.world_center(t.key)
	var sign_value: float = street.polarity(t)
	for z in fields:
		if absf(z.lift-t.lift)<12. and z.kind in MOVEABLE and ((z.pos-pos)*ISO).length()<=395.:
			z.velocity = z.pos.direction_to(pos)*sign_value*285.
	for actor in actors:
		if actor.get("_vaulting")==true or actor.get("height")==null: continue
		if street.world_key(actor.global_position)!=t.key:
			pull(actor,pos,t.lift,325.,sign_value)
	for item in loose:
		if absf(item.lift-t.lift)<12. and ((item.global_position-pos)*ISO).length()<=350.:
			var next: Vector2 = item.global_position+(pos-item.global_position).limit_length(40.)*sign_value
			if absf(street.CB.WalkableScript.level_height(street.get_tree(),next)[0]-item.lift)<12.:
				item.global_position = next


func arena_boss(id: String):
	if not combat() or not street.director.arena: return null
	for actor in street.director.alive:
		if is_instance_valid(actor) and actor.get("boss_id")==id and not actor.dead: return actor
	return null


func short_circuit(mask: Array) -> bool:
	if street.clock<boss_cd or not arena_boss("madame_static"): return false
	for key in mask:
		var tile: Dictionary = street.tiles.get(key,{})
		if tile.get("kind")!="water": continue
		var chain := begin(key,false)
		street.conduct(key,chain)
		flash(street.world_center(key),tile.lift,"current",236.)
		interrupt("madame_static",chain)
		return true
	return false


func redirect_mortar(boss,endpoint: Vector2) -> bool:
	for t in active.values():
		if t.reaction!="redirect" or absf(t.lift-boss.height)>=12.: continue
		var pos: Vector2 = street.world_center(t.key)
		var closest := Geometry2D.get_closest_point_to_segment(pos*ISO,boss.global_position*ISO,endpoint*ISO)
		if closest.distance_to(pos*ISO)>345.: continue
		flash(pos,t.lift,"redirect",330.)
		flash(boss.global_position,boss.height,"discharge",175.)
		deal(boss,"redirect",52.,t.chain)
		return true
	return false


func interrupt(id: String,chain: Dictionary):
	if street.clock<boss_cd: return
	var boss = arena_boss(id)
	if not boss or not boss.arcade: return
	if id=="crescendo":
		boss.arcade.expose(1.1,1.25)
	elif id=="madame_static":
		boss.arcade._finish("mute",1.15)
	else: return
	boss_cd = street.clock+4.
	flash(boss.global_position,boss.height,"discharge",260.)
	deal(boss,"discharge",55.,chain)
