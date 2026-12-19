extends Node
## Each run owns its mutations. Street effects pause while the player is in
## an arena. Only the new block runs its full encounter.
const Rules = preload("res://scripts/map/mutations.gd")
const Art = preload("res://scripts/map/mutation_art.gd")
const Patrol = preload("res://scripts/run/city_patrol.gd")
const ISO := Vector2(1,2)
const MUTANTS := ["ferret","rat","crab","cat","pigeon","moth","toad","wretch",
	"armadillo","jellyfish","chameleon","spider","porcupine","anglerfish","kangaroo"]
const HP := {"coil":22.,"generator":18.,"crate":9.,"fuel":16.,"nest":22.,"turret":40.,"atm":10.,"chest":10.,"vault":45.,"courier":18.}
var d
var zones := {}
var pairs := []
var current := {}
var live := false
var pending := ""
var clock := 0.
var step_left := 0.
var breach_cd := 0.
var followers := []
var echoes := []
var rng := RandomNumberGenerator.new()


func _ready():
	d = get_parent()
	add_to_group("mutation_city")


func register(node: Node2D,piece: Dictionary,at: Vector2i):
	if not piece.has("mutation"): return
	Rules.resolve(d.layout.pieces,piece)
	var z := Art.setup(node,piece,node.global_position)
	z.lamps = Art.lamps(node)
	z.tiles = []
	z.copies = []
	z.foes = []
	z.paid = false
	z.age = 0.
	for stamp in piece.get("terrain_plan",[]):
		if stamp.has("mutation"): z.tiles.append(d.terrain.tiles[stamp.key])
	zones[at] = z
	for other in piece.mutation_links:
		if not zones.has(other): continue
		var key: String = piece.mutation_links[other]
		var neighbor: Dictionary = zones[other]
		neighbor.seams[at-other] = key
		if key not in neighbor.links: neighbor.links.append(key)
		pairs.append({"a":z,"b":neighbor,"key":key,"next":clock+2.,"side":false})
		# The hive can be built in either order. Let a cleared nest bloom again.
		if key=="crimson" and neighbor.id=="infested":
			for obj in neighbor.props:
				if obj.kind=="nest": obj.gone = false; obj.damage = 0.
		if key=="fort" and not z.props.any(func(o):return o.kind=="vault"):
			z.props.append(Art.object("vault",z.center))
	live = true


func begin(roster: Array):
	current = zones.get(d.newest,{})
	if not current or current.paid:
		current = {}
		return
	var z := current
	rng.seed = hash([d.rng.seed,d.newest,"encounter"])
	z.active = true
	z.age = 0.
	z.next = 2.4
	for i in z.lamps.size():
		var lamp = z.lamps[i]
		match z.id:
			"blackout": lamp.outage(true)
			"abandoned": lamp.outage(i%3!=2)
			"charged": lamp.mutation_speed = 2.
			"glitch": lamp.mutation_speed = 2.7
	match z.id:
		"quarantine": roster.push_front("chemist")
		"military": roster.push_front("mercenary"); roster.push_front("contractor")
		"zero": roster.push_front("overseer")
		"infested": roster.push_front("ferret")
		"burning":
			for t in z.tiles:
				if t.kind=="heat": t.heat = .82


func started():
	if not current: return
	var z := current
	for n in d.alive:
		if not is_instance_valid(n) or not n.has_meta("roster_id") or n.get("boss_id")!=null: continue
		if z.id=="zero" and n.get_meta("roster_id")=="overseer" and not z.has("guardian"):
			z.guardian = n
			n.max_health *= 1.85
			n.health = n.max_health
			n.display_name = "Zero Guardian"
			n.nameplate.name_text = n.display_name
			n.nameplate.max_health = n.max_health
			n.nameplate.health = n.health
			n.modulate = Color("ff85ce")
			n.frozen_time = 1.
			z.effects.append(Art.effect("rift",n.global_position,n.height,clock,1.,206.))
		if z.id=="quarantine" and n.get_meta("roster_id")=="chemist":
			n.display_name = "Hazmat Patrol"
			n.nameplate.name_text = n.display_name
		if z.id=="military": n.set_meta("plating",true)
		if z.id=="moon" and "mutation_haste" in n: n.mutation_haste = 1.25
		if z.id=="spectral" and "spectral_phase" in n: z.foes.append(n)
	var names := []
	for key in z.links: names.append(Rules.LINKS[key][0])
	d.stations.notice("  /  ".join(names) if names else Rules.DATA[z.id][0]+"  •  "+Rules.DATA[z.id][2])


func award(n: int):
	Run.scrap += n
	Run.scrap_collected.emit(n)


func finish():
	var p = d._player()
	if p: p.breach_ready = false
	_clear_copies()
	echoes.clear()
	followers.clear()
	for zone in zones.values():
		zone.effects.clear()
		zone.trail.clear()
		for obj in zone.props:
			if obj.kind=="courier" and zone.active: obj.gone = true
			obj.warn = 0.
			obj.hold = 0.
	if current and not d.arena and not current.paid:
		var z := current
		z.paid = true
		z.active = false
		current = {}
		for lamp in z.lamps:
			if is_instance_valid(lamp):
				lamp.outage(false)
				lamp.mutation_speed = 1.
		_restore_tiles(z)
		var copy: String = Rules.reward(z.id,Run.mutation_perks)
		if z.id in Run.mutation_perks and z.id not in Rules.REPEAT:
			award(20)
		else:
			Run.mutation_perks[z.id] = true
			match z.id:
				"abandoned":
					var total := 0
					for i in 3:
						var amount := rng.randi_range(10,20)
						total += amount
						var pos: Vector2 = z.props[i].pos if i<z.props.size() else z.center
						z.effects.append(Art.effect("cash",pos,z.lift,clock,1.8,amount))
					award(total)
					copy = "Three caches  /  +%d Scrap" % total
				"zero":
					award(75)
					pending = "zero"
				"glitch": pending = "glitch"
				"quarantine": p.statuses.erase("poison")
		d.stations.notice(Rules.DATA[z.id][0]+" cleared  /  "+copy)
	if p and "infested" in Run.mutation_perks: p.heal(.02*p.max_health)


# Resolve chip choices before the scheduled chest, including odd-round exits.
func claim():
	var id := pending
	pending = ""
	if id=="zero":
		d.picker = preload("res://scripts/run/gold_picker.gd").offer(d,Run.roll_gold(3),"ZERO POINT  /  LEGENDARY")
		await d.picker.done
	elif id=="glitch":
		var pool: Array = d.stations.RARE.filter(Run.can_take)
		pool.shuffle()
		if pool.size()<2:
			d.picker = preload("res://scripts/run/gold_picker.gd").offer(d,Run.roll_gold(3),"GLITCHED  /  LEGENDARY")
			await d.picker.done
		else:
			var chooser := preload("res://scripts/run/chip_picker.gd").new()
			chooser.heading = "GLITCHED  /  CHOOSE A CHIP"
			chooser.choices = pool.slice(0,3)
			if pool.size()==2 or rng.randf()<.18:
				chooser.choices.resize(2)
				chooser.gold_id = Run.roll_gold(1)[0]
			d.picker = chooser
			d.add_child(chooser)
			var result: Array = await chooser.picked
			Run.add_chips(result[0],result[1])
	d.picker = null


func at(pos: Vector2) -> Dictionary:
	if not live or d.arena: return {}
	return zones.get(Patrol.block(pos),{})


func amplified(pos: Vector2) -> bool:
	return at(pos).get("id")=="zero"


func fighting() -> bool:
	return live and not d.arena and d.phase==d.Phase.FIGHT and d.districts.active==""


func down(n):
	if not fighting() or n.get("dead")!=true or n.get("height")==null: return
	var z := at(n.global_position)
	if not z: return
	if z.id=="gold":
		if z.paid: n.set_meta("mutation_scrap",2)
		else: n.set_meta("mutant_bonus",5)
	if z.id=="moon" or "ground" in z.links and n.get_meta("roster_id","") in MUTANTS:
		if "ground" in z.links: n.set_meta("mutant_bonus",10)
		field(z,"heal",n.global_position,n.height,5.,107.)
	if "horizon" in z.links:
		d.terrain.reactions.add_field(n.global_position,n.height,"well",340.,2.,d.terrain.reactions.begin(d.terrain.world_key(n.global_position),true))


func lamp_down(pos: Vector2,lift: float,hue: String):
	var z := at(pos)
	if fighting() and z.get("id")=="spectral":
		var fx := field(z,"ghostlight",pos,lift,5.,225.)
		fx.hue = hue


func field(z: Dictionary,kind: String,pos: Vector2,lift: float,duration: float,radius: float) -> Dictionary:
	var fx := Art.effect(kind,pos,lift,clock,duration,radius)
	if z.effects.size()>=22: z.effects.pop_front()
	z.effects.append(fx)
	return fx


func repeat_hit(target,power: float):
	if not fighting() or breach_cd>clock: return
	breach_cd = clock+2.5
	echoes.append([target,clock+.16,power])


func projectile(shot,pos: Vector2,dt: float,enemy: bool) -> float:
	if not fighting(): return 1.
	var z := at(pos)
	if not z or shot.height<z.lift or shot.height-z.lift>155.: return 1.
	if z.id=="time" and enemy:
		for i in 2:
			if ((pos-Art.pocket(z,i))*ISO).length_squared()<220.*220.: return .32
	if z.id in ["gravity","zero"]:
		var sign_value := -1. if z.id=="gravity" and fmod(clock,4.)>2. else 1.
		shot.direction = (shot.direction+pos.direction_to(z.center)*dt*sign_value*(2. if z.active else .75)).normalized()
		shot.rotation = (shot.direction-Vector2(0,shot.height_rate)).angle()
	if z.id=="blackout" and clock>=z.flash+.12:
		z.flash = clock
		z.flash_pos = pos
	return 1.


func targetable(z: Dictionary,obj: Dictionary) -> bool:
	if obj.gone or obj.friendly or not HP.has(obj.kind): return false
	if d.phase==d.Phase.CHEST: return obj.kind in ["atm","crate","chest","vault"]
	return z.active or obj.kind not in ["turret","generator","courier"]


func can_interact() -> bool:
	return live and not d.arena and d.phase in [d.Phase.FIGHT,d.Phase.CHEST] and d.districts.active==""


# Convert a click on the illustrated face into an aim point on this floor.
func aim(target: Vector2) -> Vector3:
	if not can_interact(): return Vector3.INF
	for z in zones.values():
		if target.distance_squared_to(z.center)>1550.*1550.: continue
		for obj in z.props:
			if not targetable(z,obj): continue
			var offset: Vector2 = target-obj.pos+Vector2.DOWN*z.lift
			if absf(offset.x)<59. and offset.y>-135. and offset.y<15.:
				return Vector3(obj.pos.x,obj.pos.y-z.lift-76.,z.lift+76.)
	return Vector3.INF


func area_damage(origin: Vector2,lift: float,radius: float,damage: float,dir := Vector2.ZERO,half := PI):
	if not can_interact(): return
	for z in zones.values():
		if origin.distance_to(z.center)>radius+1100. or absf(lift-z.lift)>28.: continue
		for obj in z.props:
			if not targetable(z,obj): continue
			var offset: Vector2 = obj.pos-origin
			if offset.length()>radius: continue
			if dir!=Vector2.ZERO:
				if absf(dir.angle_to(offset))>half: continue
				var ray := PhysicsRayQueryParameters2D.create(origin,obj.pos,1,[d._player().get_rid()])
				if d.get_world_2d().direct_space_state.intersect_ray(ray): continue
			hurt(z,obj,damage)


func hurt(z: Dictionary,obj: Dictionary,damage: float):
	obj.damage += damage*(2. if Run.chip_set(32,2) else 1.)
	obj.blink = clock+.12
	if obj.damage>=HP[obj.kind]: destroy(z,obj)


# Ray ends at the first real obstacle. Props never obstruct a lane or absorb a shot.
func shot(bullet,from: Vector2,to: Vector2,height: float):
	if not can_interact(): return
	var z := at(to)
	if not z or height<z.lift or height>z.lift+164.: return
	for obj in z.props:
		if not targetable(z,obj): continue
		var hit := Geometry2D.get_closest_point_to_segment(obj.pos*ISO,from*ISO,to*ISO)
		if hit.distance_to(obj.pos*ISO)>84. or obj.seen==bullet.shot_id: continue
		obj.seen = bullet.shot_id
		hurt(z,obj,bullet.damage)


func destroy(z: Dictionary,obj: Dictionary):
	if obj.gone: return
	Run.mastery.session.terrain()
	obj.gone = true
	var rx = d.terrain.reactions
	var key: Vector2i = d.terrain.world_key(obj.pos)
	var c: Dictionary = rx.begin(key,true)
	rx.step(c,key,"mutation",z.lift)
	rx.flash(obj.pos,z.lift,"shatter",155.)
	match obj.kind:
		"fuel","coil":
			var element := "fire" if obj.kind=="fuel" else "electric"
			rx.area(obj.pos,z.lift,425.,element,c)
			rx.burst(obj.pos,z.lift,"detonation" if element=="fire" else "overload",332.,70.,c)
		"nest":
			var tile: Dictionary = d.terrain.tiles.get(key,{})
			if not tile: d.terrain.put(key,"slime",z.lift)
			elif tile.get("mutation")=="infested" and not tile.has("reaction"):
				tile.kind = "slime"
				d.terrain.revision += 1
			if "crimson" in z.links:
				for i in 3: field(z,"heal",obj.pos+Vector2.from_angle(i*TAU/3.)/ISO*90.,z.lift,7.,88.)
		"turret": rx.burst(obj.pos,z.lift,"push",205.,34.,c)
		"generator":
			var sector: int = z.props.find(obj)
			for i in z.lamps.size():
				if is_instance_valid(z.lamps[i]) and i%2==sector: z.lamps[i].outage(false)
			d.stations.notice("Emergency power restored")
		"crate": award(4)
		"atm","chest","courier","vault":
			var money: int = {"atm":12,"chest":18,"courier":30,"vault":65}[obj.kind]
			award(money)
			field(z,"cash",obj.pos,z.lift,1.4,money)
			if obj.kind=="vault": d.stations.notice("FORT KNOX  /  +65 Scrap")


func _clear_copies():
	for n in followers:
		if is_instance_valid(n): n.queue_free()


func _reinforce(z: Dictionary,kind: String,point: Vector2,copy := false):
	if not fighting() or d.alive.is_empty(): return
	var nav = d.get_world_2d().navigation_map
	var spot := NavigationServer2D.map_get_closest_point(nav,point)
	if spot.distance_to(point)>155. or not d._walkable_spawn(spot) or ((spot-d._player().global_position)*ISO).length()<255.:
		var alternate = d._spawn_in_block(Patrol.block(point),d._player(),nav,[],48)
		if alternate==null:
			# On compact blocks, fan out along the open approaches.
			for i in 16:
				var target := point+Vector2.from_angle(i*TAU/16.)*492./ISO
				var candidate := NavigationServer2D.map_get_closest_point(nav,target)
				if candidate.distance_to(target)>90. or ((candidate-d._player().global_position)*ISO).length()<315.: continue
				if d._walkable_spawn(candidate):
					alternate = candidate
					break
		if alternate==null: return
		spot = alternate
	var n = d._enemy_scene(kind).instantiate()
	n.respawn_time = 0.
	n.position = spot
	n.max_health *= Run.enemy_health_mult()*(.35 if copy else .8)
	n.set_meta("roster_id",kind)
	if copy:
		n.set_meta("borrowed",true)
		n.modulate = Color(.65,.74,1.,.55)
		followers.append(n)
		n.set_meta("vanish",clock+5.)
	d.get_parent().add_child(n)
	if not copy: d.register_reinforcement(d.alive[0],n)
	field(z,"rift",spot,n.height,.8,134.)


func _restore_tiles(z: Dictionary):
	for tile in z.tiles:
		if tile.has("stable") and not tile.has("reaction"):
			tile.kind = tile.stable
			tile.erase("stable")
			d.terrain.revision += 1


func hides(pos: Vector2,lift: float) -> bool:
	var z := at(pos)
	if not z or "thermal" not in z.links or absf(z.lift-lift)>16.: return false
	for fx in z.effects:
		if fx.kind=="steam" and ((pos-fx.pos)*ISO).length()<fx.radius: return true
	return false


func _physics_process(delta: float):
	if not live or d.arena: return
	clock += delta
	var p = d._player()
	if not p or p.dead: return
	step_left -= delta
	if step_left>0.: return
	var dt := .0667-step_left
	step_left = .0667
	var fight := fighting()
	var home := at(p.global_position)
	p.breach_ready = fight and home and "breach" in home.links and clock>=breach_cd
	for n in followers.duplicate():
		if not is_instance_valid(n) or n.dead or n.get_meta("vanish")<clock:
			if is_instance_valid(n): n.queue_free()
			followers.erase(n)
	for hit in echoes.duplicate():
		if clock<hit[1]: continue
		echoes.erase(hit)
		if fight and is_instance_valid(hit[0]) and not hit[0].dead:
			_strike(hit[0],hit[2],"Reality Breach")
	for key in zones:
		var z: Dictionary = zones[key]
		var nearby: bool = p.global_position.distance_squared_to(z.center)<2050.*2050.
		z.near = nearby
		if not nearby and not z.active and not d.life.active.has(key): continue
		z.clock = clock
		z.viewer = p.global_position-z.base-Vector2.DOWN*p.height
		if fight and (z.active or nearby):
			_encounter(z,p,dt)
		_fields(z,p,fight)
		if not DisplayServer.get_name()=="headless":
			z.floor_art.queue_redraw()
			z.sprite.queue_redraw()
	if not fight: return
	for pair in pairs:
		if clock<pair.next: continue
		if not pair.a.near and not pair.b.near: continue
		pair.next = clock+(4. if pair.a.active or pair.b.active else 7.)
		pair.side = not pair.side
		_link(pair,p)


func _encounter(z: Dictionary,p,dt: float):
	var rx = d.terrain.reactions
	if z.active:
		z.age += dt
		if z.id=="spectral":
			var i := 0
			for n in z.foes:
				if is_instance_valid(n) and not n.dead:
					n.spectral_phase = fmod(z.age+i*.77,3.4)<.52
					n.modulate = Color(.42,1.,.86,.52) if n.spectral_phase else Color.WHITE
					i += 1
	if z.id=="spectral" and is_same(at(p.global_position),z):
		z.trail.push_front(p.global_position-z.base-Vector2.DOWN*p.height)
		if z.trail.size()>7: z.trail.pop_back()
	elif z.trail: z.trail.clear()
	if z.id in ["gravity","zero"] and clock>=z.pull:
		z.pull = clock+(.28 if z.active else .65)
		var strength := -1. if z.id=="gravity" and fmod(clock,4.)>=2. else 1.
		if z.active:
			for a in rx.targets():
				if a.get("height")!=null: rx.pull(a,z.center,z.lift,555.,strength*.65)
		if z.id=="gravity":
			for item in get_tree().get_nodes_in_group("scrap_stack"):
				if absf(item.lift-p.height)<20. and ((item.global_position-p.global_position)*ISO).length()<740.:
					item.global_position = item.global_position.move_toward(p.global_position,100.)
	if not z.active: return
	for obj in z.props:
		if obj.gone: continue
		var near: bool = absf(p.height-z.lift)<20. and ((p.global_position-obj.pos)*ISO).length()<169.
		match obj.kind:
			"wash":
				if near:
					p.decontaminated = 4.
					p.statuses.erase("poison")
					obj.blink = clock+.14
			"turret":
				if not obj.friendly:
					obj.hold = minf(1.,obj.hold+dt/1.1) if near else 0.
					if obj.hold>=1.:
						obj.friendly = true
						obj.warn = 0.
						d.stations.notice("Turret hacked")
			"courier":
				if z.near:
					obj.hold += dt
					var end: Vector2 = z.center.lerp(z.base+Vector2(0,925),.84)
					obj.pos = obj.home.lerp(end,minf(1.,obj.hold/11.))
					if obj.hold>=11.: obj.gone = true
		if obj.warn>0. and clock>=obj.warn:
			obj.warn = 0.
			_fire(z,obj,p)
	if z.age<z.next: return
	z.next = z.age+3.8
	match z.id:
		"abandoned":
			if z.age<4.: _reinforce(z,"hacker",z.center)
		"glitch":
			if followers.size()<2:
				var enemy = d.alive.front() if d.alive else null
				var kind: String = enemy.get_meta("roster_id","h1") if is_instance_valid(enemy) else "h1"
				if kind in ["gridlock","convoy"]: kind = "h1"
				_reinforce(z,kind,z.center,true)
			for t in z.tiles:
				if t.has("reaction"): continue
				if not t.has("stable"): t.stable = t.kind
				t.kind = {"ice":"glass","glass":"flux","flux":"ice"}.get(t.kind,t.kind)
				d.terrain.revision += 1
			for lamp in z.lamps:
				if is_instance_valid(lamp) and not lamp.is_broken():
					lamp.force_colour(["red","blue","orange","purple","pink","green"][rng.randi()%6],1.)
		"zero":
			rx.add_field(z.center,z.lift,"well",495.,1.5,rx.begin(d.terrain.world_key(z.center),false))
	for obj in z.props:
		if obj.gone: continue
		if obj.kind in ["vent","coil","gas","turret","nest"]:
			if obj.kind=="nest" and obj.count>=2: continue
			obj.target = obj.pos
			if obj.kind=="turret":
				if obj.friendly:
					var enemy = _nearest(obj.pos,z.lift)
					if not enemy: continue
					obj.target = enemy.global_position
				elif absf(p.height-z.lift)<20. and ((p.global_position-obj.pos)*ISO).length()<980.:
					obj.target = p.global_position
				else: continue
			obj.warn = clock+1.05
		if obj.kind=="atm" and obj.count<3:
			obj.count += 1
			field(z,"coin",obj.pos,z.lift,6.,135.)


func _fire(z: Dictionary,obj: Dictionary,p):
	var rx = d.terrain.reactions
	var key: Vector2i = d.terrain.world_key(obj.pos)
	var c: Dictionary = rx.begin(key,false)
	match obj.kind:
		"vent","gas":
			var kind := "fire" if obj.kind=="vent" else "toxic"
			rx.add_field(obj.pos,z.lift,kind,189.,2.7,c)
			rx.area(obj.pos,z.lift,270.,kind,c)
		"coil":
			rx.area(obj.pos,z.lift,465.,"electric",c)
			rx.burst(obj.pos,z.lift,"current",189.,15.,c)
		"nest":
			obj.count += 1
			_reinforce(z,"rat" if obj.count==1 else "ferret",obj.pos)
		"turret":
			rx.flash(obj.target,z.lift,"discharge",139.)
			if obj.friendly:
				for n in d.alive.duplicate():
					if rx.within(n,obj.target,z.lift,140.): _strike(n,48.,"Hacked turret")
			elif rx.within(p,obj.target,z.lift,139.):
				p.hit(11.*Run.enemy_damage_mult(),p.global_position,Vector2.ZERO,{"kind":"beam","source_name":"Security turret"})


func _nearest(pos: Vector2,lift: float):
	var best = null
	var distance := 1050.*1050.
	for n in d.alive:
		if not is_instance_valid(n) or n.dead or absf(n.height-lift)>24.: continue
		var length: float = ((n.global_position-pos)*ISO).length_squared()
		if length<distance:
			distance = length
			best = n
	return best


func _strike(n,damage: float,label: String):
	if not is_instance_valid(n) or n.dead: return
	d.terrain.reactions.flash(n.global_position,n.height,"redirect")
	n.hit(damage,n.global_position-Vector2.DOWN*(n.height+94.),Vector2.ZERO,{"kind":"hazard","player":true,"environment":true,"source_name":label})


func _link(pair: Dictionary,p):
	var first: Dictionary = pair.a if pair.side else pair.b
	var second: Dictionary = pair.b if pair.side else pair.a
	match pair.key:
		"thunder":
			for z in [first,second]:
				var point: Vector2 = z.center.lerp(second.center if is_same(z,first) else first.center,.29)
				for t in z.tiles:
					if t.kind in ["water","shock"]:
						point = d.terrain.world_center(t.key)
						break
				field(z,"lightning",point,z.lift,1.1 if is_same(z,first) else 1.65,198.)
		"thermal":
			field(first,"steam",first.center,first.lift,3.5,284.)
			field(second,"steam",second.center,second.lift,3.5,284.)
		"ghost":
			var n = _nearest(p.global_position,p.height)
			if n and "ghost" in at(p.global_position).get("links",[]):
				field(first,"ally",p.global_position+Vector2(100,0),p.height,1.2,120.)
				_strike(n,55.,"Ghost Town")


func _fields(z: Dictionary,p,fight: bool):
	for fx in z.effects.duplicate():
		if clock>=fx.end:
			z.effects.erase(fx)
			if fight and fx.kind=="lightning":
				var rx = d.terrain.reactions
				var c: Dictionary = rx.begin(d.terrain.world_key(fx.pos),false)
				rx.area(fx.pos,fx.lift,290.,"electric",c)
				rx.burst(fx.pos,fx.lift,"current",fx.radius,16.,c)
			continue
		if not fight or absf(p.height-fx.lift)>18. or ((p.global_position-fx.pos)*ISO).length()>fx.radius: continue
		match fx.kind:
			"heal":
				p.heal(p.max_health*.035)
				z.effects.erase(fx)
			"coin":
				award(3)
				z.effects.erase(fx)
			"ghostlight":
				if not p.light_immune() and clock>=fx.next:
					p.light_hit(fx.hue,null,.6,"Spectral light")
					fx.next = clock+1.6
