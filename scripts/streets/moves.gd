extends "res://scripts/streets/support.gd"
## Attack timing is advanced by the owning NPC, never by wall-clock timers.
## All marks below are world-space feet positions. Graphics project them once.
const Shot = preload("res://scripts/streets/shot.gd")
const ISO := Vector2(1,1.6)
const CUES := {
	"bouncer":"brute","courier":"gearhead_deploy","graffiti_artist":"chemist_spit",
	"paramedic":"chemist_mix","gambler":"shinobi_strike","butcher":"toad_tongue",
	"skater":"shinobi_leap","welder":"chemist_pressure","magician":"clipper_charged",
	"armadillo":"brute_frenzy","jellyfish":"rat_shock","chameleon":"toad_tongue",
	"spider":"crab_lock","porcupine":"clipper","anglerfish":"ferret_bite","kangaroo":"brute",
	"conductor":"clipper","tax_collector":"crab_claw","undertaker":"chemist_ring",
	"locksmith":"gearhead_deploy","traffic_controller":"surge_charge","marionettist":"gearhead_deploy"
}
const SUITS := ["HEARTS","SPADES","DIAMONDS","CLUBS"]
const LANES := [-105.,0.,105.]
var landed := false
var bounces := 0
var suit := 0
var cup := 0
var side := Vector2.ZERO
var end := Vector2.ZERO
var sweep := Vector2.ZERO
var damage_tick := 0.


func prepare():
	landed = false
	damage_tick = 0.
	bounces = 0
	side = a.aim.orthogonal()
	end = a.mark
	from_scrap = Vector2.INF
	match a.kind:
		"paramedic": find_patient()
		"magician": cup = randi_range(0,2)
		"gambler":
			suit = (a.turn-1)%4
			a._say(SUITS[suit],"orange")
		"graffiti_artist","chameleon","butcher":
			end = a.origin+a.aim*(a.aim_range/(a.aim*ISO).length())
		"welder": sweep = a.aim.rotated(-.78)


func release():
	EnemyAudio.play(a,CUES[a.kind],EnemyAudio.Lane.ATTACK)
	match a.kind:
		"paramedic":
			if not start_link(): volley(1,0.,"bolt",Color("56ffb9"))
		"gambler":
			volley([3,1,5,2][suit],[.27,0.,.16,.26][suit],"card",Color("ffcd5e"))
		"jellyfish":
			conduct()
			hit_circle(a.origin,266.,1.,{"kind":"beam","electric":true})
		"spider": volley(1,0.,"web",Color("a9eaff"))
		"porcupine":
			volley(7,.225,"quill",Color("ffb63c"))
			a.vulnerable = a.duration
		"conductor": beat(0)
		"tax_collector":
			levy()
			volley(3,.29,"bolt",Color("d7ff4d"))
		"undertaker","locksmith":
			summon()
			volley(3,.2,"bolt",Color("28ffe5"))
		"marionettist":
			if not has_doll(1): volley(1,0.,"bolt",Color("ff3d9d"))


func advance(before: float, t: float):
	damage_tick -= t-before
	match a.kind:
		"bouncer":
			rush(t-before,430.,94.,1.,380.)
		"courier":
			if t<.61: slide(side*Vector2(1.,.5)*(1. if a.turn%2 else -1.)*295.*(t-before))
			if before<.94 and t>=.94: explode(a.mark,109.)
		"graffiti_artist":
			if t>=.82 and t<2. and damage_tick<=0 and in_line(a.origin,end,57.):
				strike(1.,{"kind":"beam"})
				damage_tick = .58
		"paramedic": heal(t-before)
		"gambler":
			if before<.2 and t>=.2:
				if suit==1: volley(1,0.,"card",Color("ffcd5e"))
				if suit==3: volley(3,.26,"card",Color("ffcd5e"))
		"butcher":
			if before<.11 and t>=.11 and in_line(a.origin,end,43.):
				strike(.22,{"kind":"melee","knockback":700.},-a.aim)
			if before<.52 and t>=.52 and a.aim.dot(a.global_position.direction_to(a.player.global_position))>-.05:
				EnemyAudio.play(a,"shinobi_strike")
				hit_circle(a.global_position,153.,1.,{"kind":"melee","bleed":1.5})
		"skater":
			var speed := 865. if a.terrain_kind=="rail" else 625.
			rush(t-before,speed,95.,1.,225.)
		"welder":
			if t<.92:
				sweep = a.aim.rotated(lerpf(-.78,.78,t/.92))
				if damage_tick<=0 and in_line(a.origin,a.origin+sweep*260.,54.):
					strike(1.,{"kind":"beam"})
					damage_tick = .48
			elif damage_tick<=0 and in_heat(a.player.global_position):
				strike(.6,{"kind":"beam"})
				damage_tick = .52
		"magician":
			if before<1.5 and t>=1.5: explode(cup_pos(cup,1.5),97.)
		"armadillo":
			rush(t-before,680.,97.,1.,285.)
		"jellyfish":
			if before<.52 and t>=.52:
				hit_circle(a.origin,266.,.6,{"kind":"beam","electric":true})
		"chameleon":
			if before<.1 and t>=.1 and in_line(a.origin,end,43.):
				strike(1.,{"kind":"melee","lab_slow":.28})
		"spider":
			if t>=.4: rush(t-before,655.,85.,1.,80.)
		"porcupine":
			if before<.31 and t>=.31: volley(6,.225,"quill",Color("ffb63c"))
		"anglerfish":
			rush(t-before,630.,90.,1.,140.)
		"kangaroo":
			if before<.34 and t>=.34:
				landed = false
				EnemyAudio.play(a,"brute",EnemyAudio.Lane.ATTACK,.06,1.25)
			rush(t-before,400. if t<.34 else 265.,110.,.7 if t<.34 else 1.,145. if t<.34 else 420.)
		"conductor":
			for i in [1,2]:
				if before<i*.42 and t>=i*.42: beat(i)
		"traffic_controller":
			for i in 3:
				var start := .22*i
				if t>=start and t<start+.76 and not landed and near(car(i,t),82.):
					strike(1.,{"kind":"melee","knockback":480.})
					landed = true
		"marionettist":
			if has_doll(0) and before<.39 and t>=.39:
				hit_circle(a.mark,98.,1.45,{"kind":"melee"})
			for trigger in [.22,.74,1.26]:
				if has_doll(1) and before<trigger and t>=trigger:
					volley(1,0.,"bolt",Color("ff45b1"),dolls[1].position)


func has_doll(index: int) -> bool:
	return index<dolls.size() and is_instance_valid(dolls[index]) and not dolls[index].is_queued_for_deletion()


func beat(i: int):
	EnemyAudio.play(a,"clipper",EnemyAudio.Lane.ATTACK,.05,.85+.14*i)
	volley(3 if i!=1 else 4,.23,"note",Color("ffcd4c") if i!=1 else Color("ff557a"),Vector2(-67 if i!=1 else 67,0))


func cup_pos(i: int, time: float) -> Vector2:
	var slot := i-1
	var k := smoothstep(.22,.65,time)
	var other := ((i+1)%3)-1
	var x := lerpf(slot,other,k)
	x = lerpf(x,((i+2)%3)-1,smoothstep(.68,1.1,time))
	var arc := sin(PI*k)+sin(PI*smoothstep(.68,1.1,time))
	return a.mark+Vector2(x*122.,(i-1)*arc*47.)


func car(i: int, time: float) -> Vector2:
	return a.mark+side*LANES[i]+a.aim*lerpf(-400.,400.,clampf((time-.22*i)/.76,0.,1.))


func in_heat(point: Vector2) -> bool:
	var ray: Vector2 = point-a.origin
	return ray.length()<=258. and absf(a.aim.angle_to(ray))<.78


func near(point: Vector2,radius: float) -> bool:
	return ((a.player.global_position-point)*ISO).length()<=radius


func in_line(start: Vector2, stop: Vector2, width: float) -> bool:
	var p: Vector2 = a.player.global_position
	return Geometry2D.get_closest_point_to_segment(p,start,stop).distance_to(p)<=width


func power() -> float:
	return a.shoot_damage*Run.enemy_damage_mult()*(1.+a._damage_boost if a.buffs.has("gun") else 1.)


func strike(mult: float, info: Dictionary, axis := Vector2.ZERO):
	var foe = a.player
	if not is_instance_valid(foe) or foe.dead or absf(foe.height-a.height)>40. or not a.clear_path(foe.global_position): return
	info.attacker = a
	if a.confuse_timer>0: info.controlled_by = "neural_hijack" if a._hijacked else "false_reality"
	foe.hit(power()*mult,foe.global_position-Vector2(0,foe.height+75.),a.aim if axis==Vector2.ZERO else axis,info)


func hit_circle(point: Vector2, radius: float, mult: float, info: Dictionary):
	if near(point,radius): strike(mult,info)


func explode(point: Vector2, radius: float):
	EnemyAudio.at(a,point,"moth_blast")
	hit_circle(point,radius,1.,{"kind":"explosive","knockback":190.})
	var floor_map = a.get_tree().get_first_node_in_group("street_terrain")
	if floor_map: floor_map.blast(point,radius,a.height)


func conduct():
	var floor_map = a.get_tree().get_first_node_in_group("street_terrain")
	if not floor_map: return
	var at: Vector2i = floor_map.world_key(a.global_position)
	for x in range(-2,3):
		for y in range(-2,3):
			var key := at+Vector2i(x,y)
			var tile: Dictionary = floor_map.tiles.get(key,{})
			if tile.get("kind")=="water" and absf(tile.lift-a.height)<15. and ((floor_map.world_center(key)-a.global_position)*ISO).length()<=270.:
				floor_map.conduct(key)


func slide(step: Vector2):
	if a.root_timer>0 or not a._can_step(step): return null
	var result = a.move_and_collide(step)
	a._update_height()
	return result


func rush(dt: float, speed: float, radius: float, mult: float, push: float):
	var step: Vector2 = a.aim*speed*dt
	var collision = slide(step)
	if not landed and near(a.global_position,radius):
		strike(mult,{"kind":"melee","knockback":push})
		landed = true
	if collision and a.kind=="armadillo" and collision.get_collider() is StaticBody2D:
		a.aim = a.aim.bounce(collision.get_normal())
		a._face(a.aim*2.)
		bounces += 1
		EnemyAudio.play(a,"crab_claw")
		if bounces>=2:
			a.vulnerable = 1.5
			a.stagger(.75)


func volley(count: int, spacing: float, style: String, color: Color, offset := Vector2.ZERO):
	var skip: Array[RID] = []
	for actor in a.get_tree().get_nodes_in_group("npc"):
		if actor.dead or actor.get_world_2d()!=a.get_world_2d(): continue
		if actor!=a and (a.confuse_timer>0. or (a.has_meta("gang") and actor.get_meta("gang",a.get_meta("gang"))!=a.get_meta("gang"))): continue
		skip.append(actor.get_rid())
		for sensor in ["Hitbox","FeetHitbox"]:
			if actor.has_node(sensor): skip.append(actor.get_node(sensor).get_rid())
	var source: Vector2 = a.global_position+offset
	var axis := source.direction_to(a.mark)
	if axis==Vector2.ZERO: axis = a.aim
	if a.scramble_timer>0: axis = axis.rotated(randf_range(-.7,.7))
	for i in count:
		var b = Shot.take(Shot)
		b.style = style
		b.suit = suit
		b.exclude = skip
		b.height = a.height+minf(95.,a.sprite.pixel_height*.59)
		b.direction = axis.rotated((i-(count-1)*.5)*spacing)
		b.max_distance = a.aim_range+275.
		b.damage = power()
		b.speed = 760. if style=="web" else 640.
		b.color = color
		b.info = {"attacker":a,"kind":"bullet"}
		if style=="web": b.info.lab_slow = .44
		if a.confuse_timer>0: b.info.controlled_by = "neural_hijack" if a._hijacked else "false_reality"
		b.position = a.get_parent().to_local(source+Vector2.UP*b.height)
		a.get_parent().add_child(b)
