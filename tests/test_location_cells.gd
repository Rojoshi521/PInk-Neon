extends SceneTree
const Rules = preload("res://scripts/map/cell_bonuses.gd")
const Builder = Rules.Builder
const Planner = preload("res://scripts/map/terrain_layout.gd")
const Survey = preload("res://scripts/map/cell_survey.gd")
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		if failures<10:
			push_error(note)


func layouts():
	var count := 0
	var planner := Planner.new()
	var world := Node2D.new()
	root.add_child(world)
	for location in Builder.Locations.SPECS:
		var spec: Dictionary = Builder.Locations.SPECS[location]
		check(location in Rules.LOCATIONS and Rules.partners(location).size()>=2,location+" adjacency")
		check(Rules.TRIOS.values().any(func(recipe): return location in recipe[1]),location+" district")
		var sample := Builder.location_template(location)
		var built := Builder.CellBuilder.build(sample)
		world.add_child(built)
		await physics_frame
		var survey := Survey.new()
		await survey.inspect(sample,built)
		survey.finish()
		print(location," walkable ",roundi(survey.space*100),"% ",survey.fails)
		check(survey.space>0 and survey.fails.is_empty(),location+" workshop survey")
		built.free()
		for original in Builder.CellDB.all_cells():
			if original.get("handmade",false): continue
			var before := hash(original)
			var part := Builder.from_cell(original)
			part.merge({"site":Vector2i.RIGHT,"location":location,"station":"workbench",
				"seed":count,"rarity":"Rare" if count%2 else "Uncommon"})
			var cell := Builder.resolve_cell(part,original.id)
			var note: String = location+" "+original.id
			check(cell.special.size()==49 and cell.levels==original.levels,note+" geometry")
			check(Builder.Stations.kind(cell.props[cell.station_slot][0])=="workbench",note+" lost station")
			check(cell.props.any(func(pr): return pr[0]=="city:"+spec.barrel[0]),note+" missing barrel")
			planner.preview(part,154)
			var kinds: Array = part.terrain_plan.map(func(tile): return tile.kind)
			check(spec.surface in kinds,note+" missing "+spec.surface)
			check(("flux" in kinds) if part.rarity=="Rare" else ("rail" in kinds or "hole" in kinds),note+" rarity")
			for tile in part.terrain_plan:
				var local: Vector2i = tile.key-part.site*Builder.SIZE
				check(not Builder.in_lane(local) and planner.clear_tile(local,cell),note+" blocked tile")
			check(hash(original)==before,note+" mutated library")
			count += 1
	world.free()
	print("Location and exit combinations ",count)


func _run():
	await layouts()
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.rival_chance = 0
	d.event_chance = 0
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await physics_frame
	var actor = d._player()
	var hp: float = actor.max_health
	var scrap: int = run.scrap
	d._commit_combos({"unlocks":["reclaim","uplink","nursery","lifesupport","retool","circuit","ghostnet","coldchain","afterburn"]})
	check(is_equal_approx(actor.max_health,hp+45.) and run.equipment_level==2,"Health and equipment")
	check(run.scrap==scrap+47,"Placement scrap")
	actor.shield = 0.
	actor.health = 1.
	d._apply_wave_combos(actor,["reserve","antidote","ignition","hotfix","coldfront","guidance"])
	check(actor.health>1. and actor.overshield>=95 and actor.shield==minf(30.,actor.max_shield()),"Defensive rewards")
	check(actor.buffs.speed==20. and actor.buffs.cooldown==20. and actor.buffs.gun==16. and actor.buffs.light==16.,"Opener stacking")
	actor.buffs.clear()
	actor.reserves.absorb(actor.overshield)
	d._apply_wave_combos(actor,[])
	check(run.scrap==scrap+63 and actor.overshield==35 and actor.buffs.speed==10.,"Recurring rewards")
	d._commit_combos({"unlocks":["stockpile","orbit","orbital"]})
	check(run.scrap==scrap+103 and run.chips.size()==3,"Chip rewards")
	scene.queue_free()
	await process_frame
	await process_frame
	print("Location failures ",failures)
	quit(int(failures>0))
