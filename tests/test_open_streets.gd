extends SceneTree
## Audit the dressed cell, including the real player's elliptical footprint,
## layer-one furniture, street-level stairs, and the approaches to each port.
const Grid = preload("res://tests/floor_grid.gd")
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
const PB = Bonuses.Builder
const CB = PB.CellBuilder
const Network = PB.CellDB.Network
var failures := {}
var worst := 1.
var lowest := ""
var total := 0.
var measured := 0
var feet := PhysicsShapeQueryParameters2D.new()


func _initialize():
	call_deferred("_run")


func fail(reason: String, id: String):
	if failures.get(reason,0)<4: push_error(reason+" "+id)
	failures[reason] = failures.get(reason,0)+1


func _run():
	var shape := CircleShape2D.new()
	shape.radius = Grid.PLAYER_RADIUS
	feet.shape = shape
	feet.collision_mask = Grid.GROUND_MASK
	var rolls := 0
	var flat := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 81429
	for theme in Network.THEMES:
		for i in 100:
			var first := PB.generate(theme,rng,true)
			if PB.levels(first)=="0000": flat += 1
			rolls += 1
	print("Level starts ",flat," / ",rolls)
	if flat < rolls*.5 or flat>rolls*.75: fail("Starter mix","")
	var exhaustive := "--all-locations" in OS.get_cmdline_user_args()
	var locations := 0
	var extra := RandomNumberGenerator.new()
	extra.seed = 57125
	for source in PB.CellDB.all_cells():
		if source.get("handmade",false): continue
		var part := PB.from_cell(source)
		part.seed = rng.randi()
		part.location = Bonuses.LOCATIONS[measured%Bonuses.LOCATIONS.size()]
		if measured%7==0: part.station = "workbench"
		if measured%11==0: part.perks = {"shops":true}
		elif measured%5==0: part.perks = {"pink":true}
		var cell := PB.resolve_cell(part,source.id)
		var issues := PackedStringArray()
		if Network.measure(cell.props,issues,part.base_level)!=source.levels or issues:
			fail("Mismatched exits",source.id)
		await audit(cell)
		if exhaustive:
			for location in Bonuses.LOCATIONS:
				var variant := PB.from_cell(source)
				variant.location = location
				variant.seed = extra.randi()
				await audit(PB.resolve_cell(variant,source.id),location)
				locations += 1
	if exhaustive: print("Additional lane checks by location ",locations)
	print("Streets ",measured," mean ",snappedf(total*100/measured,.1),"% min ",snappedf(worst*100,.1),"% ",lowest)
	var layout := Bonuses.Layout.new()
	layout.place(PB.from_cell(PB.CellDB.get_cell("street/0000")),Vector2i.ZERO)
	var level_offers := 0
	for sample in 50:
		var sites := layout.site_offers(rng,Vector2i.ZERO)
		if sites.size()!=4: fail("Missing expansion site",str(sample))
		for options in sites.values():
			if PB.levels(options[0])=="0000": level_offers += 1
	print("Flat offers on an open street ",level_offers," / 200")
	if level_offers<95 or level_offers>150: fail("Expansion mix","")
	for kind in Bonuses.Expansion.TYPES + ["Sanctuary"]:
		var part := Bonuses.Expansion.make(layout,Vector2i.RIGHT,kind,77)
		for child in Bonuses.Expansion.blocks(part):
			await audit(PB.resolve_cell(child,child.cells[0].id))
	for id in PB.CellDB.BossCells.SPECS:
		await audit(PB.CellDB.BossCells.make(id))
	var Districts = load("res://scripts/run/districts.gd")
	for id in Districts.DATA:
		await audit(Districts.Field.cell(id,Districts.DATA[id]))
	print("Total layouts ",measured," failures ",failures)
	quit(int(not failures.is_empty()))


func audit(cell: Dictionary, location := ""):
	var built := CB.build(cell,measured)
	root.add_child(built)
	await physics_frame
	var world := built.get_world_2d().direct_space_state
	var label: String = cell.id+" "+location
	if location.is_empty():
		var grid := Grid.new(cell.size,world)
		grid.scan()
		var open := float(grid.free_count())/grid.cells()
		if open < worst:
			worst = open
			lowest = cell.id
		total += open
		measured += 1
		if open < .70: fail("Crowded floor",label+" "+str(open))
	var center: float = (cell.size.x-1)*.5
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		for offset in [-.25,0.,.25]:
			var start: Vector2 = Vector2.ONE*center+axis.orthogonal()*offset-axis*(center+.5)
			var point := CB.tile_pos(start.x,start.y)
			var motion: Vector2 = CB.tile_pos(axis.x,axis.y)*cell.size.x
			if not clear(world,point,motion):
				fail("Lane blocked",label+" "+str(axis)+" "+str(offset))
	if cell.size == Network.FULL:
		for obj in built.get_children():
			if obj is CB.WalkableScript and obj.height>obj.base_height:
				var entry: Vector2 = obj.entry_point()
				feet.collision_mask = 1
				if not clear(world,entry,obj.to_global(obj.high_point)-entry):
					fail("Stair blocked",label+" "+str(CB.tile_of(entry)))
				feet.collision_mask = Grid.GROUND_MASK
	built.free()


func clear(world: PhysicsDirectSpaceState2D, start: Vector2, motion: Vector2) -> bool:
	feet.transform = Transform2D(0.,Vector2(1,.5),0.,start)
	feet.motion = Vector2.ZERO
	if not world.intersect_shape(feet,1).is_empty(): return false
	feet.motion = motion
	return world.cast_motion(feet)[0]>=1.
