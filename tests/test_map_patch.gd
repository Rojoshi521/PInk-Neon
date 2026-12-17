extends SceneTree

const Expansion = preload("res://scripts/map/city_expansion.gd")
const Layout = preload("res://scripts/map/map_layout.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
var failures := 0


func _initialize():
	call_deferred("_run")


func check(value: bool, note: String):
	if not value:
		failures += 1
		push_error(note)


func _run():
	var rng := RandomNumberGenerator.new()
	rng.seed = 4545
	var terrain := preload("res://scripts/map/terrain_layout.gd").new()
	for theme in Expansion.DB.themes():
		var opener := Builder.generate(theme,rng,true)
		var source := Expansion.DB.get_cell(opener.cells[0].id)
		if not source.get("handmade",false):
			check(source.signature.count("1")<=2 and source.signature[0]=="0","Crowded opening "+source.id)
		var street := Builder.from_cell(Expansion.DB.get_cell(theme+"/0000"))
		var plan := Builder.resolve_cell(street,street.cells[0].id)
		for prop in plan.props:
			# Pattern lights can span a lane. Their damage target is an Area2D
			# and must never add a movement collider to the fixture itself.
			if prop[0] in Builder.CellBuilder.Patterns.NAMES:
				var fixture := Builder.CellBuilder.PatternLight.new()
				fixture.setup(prop, 0)
				check(fixture.get_shape_owners().is_empty(),"Solid light "+prop[0]+" in "+theme)
				fixture.free()
				continue
			check(not Builder.in_lane(Vector2i(roundi(prop[1]),roundi(prop[2]))),"Blocked street "+theme)
		terrain.plan(street,Vector2i.ZERO,4545)
		for tile in street.terrain_plan:
			check(not Builder.in_lane(tile.key),"Surface in street crossing "+theme)
	var layout := Layout.new()
	layout.place(Builder.from_cell(Expansion.DB.get_cell("street/0000")),Vector2i.ZERO)
	for kind in Expansion.TYPES + ["Sanctuary"]:
		var card := Expansion.make(layout,Vector2i.RIGHT,kind,77)
		var parts := Expansion.blocks(card)
		var picture = load("res://scripts/run/piece_picker.gd")._picture(card)
		check(picture.get_child(0).get_child_count()==parts.size(),"Incomplete preview")
		picture.free()

		var count: int = {"Mega":4,"Corridor":3,"Intersection":4}.get(kind,1)
		check(parts.size()==count,kind+" size")
		var trial := Layout.new()
		trial.pieces = layout.pieces.duplicate()
		for part in parts:
			check(trial.can_attach(part,part.site),kind+" edge")
			trial.place(part,part.site)
			var block := Builder.build(part,part.seed)
			block.free()
		check(trial.all_connected(),kind+" connectivity")
		if kind=="Intersection":
			for j in Layout.JOINS:
				check(trial.has_piece(card.site+j[0]),"Missing arm")
	var run = root.get_node("Run")
	run.loadout_done = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0
	d.rival_chance = 0
	d.secret_chance = 0
	d.district_chance = 0
	root.add_child(scene)
	current_scene = scene
	while d.phase != d.Phase.FIGHT:
		await process_frame
	for kind in ["Sanctuary","Mega","Risk and reward"]:
		if not d.resting:
			for npc in d.alive.duplicate():
				d.on_enemy_down(npc)
				npc.queue_free()
			d.phase = d.Phase.PICKING
			await d._on_chips_picked([],0)
		else:
			d.chest_opened()
		var pp = d.picker
		var card := {}
		check(pp.sites.values().any(func(cards): return cards.any(func(c): return c.kind!="Standard")),"No special choices")
		for at in pp.sites:
			card = Expansion.make(d.layout,at,kind,77)
			if card:
				break
		check(not card.is_empty(),"Missing "+kind)
		pp.sites[card.site] = [card]
		pp.select_site(card.site)
		var actor = d._player()
		actor.health = actor.max_health*.25
		pp.choose(0)
		while d.phase == d.Phase.PICKING or d.phase == d.Phase.STARTING:
			await process_frame
		check(d.layout.all_connected(),"Live connectivity")
		if kind=="Sanctuary":
			check(d.resting and d.alive.is_empty() and run.round_num==2,"Peaceful stop")
			check(actor.health > actor.max_health*.5 and d.chest.within_reach(actor),"Healing and exit")
			check(d.stations.machines.back().get_meta("station")=="microchips","Shop")
		elif kind=="Mega":
			check(d.wave_sites.size()==4 and run.round_num==2 and d.alive.size()>0,"Mega wave")
		else:
			for npc in d.alive.duplicate():
				d.on_enemy_down(npc)
				npc.queue_free()
			var before: int = run.scrap
			d.chest_opened()
			check(run.scrap==before+Expansion.SCRAP,"Risk payout")
	print("Map patch failures: ",failures)
	quit(1 if failures else 0)
