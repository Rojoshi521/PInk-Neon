extends Node2D
## World objects owned by the rider. No collision bodies are added to the city.
const Sets = preload("res://scripts/run/chip_sets.gd")
const Art = preload("res://scripts/run/set_art.gd")
const Bullet = preload("res://scripts/effects/bullet.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const ISO := Vector2(1,2)
const ELEMENTS := ["pink","red","orange","purple","blue","green"]
const LOOT := ["Energy drink","Protein pack","Medical injector","Neural stimulant"]
const CORES := ["Armor","Venom","Haste","Discharge"]
var p
var time := 0.
var fields := []
var timers := {}
var cores := {}
var weak := {}
var bleeding := {}
var blades := 0.
var wing := Vector2.ZERO
var plates := []
var still := 0.
var ready_rail := false
var infusion := ""
var signature := ""
var decoy := {}
var hunter
var marked := []
var food := -1
var victims := {}
var echoes := []
var rng := RandomNumberGenerator.new()


func active(id: String) -> bool:
	return time<timers.get(id,0.)


func arm(id: String,seconds: float):
	timers[id] = time+seconds


func trigger(id: String,seconds: float) -> bool:
	if active(id): return false
	arm(id,seconds)
	return true


func foes() -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n):
		return is_instance_valid(n) and not n.is_queued_for_deletion() and p.passives._hostile(n) and n.get("height")!=null and n.get_world_2d()==p.get_world_2d())


func near(n,pos: Vector2,h: float,r: float) -> bool:
	return is_instance_valid(n) and not n.dead and absf(n.height-h)<48. and ((n.global_position-pos)*ISO).length_squared()<=r*r


func closest(pos: Vector2,h: float,r := 1450.):
	var best
	for n in foes():
		if not near(n,pos,h,r): continue
		best = n
		r = ((n.global_position-pos)*ISO).length()
	return best


func boss(n) -> bool:
	return n.get("boss_id")!=null or n.get("is_boss")==true or n.get_meta("roster_id","")=="gridlock"


const IMPACTS := {2:"crash",17:"dash",27:"gravity",30:"blast",32:"blast"}


func effect(num: int) -> Dictionary:
	return {"player":true,"kind":"chip","effect":Sets.ALL[num][0],"chip_set":num,
		"impact":IMPACTS.get(num,"")}


func deal(n,amount: float,num: int,pos := Vector2.INF,element := ""):
	if not is_instance_valid(n) or n.dead or p.dead: return
	var origin: Vector2 = p.global_position if not pos.is_finite() else pos
	var info := effect(num)
	if element: info.impact = element
	n.hit(amount,n.global_position-Vector2.DOWN*(n.height+82.),origin.direction_to(n.global_position),info)


func launch(pos: Vector2,h: float,dir: Vector2,dmg: float,num: int,target = null,hue := ""):
	var b := Bullet.take(Bullet) as Bullet
	b.info = effect(num)
	b.color = Run.ChipDB.ink(hue) if hue else Art.colors(num)[0]
	b.speed = 2450.
	b.direction = dir.normalized()
	b.damage = dmg
	b.height = h+90.
	b.max_distance = 1950.
	b.exclude = [p.get_rid(),p.hitbox.get_rid(),p.feet_hitbox.get_rid()]
	b.seeking = target
	if hue:
		b.info.infusion = hue
		if hue=="orange": b.pierce = 3
	if num==4: b.ricochet = 1.
	if num==7:
		b.pierce = 99
		b.speed = 5700.
		b.width = 3.
	p.get_parent().add_child(b)
	b.global_position = pos-Vector2.DOWN*b.height
	return b


func field(num: int,pos: Vector2,h: float,seconds: float,r: float,limit := 0) -> Dictionary:
	if limit:
		var same := fields.filter(func(f):return f.num==num)
		if same.size()>=limit: fields.erase(same[0])
	var f := {"num":num,"pos":pos,"h":h,"born":time,"until":time+seconds,"r":r,"next":time,"target":null,"hue":"","b":pos,"value":0}
	fields.append(f)
	return f


func blast(num: int,pos: Vector2,r: float,dmg: float):
	Explosion.blast(p.get_parent(),pos,r,dmg,Art.colors(num)[0],effect(num))


func pulse(num: int,pos: Vector2,h: float,r: float):
	field(num,pos,h,.42,r,12).wave = true


func ray_dist(point: Vector2,a: Vector2,b: Vector2) -> float:
	return (point*ISO).distance_to(Geometry2D.get_closest_point_to_segment(point*ISO,a*ISO,b*ISO))


func heal(amount: float):
	p.heal(amount*(1.15 if Run.chip_set(28,2) else 1.))


func collect(f: Dictionary) -> bool:
	match f.num:
		6:
			var a = p.abilities
			var waiting := []
			for i in a.filled():
				if a.charges[i]<a.max_charges(i): waiting.append(i)
			if not waiting: return false
			var i: int = waiting.pick_random()
			a.charges[i] += 1
			a.cd_left[i] = a.length(i) if a.charges[i]<a.max_charges(i) else 0.
			p._say("+1 NEURAL CHARGE","purple")
		23:
			food = f.value
			if food==2: p.heal(.15*p.max_health)
			else: arm("snack"+str(food),8.*Run.mult("buff_time"))
			p._say(LOOT[food].to_upper(),"green")
		24:
			cores.erase(f.value)
			if cores.size()>=2: cores.erase(cores.keys()[0])
			cores[f.value] = time+20.
			p._say(CORES[f.value].to_upper()+"  /  20s","green")
	return true


func _tick_fields():
	var enemies := foes()
	for f in fields.duplicate():
		if not fields.has(f): continue
		var num: int = f.num
		if f.has("wave"):
			if time>=f.until: fields.erase(f)
			continue
		if f.has("follow") and is_instance_valid(f.target):
			f.pos = f.target.global_position
			f.h = f.target.height
		if time>=f.until:
			fields.erase(f)
			if num==5:
				decoy = {}
				pulse(5,f.pos,f.h,390.)
				for n in enemies:
					if near(n,f.pos,f.h,390.) and n.has_method("stagger"):
						n.stagger(.3 if boss(n) else 2.)
			if num==30: blast(num,f.target.global_position if is_instance_valid(f.target) else f.pos,177.,88.)
			if num==32:
				if f.get("fixture",false) and is_instance_valid(f.target) and not f.target.destroyed:
					f.target.hit(95.,f.target.global_position,Vector2.ZERO,effect(32))
				blast(num,f.pos,265.,95.)
			continue
		var elapsed: float = time-f.born
		if f.next>time: continue
		match num:
			6,23,24:
				var reach := 122. * (1.4 if Run.chip_set(23,2) else 1.)
				if elapsed>.24 and (near(p,f.pos,f.h,reach) or (signature=="highscore" and ((f.pos-wing)*ISO).length()<130. and absf(f.h-p.height)<35.)):
					if collect(f): fields.erase(f)
			9:
				f.next = time+.5
				if near(p,f.pos,f.h,f.r): p.heal(p.max_health*.025)
			13,26:
				f.next = time+.2
				for n in enemies:
					if near(n,f.pos,f.h,((f.b-f.pos)*ISO).length()+80.) and ray_dist(n.global_position,f.pos,f.b)<55.:
						deal(n,12. if num==13 else 16.,num,f.pos)
			14:
				if f.has("worker"):
					if not is_instance_valid(f.target) or f.target.dead: fields.erase(f)
					else:
						f.pos = f.pos.move_toward(f.target.global_position,130.)
						if f.pos.distance_to(f.target.global_position)<30.:
							fields.erase(f)
							blast(14,f.pos,170.,45.)
			16,18:
				if elapsed<.35: continue
				for n in enemies:
					if near(n,f.pos,f.h,160.):
						fields.erase(f)
						blast(num,f.pos,258.,150. if num==16 else 85.)
						if num==18:
							for other in enemies:
								if near(other,f.pos,f.h,258.): other.set_meta("set_slow",time+2.5)
						break
			19:
				for n in enemies:
					if near(n,f.pos,f.h,f.r): n.set_meta("set_time",time+.13)
			28:
				var n = f.target
				if not near(n,p.global_position,p.height,1500.):
					fields.erase(f)
					continue
				f.next = time+.45
				var before: float = n.health
				deal(n,9.,28)
				if is_instance_valid(n): heal(maxf(0.,before-n.health)*.5)
			34:
				var n = closest(f.pos,f.h)
				if n:
					f.next = time+.63
					launch(f.pos,f.h,f.pos.direction_to(n.global_position),22.,34,n,f.hue)
	for n in victims.keys():
		if not victims.has(n): continue
		if not is_instance_valid(n) or n.dead:
			victims.erase(n)
			continue
		var v: Dictionary = victims[n]
		for key in v.keys():
			if not v.has(key): continue
			var rec: Array = v[key]
			if time>=rec[0]:
				v.erase(key)
				if key=="bleed": bleeding.erase(n)
			elif time>=rec[1]:
				rec[1] = time+.5
				deal(n,rec[2],rec[3],Vector2.INF,"poison" if key=="venom" else key)
		if not v: victims.erase(n)
	for n in bleeding.keys():
		if not is_instance_valid(n) or n.dead: bleeding.erase(n)
	for hit in echoes.duplicate():
		if hit[0]<=time and hit in echoes:
			echoes.erase(hit)
			deal(hit[1],hit[2],hit[3])
	for n in marked.duplicate():
		if not is_instance_valid(n) or n.dead or time>n.get_meta("set_launch",0.):
			marked.erase(n)
			continue
		var impact: bool = n.get_slide_collision_count()>0
		for other in enemies:
			if other!=n and near(other,n.global_position,n.height,116.):
				deal(other,65.,2)
				impact = true
				break
		if impact:
			marked.erase(n)
			if "_launched" in n: n._launched = false
			pulse(2,n.global_position,n.height,146.)
			deal(n,65.,2)


func dot(n,kind: String,amount: float,num: int):
	var list: Dictionary = victims.get_or_add(n,{})
	list[kind] = [time+3.,list.get(kind,[0.,time+.46])[1],amount,num]
	if kind=="bleed": bleeding[n] = true


func projectile(b,ground: Vector2,to: Vector2) -> float:
	var speed := 1.
	for f in fields:
		if f.has("wave") or absf(b.height-f.h-80.)>91.: continue
		if f.num==19 and ((ground-f.pos)*ISO).length()<f.r: speed = .3
		if f.num==26 and Geometry2D.segment_intersects_segment(ground,to,f.pos,f.b)!=null: return 0.
	if plates:
		var diff: Vector2 = (ground-p.global_position)*ISO
		var next: Vector2 = (to-p.global_position)*ISO
		if diff.length()>178. and next.length()<=178. and absf(b.height-p.height-80.)<=95.:
			var sector := posmod(floori((diff.angle()+PI/3.)*3./TAU),3)
			if plates[sector]>0.:
				plates[sector] -= b.damage
				return 0.
	return speed


func return_fire():
	if not trigger("reflect",8.): return
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if not b is Bullet or b.is_queued_for_deletion(): continue
		var ground: Vector2 = b.global_position+Vector2.DOWN*b.height
		if not near(p,ground,p.height,maxf(360.,Run.power("full_circuit"))): continue
		var owner_foe = b.info.get("attacker")
		var target = owner_foe if is_instance_valid(owner_foe) and owner_foe.get("dead")==false else closest(ground,p.height)
		var dir: Vector2 = ground.direction_to(target.global_position) if target else -b.direction
		launch(ground,p.height,dir,b.damage,22,target)
		b.remove_from_group("enemy_bullet")
		b.set_physics_process(false)
		b.queue_free()
	pulse(22,p.global_position,p.height,360.)


func detonate(pos: Vector2,h: float,dir: Vector2):
	pulse(27,pos,h,385.)
	for n in foes():
		if near(n,pos,h,385.):
			if n.has_method("stagger") and not boss(n): n.stagger(.3,n.global_position.direction_to(pos)*740.)
			deal(n,150.,27,pos)
