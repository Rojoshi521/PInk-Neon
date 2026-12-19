extends "res://scripts/run/cell_director.gd"
## Use real maps, navigation, abilities and hazards, with a separate wave
## lifecycle. No campaign chests, skill points, mastery or victory callbacks.
const Facility = preload("res://scripts/practice/facility.gd")
const Arena = Facility.Area
const Art = preload("res://scripts/map/city_art.gd")
const Tank = preload("res://scripts/effects/barrel_burst.gd")
const Field = preload("res://scripts/run/district_field.gd")
var host
var options: Dictionary
var started := false
var respawn := -1.
var pending_boss := false
var wave := 0
var course
var targets := []
var next_check := 0.
var event_roster := []

func _preload_enemies():
	# A practice roster is selected up front. Loading every future campaign
	# wave here adds work to a room the rider may reset seconds later.
	pass

func _ready():
	host = Run.training.room
	options = Run.training.cfg
	map_seed = options.seed
	exploration_enabled = options.area==Arena.CUSTOM
	super._ready()

func _attach(piece: Dictionary,at: Vector2i,finish := true):
	if options.area==Arena.CUSTOM and options.mutation:
		piece.site = at
		piece.mutation = options.mutation
	super._attach(piece,at,finish)

func _start_round():
	var p = _player()
	p.on_round_start()
	history.append({"round":options.level,"event":options.event,"spot":newest})
	if options.area==Arena.CUSTOM:
		for i in range(1,options.cells):
			var plans := layout.site_offers(rng,newest)
			if plans.is_empty(): break
			var piece: Dictionary = plans.values()[0][0]
			_attach(piece,piece.site,i==options.cells-1)
			if i%3==0: await get_tree().process_frame
		await _rebake_nav()
		wave_sites = order.duplicate()
		events.begin(self,options.event,event_roster)
		phase = Phase.FIGHT
		wave_start()
		mutations.started()
		if not alive and options.boss: await boss_chamber()
	elif options.area==Arena.BOSSES:
		await boss_chamber()
	else:
		var cell := Field.cell("net",["Proving Grounds",Color.CYAN,"landmarks"])
		cell.name = "Proving Grounds"
		cell.props = []
		cell.spot = Vector2(4,7)
		if options.area==Arena.COURSE:
			cell.props = [["rise:plaza2",6,2,1,0],["Barrier",2,4,1,false]]
		if options.area==Arena.TERRAIN:
			if options.trial==3:
				for x in range(1,8):
					options.placements[Vector2i(x,4)] = "fuel"
					options.placements[Vector2i(x,3)] = "oil"
			for key in options.placements:
				var tool: String = options.placements[key]
				if tool in Facility.HUES:
					cell.props.append(["Sunburst",key.x,key.y,1,false,0,{"hue":tool}])
		await _load_arena(cell)
		if options.area==Arena.COURSE:
			course = preload("res://scripts/practice/course.gd").new()
			add_child(course)
			course.build(self,options.course)
		if options.area==Arena.TERRAIN:
			paint_floor()
			if options.trial==3: _relocate(ARENA_ORIGIN+CellBuilder.tile_pos(4,7))
		phase = Phase.FIGHT
		if options.area!=Arena.COURSE: wave_start()
	if options.area==Arena.CUSTOM and options.light:
		for lamp in get_tree().get_nodes_in_group("light_fixture"):
			if lamp.has_method("force_colour"): lamp.force_colour(options.light,36000.)
	started = true
	p.invulnerable = 0.
	host.arm()
	_entrance()

func paint_floor():
	for key in options.placements:
		var tool: String = options.placements[key]
		if tool in Facility.TOOLS:
			var tile := terrain.put(key,tool,0.)
			tile.axis = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][options.axis]
		elif tool in Tank.TYPES:
			var barrel := preload("res://scenes/props/barrel.tscn").instantiate()
			barrel.position = CellBuilder.tile_pos(key.x,key.y)
			Art.model(barrel.get_node("Sprite"),"drum" if tool=="transformer" else tool,96.)
			if tool=="transformer": barrel.set_meta("transformer",true)
			arena.add_child(barrel)
	terrain.queue_redraw()
	# Vents and rails normally need a deck or a pair of endpoints from city
	# generation. Give each painted transport a clear, on-board landing.
	for key in options.placements:
		var tool: String = options.placements[key]
		if tool not in ["rail","vent"]: continue
		var src = routes.stop(terrain.world_center(key))
		for offset in 4:
			var axis = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][(options.axis+offset)%4]
			var dest: Vector2i = key+axis*3
			if not Rect2i(0,0,9,9).has_point(dest): continue
			if options.placements.get(dest,"") in Tank.TYPES or options.placements.get(dest,"") in Facility.HUES: continue
			var goal = routes.stop(terrain.world_center(dest))
			if not routes.clear(goal): continue
			routes.link("Grind" if tool=="rail" else "Jump pad",src,goal,false)
			routes.arena_links.append(routes.links.pop_back())
			break

func wave_start():
	wave += 1
	var roster := []
	for i in options.count:
		var pool: Array = Difficulty.ENDLESS_ELITES if i<options.elite else Difficulty.ENDLESS_POOL
		roster.append(pool[rng.randi()%pool.size()] if i<options.elite or not options.enemy else options.enemy)
	if arena:
		var spawn := []
		for y in 12:
			for x in 12:
				var pos := ARENA_ORIGIN+CellBuilder.tile_pos(x*.73,y*.73)
				if routes.dist(pos,_player().global_position)>445 and routes.clear(routes.stop(pos)):
					spawn.append(pos)
		for i in range(spawn.size()-1,0,-1):
			var k := rng.randi_range(0,i)
			var v = spawn[k]
			spawn[k] = spawn[i]
			spawn[i] = v
		for i in mini(roster.size(),spawn.size()):
			var pos: Vector2 = spawn[i]
			if options.trial==3: pos = ARENA_ORIGIN+CellBuilder.tile_pos(.7+(i%12)*.6,3.43 if i<12 else 4.56)
			var e = _enemy_scene(roster[i]).instantiate()
			e.position = pos
			e.respawn_time = 0.
			e.max_health *= Run.enemy_health_mult()
			e.set_meta("roster_id",roster[i])
			get_parent().add_child(e)
			alive.append(e)
	else:
		if wave==1:
			roster.append_array(event_roster)
			mutations.begin(roster)
			if options.event in ["convoy","gridlock"]: roster.push_front(options.event)
		_spawn_wave(roster)
	if options.rival and options.area!=Arena.TERRAIN: spawn_rival(options.rival)
	for actor in alive: behavior(actor)
	respawn = -1.

func _freeze(actor):
	# Keep hitboxes in the physics world while suspending the attack clocks.
	actor.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	for area in actor.find_children("*","Area2D",true,false):
		area.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	actor.process_mode = Node.PROCESS_MODE_DISABLED

func behavior(actor):
	if not is_instance_valid(actor) or actor.dead: return
	if options.freeze:
		_freeze(actor)
	elif options.behavior==0:
		actor.set_physics_process(false)
	elif options.behavior==2 and actor.has_method("_see_player_at"):
		actor.player = _player()
		actor._see_player_at()
		actor._set_state(actor.State.CHASE)

func spawn_rival(id: String):
	var e = preload("res://scenes/characters/net_echo.tscn").instantiate()
	e.rival = Rivals.PROFILES[id]
	e.warning = Rivals.INTRO
	e.player = _player()
	e.respawn_time = 0.
	e.is_elite = true
	e.max_health = 160.*Run.enemy_health_mult()
	e.configure(_player(),0,get_parent(),id)
	var spot = _spawn_spot(_player(),get_world_2d().navigation_map,[]) if not arena else null
	e.position = spot if spot!=null else (ARENA_ORIGIN+CellBuilder.tile_pos(4,1) if arena else _player().position+Vector2(440,0))
	e._see_player_at()
	get_parent().add_child(e)
	alive.append(e)
	rivals.active = e
	rivals.last_hero = id
	behavior(e)

func boss_chamber():
	var id: String = options.boss
	if not Run.training.eligible_boss(id):
		host.finish("Choose an encountered boss",false)
		return
	pending_boss = false
	events.finish()
	mutations.finish()
	var cell := Field.cell("zero",districts.DATA.zero) if id=="architect" else Field.cell("net",districts.DATA.net) if id=="gridlock" else CellDB.BossCells.make(id)
	await _load_arena(cell)
	phase = Phase.FIGHT
	boss_spawn(id,false)
	if options.area==Arena.BOSSES and options.second and options.second!=id and options.trial<0 and Run.training.eligible_boss(options.second):
		boss_spawn(options.second,true)
		# A guest must not steal the host's stage animation controller.
		if arena.has_node("Stage"): arena.get_node("Stage").boss = targets.front()
	music.fight(id if id in Difficulty.BOSS_POOL else "")

func boss_spawn(id: String,second: bool):
	var boss
	if id=="architect":
		boss = preload("res://scenes/characters/architect.tscn").instantiate()
		boss.arena = arena
	elif id=="gridlock":
		boss = preload("res://scenes/characters/event_vehicle.tscn").instantiate()
		boss.configure(false,_player().global_position)
	else:
		var floor_name := "EncoreFloor" if id in ArenaBoss.ENCOUNTERS else "ArcadeFloor" if id in ["pinch","madame_static"] else ""
		if floor_name and not arena.has_node(floor_name):
			var paint = load("res://scripts/map/"+floor_name.to_snake_case()+".gd").new()
			paint.name = floor_name
			paint.arena = id
			paint.position = CellBuilder.tile_pos(4,4)
			paint.z_index = -9
			arena.add_child(paint)
		boss = ArenaBoss.new()
		boss.setup(id,arena)
	boss.position = ARENA_ORIGIN+CellBuilder.tile_pos(6 if second else 2,3)
	if not second and arena.has_node("BossStart"): boss.position = arena.get_node("BossStart").global_position
	if not second and options.area==Arena.BOSSES and options.attack: boss.set_meta("rehearse",options.attack)
	boss.respawn_time = 0
	boss.set_meta("practice_boss",id)
	get_parent().add_child(boss)
	alive.append(boss)
	targets.append(boss)
	boss.health = boss.max_health*(options.phase*.01 if options.area==Arena.BOSSES else 1.)
	boss.nameplate.health = boss.health
	if options.freeze: _freeze(boss)

func _physics_process(dt: float):
	if not started or phase!=Phase.FIGHT: return
	if arena: _keep_inside_arena()
	elif events.active: events.tick(dt)
	if pending_boss:
		phase = Phase.STARTING
		boss_chamber()
		return
	if respawn>=0.:
		respawn -= dt
		if respawn<=0.:
			if options.trial==7:
				respawn = -1.
				spawn_rival(Run.CHARACTERS.keys()[host.progress])
			else: wave_start()
	if options.behavior==1 and not options.freeze and not targets:
		for n in alive:
			n.set_physics_process(n.health<n.max_health or routes.dist(n.position,_player().position)<550.)
	if not arena and options.behavior==2 and not options.freeze:
		next_check -= dt
		if next_check<0.:
			next_check = .8
			_focus_search(alive,true,true)

func on_enemy_down(npc: Node):
	if not alive.has(npc): return
	if options.freeze: npc.process_mode = Node.PROCESS_MODE_INHERIT
	if events.active=="convoy" and npc==events.vehicle and npc.dead: events.secure_convoy(npc)
	alive.erase(npc)
	targets.erase(npc)
	if npc==rivals.active: rivals.active = null
	if npc.has_meta("practice_boss") or npc.is_in_group("corrupted_rival"):
		npc.create_tween().tween_interval(1.45).finished.connect(npc.queue_free)
	if not alive:
		if options.trial==7 and host.progress<6: respawn = 1.1
		elif not arena and options.boss: pending_boss = true
		elif options.loop and options.area!=Arena.BOSSES and not (options.area==Arena.CUSTOM and arena): respawn = .7

func on_convoy_escape(truck: Node):
	on_enemy_down(truck)

func finish_defeat():
	host.finish("Simulation ended",false)

func _draw_banner(c: Control):
	events.draw_sky(c)
	if is_instance_valid(rivals.active):
		rivals.draw(c,ThemeDB.fallback_font,c.get_viewport_rect().size.x*.5)
