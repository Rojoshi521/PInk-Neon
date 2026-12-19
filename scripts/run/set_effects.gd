extends "res://scripts/run/set_fields.gd"
## Per-rider events. Only real inputs generate extra shots, casts or moves.
var enabled := false
var generation := -1
var counts := {}
var bank := 0.
var stand := 0.
var saves := 0
var boss_damage := 0.
var gun_charge := 0.
var heat := 0
var dash_steal := 0
var dodges := 0
var dodged := false
var shots := 0
var reloads := 0
var loops := 0
var kills := 0
var recent := []
var sprint := 0.
var supersonic := false
var ghosted := []
var hit_at := {}
var lamp
var last_hue := ""
var lit := 0.
var last_spell := ""
var extra_area := false
var casting := false
var next_tick := 0.
var converting := false
var demolition := 0
var hunt_warning := 0.
var bounty := ""
var hunter_clock := 0.
var hud


func _ready():
	p = get_parent()
	top_level = true
	global_position = Vector2.ZERO
	z_index = 21
	z_as_relative = false
	material = preload("res://scripts/effects/effect_pool.gd").shared_material(true)
	p.flow.completed.connect(moved)
	Run.chips_changed.connect(sync)
	hud = preload("res://scripts/run/set_hud.gd").new()
	add_child(hud)
	sync()


func sync():
	if generation!=Run.set_run:
		generation = Run.set_run
		counts = {}
		time = 0.
		next_tick = 0.
		stand = 0.
		kills = 0
		bank = 0.
		loops = 0
		shots = 0
		reloads = 0
		bounty = ""
		hunter = null
		hunt_warning = 0.
		reset_fields()
	for n in counts:
		var now: int = Run.set_counts.get(n,0)
		if counts[n]<=now: continue
		fields = fields.filter(func(f):return f.num!=n)
		echoes = echoes.filter(func(e):return e[3]!=n)
		for victim in victims.values():
			for status in victim.keys():
				if victim[status][3]==n and not (n==31 and now==2): victim.erase(status)
		match n:
			2: marked.clear()
			3: bank = 0.
			4: shots = 0
			5: decoy = {}
			6: loops = 0
			7: ready_rail = false
			8: dash_steal = 0
			12: heat = 0
			14: dodges = 0; blades = 0.
			16: reloads = 0
			15: weak.clear()
			17: stop_sprint()
			20: last_spell = ""
			21: plates.clear()
			23:
				kills = 0
				for i in 4: timers.erase("snack"+str(i))
			24: cores.clear()
			25: infusion = ""
			27: extra_area = false
			30: gun_charge = 0.
			31:
				if now<2: bleeding.clear()
			33: recent.clear()
			35:
				if stand>0.: stand = 0.; p._fatal()
	counts = Run.set_counts.duplicate()
	enabled = counts.values().any(func(v):return v>=2)
	if not enabled: reset_fields()
	signature = Run.character if full(14) else ""
	if signature=="highscore" and wing==Vector2.ZERO: wing = p.global_position
	set_physics_process(enabled)
	queue_redraw()


func full(n: int) -> bool:
	return counts.get(n,0)==3


func pair(n: int) -> bool:
	return counts.get(n,0)>=2


func reset_fields():
	stop_sprint()
	for list in [fields,echoes,marked,recent,plates]: list.clear()
	for dict in [timers,hit_at,weak,victims,bleeding,cores]: dict.clear()
	decoy = {}
	blades = 0.
	still = 0.
	dodges = 0
	saves = 0
	lamp = null
	last_hue = ""
	lit = 0.
	dash_steal = 0
	infusion = ""
	ready_rail = false
	extra_area = false
	heat = 0
	gun_charge = 0.
	last_spell = ""
	wing = p.global_position


func begin_round():
	reset_fields()
	if pair(14): p.flow._change(2,"Signature")
	if full(36) and Run.hunt_due>0 and Run.hunt_due-Run.round_num in [0,1]:
		hunt_warning = time+6.


func finish_round():
	if stand>0.:
		if saves>=5 or boss_damage>=1.: survive()
		else: fail_stand()
	reset_fields()
	hunt_warning = 0.
	hunter = null
	queue_redraw()


func fatal() -> bool:
	if not full(35) or Run.death_wish_used: return false
	Run.death_wish_used = true
	stand = 5.
	saves = 0
	boss_damage = 0.
	p.health = 1.
	p._say("FINAL TRANSMISSION","red")
	return true


func survive():
	stand = 0.
	p.health = .35*p.max_health
	p.invulnerable = maxf(p.invulnerable,1.)
	p._say("SIGNAL RESTORED","green")


func fail_stand():
	stand = 0.
	p.health = 0.
	p._go_down()


func damage_dealt(n,amount: float,info: Dictionary):
	if stand>0. and boss(n):
		boss_damage += amount/maxf(1.,n.max_health*.1)
		if boss_damage>=1.: survive()
	if not info.has("weapon") and not info.has("infusion"): return
	if pair(31) and info.get("crit",false): dot(n,"bleed",6.,31)
	if cores.has(1): dot(n,"venom",9.,24)
	var hue: String = info.get("infusion","")
	match hue:
		"pink": echoes.append([time+.25,n,amount*.4,info.get("chip_set",25)])
		"red": dot(n,"burn",10.,25)
		"orange":
			if not boss(n) and n.has_method("stagger"): n.stagger(.16,p.global_position.direction_to(n.global_position)*360.)
		"purple":
			if trigger("pull",.35):
				pulse(25,n.global_position,n.height,294.)
				for other in foes():
					if other!=n and near(other,n.global_position,n.height,294.) and not boss(other) and other.has_method("stagger"):
						other.stagger(.2,other.global_position.direction_to(n.global_position)*460.)
		"blue":
			if "frozen_time" in n and not boss(n) and trigger("frost",.85): n.frozen_time = maxf(n.frozen_time,.52)
		"green":
			dot(n,"poison",7.,25)
			p.heal(amount*.04)


func outgoing(n,amount: float,info: Dictionary) -> float:
	if pair(15) and n.health>=n.max_health: amount *= 1.15
	if pair(2) and info.get("dash",false): amount *= 1.25
	if not info.has("weapon"): return amount
	if full(1) and n.get_meta("blind_until",0.)>time and n.get_meta("blind_crit",false):
		n.set_meta("blind_crit",false)
		if not info.get("crit",false):
			info.crit = true
			amount *= p.crit_multiplier*Run.mult("crit_dmg")
	if weak.has(n) and weak_point(n).distance_to(info.get("set_aim",Vector2.INF))<38.:
		weak.erase(n)
		amount *= 3.
		info.weak_point = true
		if n.has_method("stagger"): n.stagger(.12 if boss(n) else .6)
		pulse(15,n.global_position,n.height,110.)
	return amount


func weak_point(n) -> Vector2:
	return n.global_position-Vector2.DOWN*n.height+weak[n]


func wounded():
	dodges = 0
	heat = 0


func dodge():
	if signature!="volt" or dodged: return
	dodged = true
	dodges += 1
	if dodges>=3:
		dodges = 0
		blades = time+8.


func absorb(amount: float):
	if not full(30): return
	gun_charge += amount
	if gun_charge<50.: return
	var target = closest(p.global_position,p.height,1900.)
	if target:
		while gun_charge>=50.:
			gun_charge -= 50.
			field(30,target.global_position,target.height,.34,56.).target = target
		pulse(30,p.global_position,p.height,125.)


func broken():
	if full(8): arm("steal",3.)
	if pair(5): arm("escape",3.)
	if full(5) and trigger("decoy",15.):
		decoy = field(5,p.global_position,p.height,4.,870.,1)


func hit_health():
	if full(3) and bank>0. and p.health>0. and p.health<p.max_health*.25:
		p.health = minf(p.max_health,p.health+bank)
		bank = 0.
		pulse(3,p.global_position,p.height,155.)


func overflow(amount: float):
	if converting or amount<=0.: return
	if full(3): bank = minf(bank+amount,p.max_health*.4)
	if full(29):
		converting = true
		p.restore_shield(amount)
		converting = false


func light_entered(source,dt: float):
	var hue: String = source.colour
	if full(25):
		infusion = hue
		arm("infused",6.)
	if not is_same(source,lamp) or last_hue!=hue:
		if last_hue and hue!=last_hue and pair(13):
			p.exposure *= .8
			if full(13) and active("link") and is_instance_valid(lamp) and lamp!=source and not lamp.destroyed:
				var f := field(13,lamp.global_position+Vector2.DOWN*lamp.mount_lift,lamp.mount_lift,3.,60.,3)
				f.b = source.global_position+Vector2.DOWN*source.mount_lift
				f.hue = hue
		lamp = source
		last_hue = hue
	arm("link",4.)
	lit += dt
	if lit>=3. and full(9) and trigger("garden",15.):
		field(9,p.global_position,p.height,8.,234.,1)


func light_exit():
	lit = 0.
	if pair(26): p.restore_shield(10.)
	if full(26):
		var tangent: Vector2 = p.velocity.normalized().orthogonal() if p.velocity.length()>1. else Vector2.RIGHT
		var f := field(26,p.global_position-tangent*175.,p.height,5.,350.,5)
		f.b = p.global_position+tangent*175.
		f.hue = last_hue if last_hue else "pink"


func breaking(light):
	if not full(1) or not light.is_lit(): return
	for n in foes():
		if light.covers(n.global_position,n.height):
			n.set_meta("blind_until",time+3.)
			n.set_meta("blind_crit",true)


func destroyed(light):
	if pair(1): arm("shadow_speed",3.)
	if pair(34): p.abilities._reduce(4,2.)
	if full(34):
		var f := field(34,light.global_position+Vector2.DOWN*light.mount_lift,light.mount_lift,12.,85.,3)
		f.hue = light.colour


func crit_bonus() -> float:
	var bonus := .2 if pair(35) and p.health<p.max_health*.4 else 0.
	if full(31): bonus += .03*mini(10,bleeding.size())
	return bonus


func rate() -> float:
	return (1.5 if stand>0. else 1.)*(1.2 if active("reload") and pair(16) else 1.)*(1.25 if cores.has(2) else 1.)*(1.+.05*heat)


func weapon_power() -> float:
	var m := 2. if stand>0. else 1.
	if pair(25) and p.in_light: m *= 1.15
	if pair(30) and p.shield>p.max_shield()*.75: m *= 1.15
	if active("snack1"): m *= 1.25
	return m


func speed() -> float:
	var m := 1.3 if active("snack0") else 1.
	if pair(5) and active("escape"): m *= 1.15
	if pair(1) and active("shadow_speed"): m *= 1.1
	if pair(12) and active("kill"): m *= 1.1
	return m


func fired(dir: Vector2,dmg: float):
	if full(4): shots += 1
	if full(4) and shots%5==0:
		for i in 6: launch(p.global_position,p.height,dir.rotated(i*TAU/6.),dmg*.5,4)
	if signature=="protagonist": launch(p.global_position+dir.orthogonal()*45.,p.height,dir,dmg*.4,14)
	for f in fields:
		if f.num==11: launch(f.pos,f.h,dir,dmg*.4,11)
	if pair(16) and p.trio.specialized():
		reloads += 1
		if reloads%12==0: reload_done()


func reload_done():
	if not pair(16): return
	arm("reload",2.)
	if full(16):
		var target = closest(p.global_position,p.height)
		var end: Vector2 = p.global_position
		if target: end = end.move_toward(target.global_position,570.)
		field(16,end,p.height,12.,125.,5).b = p.global_position


func photo(n):
	if signature!="photographer": return
	var f := field(14,n.global_position+Vector2(144,0),n.height,5.,62.,8)
	f.target = n
	f.photo = true
	f.seen = -1


func image_hit(shot,a: Vector2,b: Vector2):
	for f in fields.duplicate():
		if not f.has("photo") or f.seen==shot.shot_id or not is_instance_valid(f.target): continue
		if absf(shot.height-f.h-90.)>95. or ray_dist(f.pos,a,b)>75.: continue
		f.seen = shot.shot_id
		deal(f.target,shot.damage,14)


func augment(id: String):
	if full(6):
		loops += 1
		if loops%3==0: field(6,p.global_position+Vector2(90,-25),p.height,12.,90.,4)
	if full(19) and trigger("capsule",10.): field(19,p.global_position,p.height,4.,385.,1)
	if full(20) and id in ["spectral_pulse","life_drain","contagion","repulsion","singularity","rupture","ricochet_array","execution","bullet_storm","deathmark","kinetic_slam","afterimage_aug"]:
		if not last_spell: arm("ai",8.)
		last_spell = id
	if full(28):
		var target = closest(p.global_position,p.height)
		if target: field(28,p.global_position,p.height,4.,0.,3).target = target


func moved(kind: String,accepted: bool):
	if not enabled: return
	var traverse := kind in ["Wall run","Zip line","Grind","Jump pad","Launchpad","Drop","Vault","Thruster pack","Kinetic slam"]
	if kind in ["Wall run","Zip line","Grind"] and full(7):
		ready_rail = true
		p._say("RAIL READY","orange")
	if traverse and pair(27): extra_area = true
	if traverse and pair(33): p.restore_shield(5.)
	if full(27) and kind in ["Wall run","Zip line","Grind","Jump pad","Launchpad"]: detonate(p.global_position,p.height,p.velocity)
	if not accepted: return
	if not active("combo"): recent.clear()
	if recent.size()==1 and pair(8): p.restore_shield(10.)
	arm("combo",3.)
	if kind not in recent: recent.append(kind)
	if full(33) and recent.size()>=3 and trigger("pit",12.):
		recent.clear()
		p.heal(p.max_health*.1)
		p.restore_shield(p.max_shield()*.25)
		p.dash_charges = mini(p.max_dash_charges(),p.dash_charges+1)
		p.abilities._reduce(4,p.abilities.length(4)*.2)
		pulse(33,p.global_position,p.height,228.)
		p._say("PIT STOP","orange")


func dash():
	dodged = false
	if full(32): arm("charges",2.)
	dash_steal = 5 if full(8) and active("steal") else 0
	timers.erase("steal")
	if full(11) and not p.in_light: field(11,p.global_position,p.height,3.,80.,2)


func dashed(n):
	if dash_steal:
		p.restore_shield(10.)
		dash_steal -= 1
	if full(2) and not boss(n) and n.has_method("stagger"):
		n.stagger(.54,p.dash_direction*1150.)
		n.set_meta("set_launch",time+.5)
		if n not in marked: marked.append(n)
	if full(32): charge(n,n.global_position,n.height)


func charge(target,pos: Vector2,h: float):
	for f in fields:
		if f.num==32 and is_same(f.target,target): return
	var f := field(32,pos,h,2.,122.,16)
	if active("charges"): f.until = timers.charges
	if target is Node and target.is_in_group("light_fixture"): f.fixture = true
	f.target = target
	if target is CharacterBody2D: f.follow = true


func charge_terrain():
	if not trigger("survey",.04): return
	for group in ["breakable_barrel","light_fixture"]:
		for obj in get_tree().get_nodes_in_group(group):
			var lamp_object: bool = group=="light_fixture"
			var h: float = obj.mount_lift if lamp_object else obj.get_meta("floor_lift",0.)
			var at: Vector2 = obj.global_position+Vector2.DOWN*h if lamp_object else obj.global_position
			if near(p,at,h,192.): charge(obj,at,h)
	var city = get_tree().get_first_node_in_group("mutation_city")
	if city and city.can_interact():
		var zone: Dictionary = city.at(p.global_position)
		if zone:
			for obj in zone.props:
				if city.targetable(zone,obj) and near(p,obj.pos,zone.lift,192.): charge(obj,obj.pos,zone.lift)


func stop_sprint():
	sprint = 0.
	supersonic = false
	for n in ghosted:
		if is_instance_valid(n) and not p._ghosting: p.remove_collision_exception_with(n)
	ghosted.clear()
	hit_at.clear()


func motion(delta: float,running: bool,input: Vector2):
	if full(17):
		if running: sprint += delta
		if not running and sprint>0.: stop_sprint()
		if sprint>=3. and not supersonic:
			supersonic = true
			p._say("SUPERSONIC","orange")
	if full(18) and not active("mine") and input!=Vector2.ZERO and trigger("scan",.1):
		var n = closest(p.global_position,p.height,740.)
		if n and input.dot(p.global_position.direction_to(n.global_position))<-.4:
			arm("mine",1.5)
			field(18,p.global_position,p.height,16.,135.,5)


func killed(n,info: Dictionary):
	if not enabled: return
	if is_same(n,hunter): hunter_down()
	if bleeding.has(n):
		bleeding.erase(n)
		if full(31):
			for other in foes():
				if other!=n and near(other,n.global_position,n.height,425.): dot(other,"bleed",6.,31)
	if not info.get("player",false): return
	if stand>0.:
		saves += 1
		if saves>=5: survive()
	if pair(12):
		arm("kill",2.)
		if full(12) and p.flow.rank>=4:
			p.flow.grace = minf(5.,p.flow.grace+1.25)
			heat = mini(6,heat+1)
			p.heal(p.max_health*.02)
	if full(23):
		kills += 1
		if kills%10==0: field(23,n.global_position,n.height,22.,80.,8).value = rng.randi()%4
	if pair(24) and n.get("is_elite")==true:
		p.heal(p.max_health*.1)
		if full(24):
			var id: String = n.get_meta("roster_id",n.get("display_name") if n.get("display_name") else "elite")
			field(24,n.global_position,n.height,22.,80.,6).value = posmod(hash(id),4)


func reaction_mult() -> float:
	if not full(10): return 1.
	demolition = mini(demolition+1,6) if active("detonation") else 1
	arm("detonation",2.)
	return 1.+.15*(demolition-1)


func _physics_process(dt: float):
	if p.dead: return
	time += dt
	if stand>0.:
		stand -= dt
		if stand<=0.:
			fail_stand()
			return
	still = still+dt if p.velocity.length_squared()<25. and not p._vaulting else 0.
	if still<2.: plates.clear()
	elif full(21) and not plates: plates.assign([60.,60.,60.])
	if time<next_tick: return
	next_tick = time+.066
	for i in cores.keys():
		if time>=cores[i]: cores.erase(i)
	if infusion and not active("infused"): infusion = ""
	if fields or victims or echoes or marked: _tick_fields()
	if not enabled or p.dead: return
	if is_instance_valid(hunter) and not hunter.dead: hunt_tick()
	if full(15) and trigger("weak",3.):
		weak.clear()
		for n in foes():
			if near(n,p.global_position,p.height,1750.):
				weak[n] = Vector2(rng.randf_range(-28.,28.),-rng.randf_range(51.,148.))
	if full(20) and last_spell and not active("ai") and not p._vaulting:
		var n = closest(p.global_position,p.height)
		if n:
			arm("ai",8.)
			p.abilities.drone_cast(last_spell,n)
			pulse(20,p.global_position,p.height,124.)
	if supersonic:
		for n in foes():
			if not near(n,p.global_position,p.height,240.): continue
			if n not in ghosted:
				p.add_collision_exception_with(n)
				ghosted.append(n)
			if near(n,p.global_position,p.height,132.) and hit_at.get(n,0.)<=time:
				hit_at[n] = time+.48
				if not boss(n) and n.has_method("stagger"): n.stagger(.35,p.velocity.normalized()*650.)
				deal(n,52.,17)
	if signature or cores.has(3) or pair(22): helpers()
	queue_redraw()


func helpers():
	if pair(22) and trigger("proximity",.33) and closest(p.global_position,p.height,660.): arm("near",.4)
	if (signature=="hotwire" and p.trio.heat>=10) or cores.has(3) or blades>time:
		if trigger("discharge",.36):
			for n in foes():
				if not near(n,p.global_position,p.height,275.): continue
				if signature=="hotwire" and p.trio.heat>=10: deal(n,22.,14)
				if cores.has(3): deal(n,18.,24)
				if blades>time: deal(n,34.,14)
	if signature in ["swarm","highscore"] and not active("companion"):
		var target = closest(p.global_position,p.height)
		if target:
			if signature=="swarm":
				arm("companion",1.5)
				var bug := field(14,p.global_position+Vector2(76,-14),p.height,2.,50.,5)
				bug.worker = true
				bug.target = target
			else:
				arm("companion",.52)
				launch(wing,p.height,wing.direction_to(target.global_position),18.,14,target)
	if signature=="highscore":
		var destination: Vector2 = p.global_position+Vector2(-115.,25.)
		var best := 740.
		for item in get_tree().get_nodes_in_group("loose_pickup"):
			if not item.visible or item.is_queued_for_deletion() or absf(item.lift-p.height)>20.: continue
			var dist: float = ((item.global_position-p.global_position)*ISO).length()
			if dist>=best: continue
			best = dist
			destination = item.global_position
			if wing.distance_to(destination)<89.: item.global_position = p.global_position
		for f in fields:
			if f.num in [6,23,24] and near(p,f.pos,f.h,best):
				destination = f.pos
				best = ((f.pos-p.global_position)*ISO).length()
		wing = wing.move_toward(destination,71.)


func prepare_hunt(roster: Array,event: String):
	if full(36) and Run.hunt_due>0 and Run.round_num>=Run.hunt_due and event not in ["gridlock","convoy"]:
		roster.push_front("bounty_hunter")


func enlist(n):
	hunter = n
	n.is_elite = true
	n.max_health *= 2.25+.5*Run.hunter_wins
	n.chase_speed *= 1.15
	n.display_name = "CORPORATE HUNTER  /  %02d" % (Run.hunter_wins+1)
	n.modulate = Color("ff748f")
	hunter_clock = time+2.
	hunt_warning = time+4.


func hunt_tick():
	if time<hunter_clock: return
	hunter_clock = time+3.5
	var origin: Vector2 = hunter.global_position
	var dir := origin.direction_to(p.global_position)
	var round_index: int = Run.hunter_wins
	if round_index>=1: hunter.stagger(.3,dir*880.)
	if round_index>=2: hunter.health = minf(hunter.max_health,hunter.health+.025*hunter.max_health)
	var total := 3+2*mini(round_index,5)
	for i in total:
		var b := Bullet.take(Bullet) as Bullet
		b.info = {"attacker":hunter,"kind":"bullet","source_name":"Corporate Hunter"}
		b.hit_layers = 1|8
		b.exclude = [hunter.get_rid(),hunter.get_node("Hitbox").get_rid(),hunter.get_node("FeetHitbox").get_rid()]
		b.damage = (8.+round_index)*Run.enemy_damage_mult()
		b.color = Color("ff446f")
		b.direction = dir.rotated((i-total/2)*.16)
		b.speed = 740.
		b.height = hunter.height+94.
		if round_index>=3 and i==total/2: b.info.poison = 4.
		if round_index>=4 and i%2==0: b.info.knockback = 460.
		p.get_parent().add_child(b)
		b.global_position = origin-Vector2.DOWN*b.height


func hunter_down():
	hunter = null
	Run.hunter_wins += 1
	Run.hunt_due = Run.round_num+5
	var cash: int = [0,30,50,0,100][mini(4,Run.hunter_wins)]
	if cash:
		Run.scrap += cash
		Run.scrap_collected.emit(cash)
	match Run.hunter_wins:
		1: bounty = "rare"
		2:
			if Run.equipment_level<3:
				load("res://scripts/run/station_menu.gd").raise_level(p)
				p._say("EQUIPMENT UPGRADED","orange")
			else: bounty = "rare"
		_: bounty = "gold"
	p._say("HUNTER DOWN","pink")


func claim(d):
	var prize := bounty
	bounty = ""
	if prize=="gold":
		var offer = preload("res://scripts/run/gold_picker.gd").offer(d,Run.roll_gold(3),"PUBLIC ENEMY  /  LEGENDARY")
		if "picker" in d: d.picker = offer
		await offer.done
		if "picker" in d: d.picker = null
	elif prize=="rare":
		if d.get("stations"): d.stations.reward("Public Enemy")
		else:
			var pool: Array = preload("res://scripts/run/station_hub.gd").RARE.filter(Run.can_take)
			if pool:
				var chip: String = pool.pick_random()
				Run.add_chip(chip)
				MenuAudio.chips([chip])
				p._say(Run.chip_details(chip).name,"pink")
			else:
				Run.scrap += 30
				Run.scrap_collected.emit(30)


func _draw():
	if enabled and not p.dead: preload("res://scripts/run/set_world_art.gd").paint(self)
