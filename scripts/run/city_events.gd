extends Node2D
## One event per eligible city wave. Unclaimed deliveries survive until the player continues.
const CB = preload("res://scripts/map/cell_builder.gd")
const Offers = preload("res://scripts/run/event_offers.gd")
const Art = preload("res://scripts/run/city_event_art.gd")
const CONVOY_REWARD := 75
const EVENTS := {
	"storm":["NEON STORM","Dodge the rings / Lightning hits both sides",Color("da91ff"),"tune"],
	"rain":["NEON RAIN","Faster augment recharge / Stand in puddles for more",Color("4cecff"),"heal"],
	"flood":["FLASH FLOOD","Reach high ground before the surge",Color("569dff"),"route"],
	"supply":["SUPPLY DROP","Find the cargo flare / Pick a package",Color("59ffce"),"bonus"],
	"convoy":["ARMORED CONVOY","Destroy the truck for %d Scrap" % CONVOY_REWARD,Color("ffad36"),"contract"],
	"market":["BLACK MARKET","Find the dealer / One deal per visit",Color("d688ff"),"station_fence"],
	"gang":["GANG WAR","Two crews fight over the streets",Color("ff5996"),"beacon"],
	"gridlock":["RED LIGHT RUSH","Gridlock   /   Dodge the marks and sidestep the charge",Color("ff514d"),"vault"],
	"train":["MIDNIGHT EXPRESS","Leave the tracks / Collect the cargo",Color("ffc548"),"route"],
	"ufo":["UFO SIGHTING","Enter the tractor beam for an experimental buff",Color("83ff89"),"inspect"]
}
const ISO := Vector2(1,.5)
const RADIUS := 205.
const WARNING := 1.6
var rng := RandomNumberGenerator.new()
var active := ""
var gridlock_seen := false
var actor
var director
var time := 0.
var countdown := 0.
var point := Vector2.ZERO
var lift := 0.
var supply_available := false
var flash := 0.
var vehicle
var stock := []
var puddles := []
var axis := Vector2.RIGHT
var crossed := {}
var cycle := 0
var claimed := false
var next_target := 0.
var landed := false
var menu
var ground := Node2D.new()


func _ready():
	z_index = 25
	z_as_relative = false
	ground.z_as_relative = false
	ground.z_index = -7
	add_child(ground)
	ground.draw.connect(func(): Art.floor_fx(self,ground))


func roll(wave: int, percent: float) -> String:
	if wave <= 1 or wave in Run.Difficulty.BOSS_ROUNDS or rng.randf()*100. >= percent:
		return ""
	var choices := EVENTS.keys()
	if gridlock_seen:
		choices.erase("gridlock")
	return choices[rng.randi_range(0,choices.size()-1)]


func begin(owner_director, id: String, roster: Array):
	finish()
	director = owner_director
	actor = director._player()
	active = id
	time = 0.
	cycle = 0
	next_target = 0.
	claimed = false
	landed = false
	flash = 0.
	vehicle = null
	if id=="":
		return
	MenuAudio.play(EVENTS[id][3])
	match id:
		"gridlock":
			gridlock_seen = true
		"supply","market":
			supply_available = true
			_place_supply()
			stock = Offers.roll(self,id=="market")
		"rain":
			_seed_rain()
		"storm":
			countdown = 4.
		"train","flood","ufo":
			_track()
		"gang":
			roster.append_array(["h1","h1","h1","h1"])
	queue_redraw()


func modify(foe):
	if active=="gang" and foe.get_script()==preload("res://scripts/npc_wander.gd"):
		var side: int = director.alive.filter(func(e): return e.has_meta("gang")).size()%2
		foe.set_meta("gang",side)
		foe.bullet_color = Color("fe509b") if side==0 else Color("38eeff")
		foe.sprite.self_modulate = foe.bullet_color.lerp(Color.WHITE,.38)
		foe.nameplate.name_text = "Viper" if side==0 else "Circuit"


func finish(keep_drop := false):
	if keep_drop and supply_available:
		return
	active = ""
	supply_available = false
	puddles.clear()
	crossed.clear()
	stock.clear()
	queue_redraw()
	ground.queue_redraw()


func can_collect() -> bool:
	return supply_available and landed and not is_instance_valid(menu) and director.districts.active=="" and _inside(actor,165.)


func collect():
	if not can_collect() or get_tree().paused:
		return
	menu = Offers.new()
	menu.event = self
	add_child(menu)


func _place_supply():
	var nav: RID = actor.get_world_2d().navigation_map
	point = actor.global_position
	lift = actor.height
	# Stay on this deck with a direct path. Tight corners fall back to the player.
	var angle := rng.randf()*TAU
	for i in 24:
		var offset := Vector2.RIGHT.rotated(angle+i*TAU/12.)*Vector2(1,.5)*(500 if i<12 else 265)
		var want := point+offset
		var spot := NavigationServer2D.map_get_closest_point(nav,want)
		if spot.distance_to(want)>36 or actor.test_move(actor.global_transform,spot-point):
			continue
		var floor_at := CB.WalkableScript.level_height(get_tree(),spot,actor.on_piece)
		if floor_at[1]==actor.on_piece and absf(floor_at[0]-lift)<30:
			point = spot
			lift = floor_at[0]
			return


func _inside(unit, radius: float) -> bool:
	return absf(unit.height-lift)<45 and ((unit.global_position-point)*Vector2(1,2)).length() <= radius


func _seed_rain():
	puddles.clear()
	for i in 7:
		_place_supply()
		puddles.append([point,lift])
	puddles.append([actor.global_position,actor.height])


func _track():
	crossed.clear()
	point = actor.global_position
	lift = actor.height
	axis = Vector2(1,1 if cycle%2==0 else -1).normalized()
	if active=="ufo":
		_place_supply()
		countdown = 5.
	else:
		countdown = 3.


func _gang():
	if time<next_target:
		return
	next_target = time+.45
	for foe in director.alive:
		if not foe.has_meta("gang") or foe.confuse_timer>0:
			continue
		var target = actor
		var distance: float = foe.global_position.distance_to(actor.global_position)
		for other in director.alive:
			if other.get_meta("gang",-1) != 1-foe.get_meta("gang"):
				continue
			var d: float = foe.global_position.distance_to(other.global_position)
			if d<distance:
				distance = d
				target = other
		foe.player = target
		foe._see_player_at()
		if foe.state!=foe.State.CHASE:
			foe._set_state(foe.State.CHASE)


func _traffic(delta: float):
	var previous := countdown
	countdown -= delta
	if previous>1.5 and countdown<=1.5:
		MenuAudio.play("route")
	var flood := active=="flood"
	if countdown<=0:
		var nose := -1450.-countdown*1850.
		var tail := nose-(310. if flood else 1034.)
		for unit in [actor]+director.alive.duplicate()+get_tree().get_nodes_in_group("loose_pickup"):
			if not is_instance_valid(unit) or crossed.has(unit):
				continue
			var loot: bool = unit.is_in_group("loose_pickup")
			var h: float = unit.lift if loot else unit.height
			if (flood and h>35.) or (not flood and absf(h-lift)>42.):
				continue
			var local: Vector2 = (unit.global_position-point)/ISO
			var dist := local.dot(axis)
			if dist>nose or dist<tail-delta*1850. or absf(local.dot(axis.orthogonal()))>(1250. if flood else 110.):
				continue
			if flood:
				var step := axis*ISO*minf(540.*delta,28.)
				if loot:
					var spot := NavigationServer2D.map_get_closest_point(actor.get_world_2d().navigation_map,unit.global_position+step)
					if spot.distance_to(unit.global_position+step)<5:
						unit.global_position = spot
				elif unit==actor:
					if actor._can_step(step):
						actor.move_and_collide(step)
				elif unit.has_method("stagger"):
					unit.stagger(.23,axis*ISO*620.)
					crossed[unit] = true
			elif not loot:
				crossed[unit] = true
				unit.hit(22. if unit==actor else 155.,unit.global_position-Vector2(0,h+90),axis,{"kind":"hazard","source_name":"Midnight Express"})
				if active=="":
					return
		if not flood and cycle<3 and previous>-1.42 and countdown<=-1.42:
			var drop := preload("res://scripts/run/train_cargo.gd").new()
			drop.player = actor
			drop.lift = lift
			director.get_parent().add_child(drop)
			drop.global_position = point
			MenuAudio.play("chest")
			director.stations.notice("Train cargo landed   /   Walk over the gold case")
	if countdown < -2.1:
		cycle += 1
		_track()


func _abduct():
	if countdown<=2. and not claimed and _inside(actor,165.):
		claimed = true
		var buff: String = ["speed","gun","cooldown"][rng.randi_range(0,2)]
		actor._start_buff(buff,15.)
		director.stations.notice("Alien tech   /   "+{"speed":"Super speed","gun":"Rapid fire","cooldown":"Fast dash recharge"}[buff]+"   15s")
		MenuAudio.play("upgrade")
	if countdown<=0:
		for foe in director.alive.duplicate():
			if _inside(foe,165.) and foe.get("is_elite")!=true and not foe.is_in_group("corrupted_rival"):
				var rig = foe.get_node_or_null("Sprite")
				foe.hit(foe.max_health*5.,foe.global_position,Vector2.UP,{"kind":"hazard","source_name":"Tractor beam"})
				if is_instance_valid(rig) and foe.dead:
					var beam = rig.create_tween().set_parallel()
					beam.tween_property(rig,"scale",Vector2.ONE*.01,.46)
					beam.tween_property(foe,"position:y",foe.position.y-345.,.46).set_trans(Tween.TRANS_QUAD)
					MenuAudio.play("tune",1.4)
				break
		if active=="ufo":
			cycle += 1
			_track()


func tick(delta: float):
	if active=="" or actor.dead:
		return
	time += delta
	if supply_available and not landed and time>=1.2:
		landed = true
		MenuAudio.play("chest")
		if active=="supply":
			for foe in director.alive:
				if _inside(foe,275.) and foe.has_method("stagger"):
					foe.stagger(.55,point.direction_to(foe.global_position)*660.)
	match active:
		"rain":
			if not puddles.any(func(v): return actor.global_position.distance_to(v[0])<1200.):
				_seed_rain()
			var extra := .25
			for v in puddles:
				if absf(actor.height-v[1])<42 and ((actor.global_position-v[0])/ISO).length()<125:
					extra = .75
					break
			for i in 4:
				actor.abilities.cd_left[i] = maxf(0.,actor.abilities.cd_left[i]-delta*extra)
		"train","flood":
			_traffic(delta)
		"gang":
			_gang()
		"ufo":
			countdown -= delta
			_abduct()
	if active=="storm":
		flash = maxf(0.,flash-delta)
		var previous := countdown
		countdown -= delta
		if previous>WARNING and countdown<=WARNING:
			point = actor.global_position
			lift = actor.height
			MenuAudio.play("denied")
		if countdown<=0:
			countdown = 4.
			MenuAudio.play("vault",.68)
			flash = .32
			MenuAudio.play("beacon")
			if _inside(actor,RADIUS):
				actor.hit(18.,point-Vector2(0,lift+90),Vector2.ZERO,{"kind":"hazard","source_name":"Environment / city event"})
			for foe in director.alive.duplicate():
				if is_instance_valid(foe) and not foe.dead and _inside(foe,RADIUS):
					foe.hit(115.,foe.global_position-Vector2(0,lift+90),Vector2.ZERO,{"kind":"storm"})
	queue_redraw()
	ground.queue_redraw()


func secure_convoy(target: Node):
	if active!="convoy" or target!=vehicle or claimed or target.is_queued_for_deletion():
		return
	claimed = true
	preload("res://scripts/run/scrap_pickup.gd")._credit(actor,CONVOY_REWARD)
	director.stations.notice("Convoy destroyed   /   +%d Scrap banked" % CONVOY_REWARD)
	MenuAudio.play("reward")


func status() -> String:
	if active=="train":
		if get_tree().has_group("train_cargo"):
			return "Walk over gold cargo   /   15 Scrap each"
		if cycle>=3: return "All cargo delivered   /   Avoid the train"
		return "Clear the tracks   /   Cargo %d of 3 in %ds" % [cycle+1,maxi(0,ceili(countdown+1.42))]
	if active=="gridlock" and is_instance_valid(vehicle):
		return ["Closing in","RED   Leave the circles","AMBER   Sidestep","GREEN   Rush","Recovering"][vehicle.phase]
	if active=="convoy" and claimed:
		return "Cargo secured   /   +%d Scrap banked" % CONVOY_REWARD
	if active=="convoy" and is_instance_valid(vehicle) and not vehicle.is_queued_for_deletion():
		return "Truck escaping   %ds   /   +%d Scrap" % [maxi(0,ceili(14.-vehicle.age)),CONVOY_REWARD]
	if active=="convoy" and time>0:
		return "Truck escaped"
	if active=="ufo" and claimed:
		return "Buff claimed / Lure enemies into the beam"
	return EVENTS[active][1]


func draw_sky(c: Control):
	if active!="" and director.districts.active=="":
		Art.sky(self,c)


func _draw():
	if active!="" and director.districts.active=="":
		Art.world(self)

