extends Node
const CB = preload("res://scripts/map/cell_builder.gd")
const Gate = preload("res://scripts/run/district_gate.gd")
const Field = preload("res://scripts/run/district_field.gd")
const Gold = preload("res://scripts/run/gold_picker.gd")
const Offer = preload("res://scripts/run/offer_picker.gd")
const DATA := {
	"sakura":["The Sakura Grid",Color("ff70c8"),"roof","sakura","Activate three pink Sakura trees","Defeat the elites under shifting lights","Three pink chips and +1 rank to every passive"],
	"meat":["The Meatworks",Color("ff4759"),"yard","factory","Find the freight elevator during Gang War","Clear three increasingly fast melee waves","Choose an offensive legendary chip"],
	"net":["The Deep Net",Color("47caff"),"landmarks","server","Hack the hidden terminal","Defeat one echo wielding your weapons, augments and equipment","Make three copies of an owned non-legendary chip"],
	"club":["Club Zero",Color("c073ff"),"district","club","Collect a purple VIP card","Dodge the lasers for 32 beats","Choose a free upgraded augment"],
	"growth":["The Overgrowth",Color("64ff95"),"alley","plant","Open the hatch under the overgrown building","Avoid toxic pools and defeat regenerating enemies","+25% maximum health this run"],
	"sky":["The Skyway",Color("ffab52"),"roof","tickets","Reach the rooftop transit station","Hit four checkpoints in order within 25s","+1 dash charge and +15% movement speed"],
	"zero":["District 00",Color.WHITE,"concrete","terminal","Beat the round 20 boss, hold three corrupted chips and find the black subway","Defeat THE ARCHITECT","Legendary chip, two skill points, Ghostline skin and a clue"]
}
var d
var rng := RandomNumberGenerator.new()
var gates := []
var visits := 0
var active := ""
var field
var second_boss_down := false
var wave := 0
var picker
var resolving := false

func setup(director):
	d = director
	rng.seed = d.rng.seed ^ 0x2397A

func offer(piece, event: String, requested := "") -> Dictionary:
	if visits>=2 or (requested=="" and rng.randf()*100.>=d.district_chance):
		return {}
	var base: float = piece.get_meta("piece").get("base_level",0)*CB.Elevation.STEP
	var spots: Array = d.secrets._spots(piece,base).filter(func(s):
		return not d.secrets.rooms.any(func(r): return r.markers.any(func(m): return m.global_position.distance_to(s[0])<180)))
	var roof = null
	for deck in get_tree().get_nodes_in_group("elevation"):
		if piece.is_ancestor_of(deck) and not deck.district and deck.height>base and deck.height_at(deck.global_position)>=deck.height-1 and not deck.route_to_ground().is_empty():
			roof = [deck.global_position,deck.height]
			break
	# Sky gates use the connected roof itself, even when no ground slot
	# is available after adding cover. Other districts need a floor marker.
	if spots.is_empty() and roof==null: return {}
	var pool := ["growth"]
	if not Run.chips.is_empty(): pool.append("net")
	if spots.size()>=4:
		pool.append("sakura")
	if spots.size()>=2:
		pool.append("club")
	if base>0 or roof!=null:
		pool.append("sky")
	if event=="gang":
		pool.append("meat")
	if second_boss_down and Run.count("corrupted")>=3:
		pool.append("zero")
	if spots.is_empty(): pool = ["sky"]
	for gate in gates:
		pool.erase(gate.id)
	if pool.is_empty():
		return {}
	var id: String = requested if requested!="" else pool[rng.randi_range(0,pool.size()-1)]
	if id not in pool:
		return {}
	if id=="sky" and roof!=null and d.secrets.rooms.any(func(r): return r.markers.any(func(m): return m.global_position.distance_to(roof[0])<170)):
		return {}
	var gate := {"id":id,"data":DATA[id],"district":true,"markers":[],"piece":piece,"keys":0,"open":id in ["sky","growth","zero"],"spent":false}
	var roles := ["door"]
	if id=="sakura":
		roles.append_array(["lamp","lamp","lamp"])
	if id=="club":
		roles.append("vip")
	for role in roles:
		var spot = roof if role=="door" and id=="sky" and roof!=null else spots.pop_front()
		var m := Gate.new()
		m.room = gate
		m.role = role
		m.lift = spot[1]
		m.position = piece.to_local(spot[0])
		piece.add_child(m)
		gate.markers.append(m)
	gates.append(gate)
	d.secrets.rooms.append(gate)
	return gate

func hint(m) -> String:
	var g = m.room
	if m.role=="lamp": return "Activate Sakura tree   %d / 3" % g.keys
	if m.role=="vip": return "Take VIP card"
	if not g.open:
		if g.id=="meat": return "Call freight elevator during Gang War"
		if g.id=="net": return "Hack server   /   %d of 3 links" % g.keys
		return g.data[4]
	if d.phase!=d.Phase.CHEST: return "Clear this wave to enter "+g.data[0]
	return "Enter "+g.data[0]+"   /   "+g.data[5]

func interact(m):
	var g = m.room
	if m.role!="door":
		m.taken = true
		if m.role=="vip": m.hide()
		d.secrets.near = null
		g.keys += 1
		g.open = g.keys>=(3 if g.id=="sakura" else 1)
		d.stations.notice(g.data[0]+" unlocked" if g.open else "Sakura trees   %d / 3" % g.keys)
		MenuAudio.play("upgrade")
		return
	if not g.open:
		if g.id=="net":
			g.keys += 1
			g.open = g.keys==3
		if g.id=="meat" and d.events.active=="gang":
			g.open = true
		MenuAudio.play("upgrade" if g.open else "tune")
		d.stations.notice(g.data[0]+" unlocked" if g.open else hint(m))
		return
	if d.phase!=d.Phase.CHEST or d._player()._vaulting or visits>=2:
		return
	enter(g)

func enter(g):
	active = g.id
	g.spent = true
	visits += 1
	if visits==2:
		for gate in gates: gate.spent = true
	d.secrets.near = null
	d.stations.time_left = 0.
	Run.discover_district(active)
	if Run.archives.live: Run.archives.live.districts.append({"round":Run.round_num,"id":active,"name":DATA[active][0]})
	d.chest.process_mode = Node.PROCESS_MODE_DISABLED
	d.chest._near = false
	wave = 0
	resolving = false
	await d._load_arena(Field.cell(active,DATA[active]))
	field = Field.new()
	field.host = self
	field.id = active
	field.tint = DATA[active][1]
	d.arena.add_child(field)
	d.phase = d.Phase.FIGHT
	Run.mastery.session.begin()
	d._entrance()
	d.music.district(field.score())
	if active=="zero":
		d._banner("THE ARCHITECT","GHOSTLINE   /   LAST STOP")
	else:
		d._banner(DATA[active][0].to_upper(),DATA[active][5].to_upper())
	spawn()

func spawn():
	var roster: Array = []
	match active:
		"sakura": roster = ["shinobi","surge","mercenary","shinobi"]
		"meat": roster = [["ruffian","ruffian"],["brute","rusher","ruffian"],["brute","rusher","rusher","brute"]][wave]
		"net": roster = ["echo"]
		"growth": roster = ["chemist","wretch","wretch","toad"]
		"zero":
			var boss = preload("res://scenes/characters/architect.tscn").instantiate()
			Run.training.encounter("architect")
			boss.arena = d.arena
			boss.position = d.ARENA_ORIGIN+CB.tile_pos(2.35,4.65)
			d.get_parent().add_child(boss)
			d.alive.append(boss)
			return
	var spots := [Vector2(2,2),Vector2(6,2),Vector2(2,6),Vector2(4,3)]
	for i in roster.size():
		var e = preload("res://scenes/characters/net_echo.tscn").instantiate() if active=="net" else d._enemy_scene(roster[i]).instantiate()
		e.respawn_time = 0.
		e.player = d._player()
		e._see_player_at()
		e.max_health *= Run.enemy_health_mult()
		if active=="meat": e.chase_speed *= 1.+wave*.28
		if active=="sakura":
			e.is_elite = true
			e.max_health *= 1.45
		if active=="net": e.configure(d._player(),i,field)
		e.position = d.ARENA_ORIGIN+CB.tile_pos(spots[i].x,spots[i].y)
		d.get_parent().add_child(e)
		d.alive.append(e)
		field.style_enemy(e)
		d.Explosion.blast(d.get_parent(),e.position,90.,0.,field.tint,{})

func cleared():
	if active=="meat" and wave<2:
		wave += 1
		spawn.call_deferred()
	else:
		finish(true)

func finish(win: bool):
	Run.mastery.session.active = false
	if resolving: return
	resolving = true
	d.phase = d.Phase.STARTING
	d._player().invulnerable = maxf(1.,d._player().invulnerable)
	if active=="zero": await get_tree().create_timer(.68,false).timeout
	d.music.clear()
	var id := active
	await d._leave_arena()
	field = null
	# The last enemy defers its drops until after it reports the kill.
	# Sweep the shared arena site once those drops have entered the tree.
	for item in get_tree().get_nodes_in_group("loose_pickup"):
		if item.is_queued_for_deletion():
			continue
		if not Geometry2D.is_point_in_polygon(item.global_position-d.ARENA_ORIGIN,CB.outline(Vector2i(9,9))):
			continue
		if item.get_script()==preload("res://scripts/run/scrap_pickup.gd"):
			Run.scrap += item.value
		item.queue_free()
	var msg := "Transit missed   /   Time expired"
	if win:
		Run.mastery.add(Run.character,"districts")
		d.award_mastery(Run.mastery.DISTRICT)
		Run.mastery.save()
		msg = await reward(id)
		MenuAudio.play("reward")
	active = ""
	d.chest.process_mode = Node.PROCESS_MODE_INHERIT
	d.phase = d.Phase.CHEST
	d._banner(DATA[id][0].to_upper(),msg)

func reward(id: String) -> String:
	var actor = d._player()
	match id:
		"sakura":
			Run.grid_bonus = 1
			for i in 3:
				var pool := Run.ChipDB.CHIPS.filter(func(c): return c.color=="pink" and Run.can_take(c.id))
				if pool.is_empty(): Run.scrap += 25
				else: Run.add_chip(pool.pick_random().id)
			Run.chips_changed.emit()
		"sky":
			Run.sky_bonus = true
			actor.dash_charges += 1
		"growth":
			Run.growth_bonus = true
			Run.chips_changed.emit()
		"zero","meat":
			if id=="zero":
				for i in 2: Run.skills.award(Run.character)
				Run.unlock_ghost()
				actor.hit_material.set_shader_parameter("ghostline",Run.character not in Run.ghost_off)
			var ids := Run.roll_gold(3,"red" if id=="meat" else "")
			if ids.is_empty(): ids = Run.roll_gold(3)
			picker = Gold.offer(self,ids,DATA[id][0].to_upper()+"   /   LEGENDARY")
			await picker.done
			picker = null
			if id=="zero": return "GHOSTLINE UNLOCKED   /   +2 SP   /   THE LAST TRAIN STOPS AT 00:00"
		"club":
			picker = Offer.new()
			picker.choices = Offer.roll("augment",3,Run.augments)
			var slot := mini(Run.augments.size(),Run.augment_limit()-1)
			picker.title = "CLUB ZERO   /   UPGRADED AUGMENT"
			if slot<Run.augments.size():
				picker.subtitle = "Your slots are full. Pick the augment to replace on the next screen."
			add_child(picker)
			var aug = await picker.picked
			if slot<Run.augments.size():
				picker = Offer.new()
				picker.choices = Run.active_augments()
				picker.title = "REPLACE WHICH AUGMENT?"
				picker.subtitle = "Installing "+Offer.info("augment",aug).name+" with a free upgrade"
				add_child(picker)
				var old = await picker.picked
				Run.equip_augment(Run.augments.find(old), aug)
			else: Run.equip_augment(Run.augments.size(), aug)
			Run.upgraded_augments[aug] = true
			actor.abilities.sync_augments()
			picker = null
		"net":
			var pool := Run.chip_ids()
			if pool.is_empty():
				Run.scrap += 75
				return "NO ELIGIBLE CHIP   /   +75 SCRAP"
			picker = d.ChipPicker.new()
			picker.copy_pool = pool
			picker.choices = pool.slice(0,3)
			add_child(picker)
			var result = await picker.picked
			var choice = result[0][0]
			Run.deep_copy(choice,result[1])
			picker = null
	return DATA[id][6].to_upper()

