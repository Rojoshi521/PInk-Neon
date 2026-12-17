extends SceneTree
## Exercise the actual run origin, light masks, floor contacts and return trip.
const CB = preload("res://scripts/map/cell_builder.gd")
const Boss = CB.CellDB.BossCells
const Board = preload("res://scripts/map/encore_floor.gd")
const Symbols = preload("res://scripts/run/city_symbols.gd")
const OBJECTIVES := {"pinch":Board.CHUTES,"madame_static":Board.RELAYS,"rummage":Board.BINS,
	"toxolotl":Board.VALVES,"crescendo":Board.KEYS,"sold_out":Board.DRAINS}
var failures := 0
var designs := {}


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func _fixtures(room: Node2D, id: String):
	var start: Vector2 = room.get_node("PlayerStart").global_position
	var pink := false
	var count := 0
	for lamp in room.get_children():
		if not lamp.is_in_group("light_fixture"): continue
		check(lamp is CB.PatternLight,id+" legacy light")
		if not lamp is CB.PatternLight: continue
		count += 1
		var note: String = id+" "+lamp.kind
		designs[lamp.kind] = true
		pink = pink or lamp.colour=="pink"
		check(lamp.is_lit() and not lamp.fields.is_empty(),note+" has no light")
		if lamp.kind in ["Glasshouse","Step Sequence","Turntable","Skyrail","Relay Bridge"]:
			check(lamp.mount_lift>0.,note+" missed the deck")
		var reached_start := false
		for i in 64:
			lamp._time = i*.2
			lamp._animate()
			if lamp.covers(start,0.): reached_start = true
		check(not reached_start,note+" crosses the spawn")
	check(pink and count>=3,id+" needs a pink light and multiple routes")
	print(id,"  fixtures ",count,"  surfaces ",room.get_node("Stage").tiles.size())


func _run():
	root.get_node("MenuAudio").silent_simulation = true
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0.
	d.rival_chance = 0.
	for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT: await physics_frame
	var hero = d._player()
	hero.invulnerable = 9999
	for foe in d.alive: foe.queue_free()
	d.alive.clear()
	var street = d.terrain
	var map = level.get_node("HUD/Minimap")
	var shot = load("res://scripts/effects/bullet.gd").new()
	shot.height = 85.
	var city: Dictionary = street.tiles
	var districts = load("res://scripts/run/districts.gd")
	for id in Boss.SPECS.keys()+["zero"]:
		var cell: Dictionary = districts.Field.cell(id,districts.DATA[id]) if id=="zero" else Boss.make(id)
		await d._load_arena(cell)
		var room = d.arena
		_fixtures(room,id)
		check(not room.get_node("Stage").floor_preview.visible,id+" double floor")
		check(street.at(hero.global_position,0.).is_empty(),id+" unsafe arrival")
		if id!="zero":
			check(not street.tiles.is_empty(),id+" missing terrain")
			check(not street.tiles.has(Vector2i(cell.boss_spot.round())),id+" unsafe boss spawn")
		for key in street.tiles:
			var pos: Vector2 = room.global_position+street.center(key)
			check(key not in OBJECTIVES.get(id,[]),id+" covers interaction "+str(key))
			check(CB.Elevation.deck_at(cell.props,Vector2(key))==0,id+" patch on deck "+str(key))
			check(street.at(pos,0.)==street.tiles[key] and street.at(pos,54.).is_empty(),id+" height or origin")
		d.phase = d.Phase.FIGHT
		await process_frame
		await process_frame
		check(map.pen.lamps.size()==Boss.Terrain.lamps(id).size(),id+" map lights")
		match id:
			"rummage":
				d._relocate(street.world_center(Vector2i(2,2)))
				await physics_frame
				await physics_frame
				check(hero.terrain_kind=="slime","Slime contact")
				var oil: Vector2 = street.world_center(Vector2i(3,4))
				check(map.pen.details.at_pixel(map.project(oil)).get("name")=="Oil","Oil tooltip")
				street.steer(shot,oil,.016)
				street.advance(.35,{})
				check(street.damage(street.tiles[Vector2i(3,5)])>0,"Oil did not spread")
				check(street.damage(street.tiles[Vector2i(5,4)])==0,"Oil jumped the dry lane")
				check(Symbols.collect(d).any(func(m):return m.name=="Burning oil" and m.pos==oil),"Fire marker")
				street.blast(street.world_center(Vector2i(5,4)),30.,0.)
				check(street.damage(street.tiles[Vector2i(5,4)])>0,"Blast missed oil")
			"madame_static":
				street.clock = 3.5
				var water: Vector2 = street.world_center(Vector2i(2,3))
				d._relocate(water)
				await physics_frame
				await physics_frame
				check(street.prompt.contains("DANGER") and street.damage(street.at(water,0.))==0,"Water warning")
				street.advance(.8,{})
				check(Symbols.collect(d).any(func(m):return m.name=="Live current" and m.pos==water),"Current marker")
				for tile in street.tiles.values():
					check(street.damage(tile)>0,"Disconnected plate or water")
				hero.invulnerable = 0.
				hero.shield = 0.
				var hp: float = hero.health
				street.tick = 0.
				await physics_frame
				await physics_frame
				check(hero.health<hp,"Live water did not hurt the player")
				hero.invulnerable = 9999.
				street.advance(.7,{})
				check(street.damage(street.at(water,0.))==0,"Current did not expire")
			"pinch":
				var start: Vector2 = street.world_center(Vector2i(2,4))
				d._relocate(start)
				for frame in 6: await physics_frame
				check((hero.global_position-start).dot(street.center(Vector2i.DOWN))>0.,"Conveyor did not move player")
			"rgb01":
				var point: Vector2 = street.world_center(Vector2i(2,5))+Vector2.DOWN*35.
				shot.direction = Vector2.RIGHT
				street.steer(shot,point,.016)
				check(shot.direction.y<0,"Flux missed shot at arena origin")
		await d._leave_arena()
		check(street.origin==Vector2.ZERO and is_same(street.tiles,city),id+" city not restored")
	shot.free()
	for kind in CB.Patterns.NAMES:
		check(designs.has(kind),"Unused light "+kind)
	level.queue_free()
	for i in 10: await process_frame
	print("Arena terrain failures ",failures)
	quit(1 if failures else 0)
