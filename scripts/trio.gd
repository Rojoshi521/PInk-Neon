extends Node2D
## Combat state for the three specialist kits. The run owns kill milestones
## and the single continue so neither resets on a new floor.
signal signature_triggered

const Bullet = preload("res://scripts/effects/bullet.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const BLUE := Color("#38dfff")
const RED := Color("#ff394e")
const PURPLE := Color("#cc78ff")
const BOOSTS := ["DAMAGE", "SPEED", "FIRE RATE"]
# The player uses the live run. Deep Net riders supply a private build before reset.
var build = Run
@onready var p = get_parent()
var hero := ""
var clock := 0.0
var attack_time := 0.0
var bee_timer := 0.0
var barrier := 0.0
var pollen := {}
var returning := []
var heat := 0
var cooling := 0.0
var swings := 0
var angle := 0.0
var combo := 0
var pickups := []
var boost := ""
var duration := 0.0

const FLIGHT := 1.6
const RETURN := .5
const PIXEL_COST := 5.0
const RESTART := 25.0
var flights := {} # Launch number -> remaining time, including misses.
var launch := 0
var energy := 100.0
var recharge_delay := 0.0
var depleted := false
var swing_interval := 0.0
var free_opener := false

func specialized() -> bool:
	return hero in ["swarm", "hotwire", "highscore"]

func capacity() -> int:
	return roundi((build.HIVE_SIZE if hero == "swarm" else 100) * build.mult("mag"))

func unlimited() -> bool:
	return p.onslaught_time > 0 or p.storm_time > 0 or (boost != "" and build.skill("free_play"))

func pixel_cost() -> float:
	return 3. if combo >= 10 and build.skill("fever") else PIXEL_COST

func ready_to_attack() -> bool:
	if unlimited():
		return true
	match hero:
		"swarm":
			return flights.size() < capacity()
		"highscore":
			return not depleted and energy >= pixel_cost()
	return true

func spend() -> float:
	var first := false
	var free := unlimited()
	match hero:
		"hotwire":
			first = heat == 0
			swing_interval = p.fire_timer
		"swarm":
			first = flights.is_empty() and not free_opener
			launch += 1
			if not free:
				flights[launch] = FLIGHT
		"highscore":
			first = energy >= capacity() and not free_opener
			if not free:
				energy -= pixel_cost()
				depleted = energy < pixel_cost()
				if depleted:
					p.sfx.cue("empty")
				recharge_delay = .45
	free_opener = free
	return 1.0 + build.power("first_impression") if first else 1.0

func restore_energy(amount: float) -> void:
	energy = minf(capacity(), energy + amount)
	if depleted and energy >= RESTART:
		p.sfx.cue("recharged")
		depleted = false

func recover(delta: float) -> void:
	if not unlimited():
		free_opener = false
	var speed: float = build.mult("reload") * (1.0 + p.surge_amt)
	match hero:
		"swarm":
			var was_empty := flights.size() >= capacity()
			for id in flights.keys():
				flights[id] -= delta * speed
				if flights[id] <= .00001:
					flights.erase(id)
			if was_empty and flights.size() < capacity():
				p.sfx.cue("hive_ready",.55)
		"highscore":
			var charging := maxf(0, delta - recharge_delay)
			recharge_delay = maxf(0, recharge_delay - delta)
			restore_energy(charging * 40 * speed)

func combat_roll(fraction: float) -> void:
	match hero:
		"hotwire":
			p.fire_timer *= maxf(0, 1.0 - fraction)
		"swarm":
			var ids := flights.keys()
			ids.sort_custom(func(a,b): return flights[a] > flights[b])
			for id in ids.slice(0, maxi(1, floori(capacity()*fraction + .00001))):
				flights.erase(id)
		"highscore":
			restore_energy(capacity() * fraction)

func snapshot() -> Dictionary:
	match hero:
		"swarm":
			return {"flights":flights.duplicate()}
		"highscore":
			return {"energy":energy,"delay":recharge_delay,"depleted":depleted}
	return {}

func restore(data: Dictionary) -> void:
	if data.has("flights"):
		flights = data.flights.duplicate()
	elif data.has("energy"):
		energy = minf(capacity(), data.energy)
		recharge_delay = data.delay
		depleted = data.depleted

func reset() -> void:
	hero = build.character
	visible = specialized()
	flights.clear()
	energy = capacity()
	recharge_delay = 0
	depleted = false
	swing_interval = 0
	free_opener = false
	z_as_relative = false
	z_index = 26
	attack_time = 0
	bee_timer = 0
	barrier = 0. if build.skill("guard_duty") else build.passive_value("honeycomb")
	pollen.clear()
	returning.clear()
	heat = 4 if build.skill("jump_start") else 0
	cooling = 2. if heat else 0.
	swings = pulse_interval()-1 if build.skill("capacitor") else 0
	combo = 0
	pickups.clear()
	boost = ""
	duration = 0
	queue_redraw()

func pulse_interval() -> int:
	return build.trigger_interval("short_circuit")

func bees() -> int:
	var earned: int = build.trio_kills / (4 if build.skill("brood") else 5)
	return mini(earned+int(build.skill("foundress")), int(build.passive_value("hive_mind")))

func bonus() -> float:
	return minf(75 if build.skill("high_roller") else 50, combo * build.passive_value("combo_counter"))

func rate() -> float:
	return 1.0 + heat * build.passive_value("overclock") * .01 + (.35 if boost == "FIRE RATE" else 0.0)

func block() -> bool:
	if hero != "swarm" or barrier > 0:
		return false
	barrier = build.passive_value("honeycomb")
	if build.skill("wax_seal"):
		p.restore_shield(12)
	if build.skill("safe_return"):
		flights.clear()
	if build.skill("hive_burst"):
		_burst(global_position,320,40,BLUE,"honeycomb")
	signature_triggered.emit()
	p.sfx.cue("honeycomb")
	p._say("HONEYCOMB", "blue")
	return true

func revive() -> bool:
	if hero != "highscore" or build.extra_life_used:
		return false
	build.extra_life_used = true
	p.health = p.max_health * build.passive_value("extra_life") * .01
	p.invulnerable = 4. if build.skill("spawn_guard") else 2.
	if build.skill("respawn"):
		restore_energy(capacity())
	if build.skill("retry"):
		p.restore_shield(30)
	if build.skill("checkpoint"):
		p.dash_charges = p.max_dash_charges()
	if build.skill("continue_plus"):
		combo = maxi(10,combo)
	if build.skill("game_over"):
		_burst(global_position,520,100,PURPLE,"revive")
	signature_triggered.emit()
	p.sfx.cue("extra_life")
	p._say("1 UP", "purple")
	return true

func mark(foe: Node, damage: float, info: Dictionary) -> float:
	if pollen.has(foe):
		damage *= 1.0 + build.passive_value("pollination") * .01
	if flights.has(info.get("launch", -1)):
		flights[info.launch] = minf(RETURN, flights[info.launch])
	if info.get("stinger", false):
		pollen[foe] = 9. if build.skill("sticky_pollen") else 5.
		if info.get("kind") == "companion" and build.skill("worker_guard"):
			p.restore_shield(1)
		returning.append({"at":foe.global_position - Vector2(0,foe.height+100), "age":0.0})
	return damage

func _burst(at: Vector2, radius: float, damage: float, tint: Color, kind: String):
	Explosion.blast(p.get_parent(),at,radius,damage,tint,{"player":true,"kind":kind})

func _pollination_targets(foe: Node) -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n): return n!=foe and p.passives._hostile(n))

func killed(foe: Node) -> void:
	if not visible:
		return
	build.trio_kills += 1
	match hero:
		"swarm":
			if build.skill("fast_repair"):
				barrier = maxf(0,barrier-.5)
			var interval := 4 if build.skill("brood") else 5
			if build.trio_kills % interval == 0 and build.trio_kills / interval <= int(build.passive_value("hive_mind")):
				p.sfx.cue("hive_mind")
			if pollen.erase(foe):
				if build.skill("harvest"):
					p.heal(3)
				if build.skill("seed_bank") and not flights.is_empty():
					flights.erase(flights.keys()[0])
				if build.skill("bloom"):
					_burst(foe.global_position,205,25,BLUE,"bloom")
				var limit := 6 if build.skill("crosswind") else 3
				var left := limit
				for target in _pollination_targets(foe):
					if foe.global_position.distance_to(target.global_position) <= 550:
						pollen[target] = 9. if build.skill("sticky_pollen") else 5.
						left -= 1
						if left == 0:
							break
				if left < limit:
					p.sfx.cue("pollination",.55)
		"hotwire":
			if build.trio_kills % build.trigger_interval("scrap_metal") == 0:
				p.sfx.cue("scrap_metal")
				p.restore_shield(build.passive_value("scrap_metal"))
				if build.skill("salvage_kit"):
					p.heal(5)
				if build.skill("reclaimer"):
					_pulse()
		"highscore":
			combo += 1
			if build==Run: Run.mastery.session.record(0,combo)
			p.sfx.cue("combo_counter",.16,1.0 + .04 * mini(combo,10))
			restore_energy(15 if build.skill("bonus_hit") else 10)
			if boost != "" and build.skill("time_bonus"):
				duration = maxf(duration,minf(15,duration+.5))
			if build.trio_kills % build.trigger_interval("power_up") == 0:
				pickups.append({"at":foe.global_position, "lift":foe.height, "life":15.0, "kind":BOOSTS.pick_random()})

func tick(delta: float) -> void:
	if not visible:
		return
	clock += delta
	attack_time = maxf(0, attack_time - delta)
	match hero:
		"swarm":
			barrier = maxf(0, barrier - delta)
			for foe in pollen.keys():
				if not is_instance_valid(foe) or foe.dead or pollen[foe] <= delta:
					pollen.erase(foe)
				else:
					pollen[foe] -= delta
			for i in range(returning.size()-1,-1,-1):
				returning[i].age += delta
				if returning[i].age >= .5:
					returning.remove_at(i)
			bee_timer -= delta
			if bee_timer <= 0 and bees() > 0:
				bee_timer = .55 if build.skill("rapid_hive") else .85
				var target := nearest(global_position, Vector2.ZERO, 1050)
				if target:
					for i in bees():
						_sting(i, target)
		"hotwire":
			cooling = maxf(0, cooling - delta)
			if cooling <= 0 and heat > 0:
				heat = heat-1 if build.skill("full_throttle") else 0
				cooling = .4 if heat else 0.
		"highscore":
			duration = maxf(0, duration - delta)
			if duration <= 0:
				boost = ""
			for item in pickups.duplicate():
				item.life -= delta
				if global_position.distance_to(item.at) < (330 if build.skill("loot_magnet") else 110) and absf(p.height - item.lift) < 80:
					p.sfx.cue("power_up")
					if build.skill("recharge"):
						restore_energy(capacity())
					if build.skill("double_prize"):
						p.restore_shield(15)
						p.heal(5)
					boost = item.kind
					duration = build.passive_value("power_up")
					p._say(boost + " +35%", "purple")
					pickups.erase(item)
				elif item.life <= 0:
					pickups.erase(item)
	queue_redraw()

func nearest(from: Vector2, dir: Vector2, reach: float) -> Node:
	var best: Node
	for foe in get_tree().get_nodes_in_group("npc"):
		if not p.passives._hostile(foe):
			continue
		var offset: Vector2 = foe.global_position - from
		if dir != Vector2.ZERO and absf(dir.angle_to(offset)) > deg_to_rad(p.current_spread):
			continue
		if offset.length() < reach and _clear(from, foe):
			reach = offset.length()
			best = foe
	return best

func _clear(from: Vector2, target: Node) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, target.global_position, 1, [p.get_rid()])
	var wall := get_world_2d().direct_space_state.intersect_ray(ray)
	return wall.is_empty() or wall.collider == target or wall.collider.get_parent() == target

func _orbit(i: int) -> Vector2:
	var t := clock * 2.4 + TAU * i / maxi(1, bees())
	return Vector2(120*cos(t), -150 - p.height + 50*sin(t))

func companion_damage() -> float:
	return (8. if build.skill("venom_sac") else 5.)*build.mult("dmg")

func _sting(i: int, target: Node) -> void:
	var b := Bullet.take(Bullet) as Bullet
	var pos := _orbit(i)
	b.height = -pos.y
	b.direction = (target.global_position - global_position - Vector2(pos.x,0)).normalized()
	b.speed = 1600
	b.max_distance = 1300
	b.color = BLUE
	b.damage = companion_damage()
	b.pierce = int(build.skill("twin_sting"))
	b.info = {"player":true, "kind":"companion", "stinger":true}
	b.seeking = target
	b.exclude = [p.get_rid(), p.hitbox.get_rid(), p.feet_hitbox.get_rid()]
	p.get_parent().add_child(b)
	b.global_position = global_position + pos

func attack(dir: Vector2) -> void:
	attack_time = .16
	angle = dir.angle()
	if hero == "hotwire":
		var gain := 2 if build.skill("flywheel") else 1
		if heat < 10 and heat+gain >= 10:
			p.sfx.cue("overclock")
		heat = mini(10, heat + gain)
		cooling = 2.0 * build.mult("mag")
		swings += 1
		if swings >= pulse_interval():
			swings = 0
			_pulse()

func _pulse() -> void:
	var damage: float = (build.passive_value("short_circuit") + (heat*3 if build.skill("static") else 0))*build.mult("dmg")
	_discharge(damage)
	if build.skill("echo_coil"):
		get_tree().create_timer(.35,false,true).timeout.connect(_discharge.bind(damage*.5))

func _discharge(damage: float) -> void:
	if hero == "hotwire" and not p.dead:
		if build.skill("feedback"):
			p.restore_shield(5)
		signature_triggered.emit()
		p.sfx.cue("short_circuit")
		Explosion.blast(p.get_parent(),global_position,459 if build.skill("wide_arc") else 340,damage,
				RED,{"player":true,"kind":"short_circuit"})

# Query the same floor layers as a player projectile. Multiple hitboxes on a
# single target must never multiply a swing's damage.
func sweep(dir: Vector2, damage: float, info: Dictionary) -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = p.weapon_range()
	query.shape = circle
	query.transform.origin = global_position
	query.collision_mask = 1 | 8 | (1 << 10) | preload("res://scripts/lamp_colors.gd").TARGET_MASK
	query.collide_with_areas = true
	query.exclude = [p.get_rid(), p.hitbox.get_rid(), p.feet_hitbox.get_rid()]
	var seen := {}
	var healed := false
	if heat >= 10 and build.skill("redline"):
		damage *= 1.3
	get_tree().call_group("mutation_city","area_damage",global_position,p.height,circle.radius,damage,dir,deg_to_rad(p.current_spread))
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 128):
		var target = hit.collider
		if not target.has_method("hit"):
			target = target.get_parent()
		if target == null or target == p or seen.has(target) or not target.has_method("hit"):
			continue
		seen[target] = true
		var offset: Vector2 = target.global_position - global_position
		if offset.length() > circle.radius or absf(dir.angle_to(offset)) > deg_to_rad(p.current_spread):
			continue
		if target.is_in_group("npc") and not p.passives._hostile(target):
			continue
		if _clear(global_position, target):
			if not healed and target.is_in_group("npc") and build.skill("magnet"):
				p.restore_shield(2)
				healed = true
			target.hit(damage, target.global_position - Vector2(0,100+p.height), offset.normalized(), info.duplicate())

# The paired arms trail the leading claw. Forward reach is capped at the
# actual sweep radius, with a short retract at the end of each swing.
func _clamp_arc(chest: Vector2, t: float, half: float, radius: float) -> void:
	var sweep_sign := 1. if swings % 2 else -1.
	var metal := Color("241429")
	var fade := 1.-smoothstep(.65,1.,t)
	draw_arc(chest,radius,angle-half,angle+half,40,Color(RED,.45*fade),5,true)
	for arm in [-1,1]:
		var progress := smoothstep(0.,.86,t-.08*arm)
		var tip := angle+lerpf(-half,half,progress)*sweep_sign
		var axis := Vector2.from_angle(tip)
		var normal := axis.orthogonal()
		var extend := (.62+.38*smoothstep(0.,.2,t))*(1.-.72*smoothstep(.76,1.,t))
		var dist := (radius-49.)*extend*(.89 if arm<0 else 1.)
		var wrist := chest+axis*dist
		var socket: Vector2 = chest+Vector2(0,15)+Vector2.from_angle(angle)*32.+normal*arm*9.
		var elbow: Vector2 = socket.lerp(wrist,.47)+normal*arm*(32.+24.*sin(PI*t))
		var pts := PackedVector2Array([socket,elbow,wrist])
		draw_polyline(pts,metal,19.,true)
		draw_polyline(pts,Color("97233a"),12.,true)
		draw_polyline(pts,RED,4.,true)
		for joint in [socket,elbow,wrist]:
			draw_circle(joint,15.,metal)
			draw_circle(joint,10.,RED)
			draw_circle(joint,5.,Color("ffe7a8"))
		for jaw in [-1,1]:
			var gap: float = jaw*(25.-17.*sin(PI*progress))
			var claw := PackedVector2Array([wrist,wrist+axis*16.+normal*gap*1.35,wrist+axis*43.+normal*gap*.5])
			draw_polyline(claw,metal,17.,true)
			draw_polyline(claw,RED,10.,true)
			draw_polyline(claw,Color.WHITE,3.,true)
		var tail := tip-sweep_sign*minf(.46,progress*2.*half)
		draw_arc(chest,dist+39.,minf(tail,tip),maxf(tail,tip),12,Color(RED,fade),8.,true)


func _draw() -> void:
	if p.dead:
		return
	var chest := Vector2(0, -110 - p.height)
	match hero:
		"swarm":
			var artist = p.motion.illustration if "motion" in p and p.motion else null
			if barrier <= 0:
				draw_arc(chest, 133, clock, clock+TAU, 6, Color(BLUE,.7), 5, true)
			for foe in pollen:
				if is_instance_valid(foe):
					var at := to_local(foe.global_position) - Vector2(0, foe.height+220)
					draw_arc(at, 17, 0, TAU, 6, BLUE, 5, true)
			for bee in returning:
				var start := to_local(bee.at) + Vector2.from_angle(bee.age*22)*34
				var pos := start.lerp(chest, smoothstep(.18,.5,bee.age))
				if artist and artist.has_method("draw_bee"):
					artist.draw_bee(self,pos,22.,signf(chest.x-pos.x),clock*24.)
					continue
				draw_circle(pos, 7, BLUE)
				draw_circle(pos, 4, Color.GOLD)
			for i in bees():
				var at := _orbit(i)
				if artist and artist.has_method("draw_bee"):
					artist.draw_bee(self,at,47.,-1. if at.x>0 else 1.,clock*24.+i)
					continue
				for side in [-1,1]:
					draw_circle(at+Vector2(10*side,-12+4*sin(clock*45)),9,BLUE)
				draw_circle(at,16,Color("#101732"))
				draw_arc(at,14,0,TAU,6,Color.GOLD,4)
				draw_rect(Rect2(at-Vector2(7,3),Vector2(14,6)),BLUE)
		"hotwire":
			if attack_time > 0 and p.weapon() != "":
				var t := 1.0 - attack_time / .16
				var half := deg_to_rad(p.current_spread)
				var artist = p.motion.illustration if "motion" in p and p.motion else null
				if artist and artist.has_method("draw_swing"):
					artist.draw_swing(self,chest,t,angle,half,p.weapon_range(),swings)
				else:
					_clamp_arc(chest,t,half,p.weapon_range())
		"highscore":
			# A small cabinet mascot floats above the shoulder during a streak.
			if combo > 0:
				var origin := chest + Vector2(-108, -104 + sin(clock*5)*7)
				var pixels := [0b01010,0b11111,0b10101,0b11111,0b10001]
				for y in 5:
					for x in 5:
						if pixels[y] & (1 << x):
							draw_rect(Rect2(origin+Vector2(x,y)*7,Vector2(7,7)),PURPLE)
			for item in pickups:
				var at := to_local(item.at) - Vector2(0,item.lift+60+12*sin(clock*5))
				draw_rect(Rect2(at-Vector2(28,28),Vector2(56,56)),PURPLE)
				draw_rect(Rect2(at-Vector2(22,22),Vector2(44,44)),Color("#281450"))
				draw_string(ThemeDB.fallback_font,at+Vector2(-10,11),"?",0,-1,32,Color.WHITE)
