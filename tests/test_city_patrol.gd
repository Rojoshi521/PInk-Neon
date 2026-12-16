extends SceneTree
const PB = preload("res://scripts/map/piece_builder.gd")
const CB = PB.CellBuilder
const Net = CB.CellDB.Network
const Patrol = preload("res://scripts/run/city_patrol.gd")
const Nav = preload("res://scripts/enemy_navigation.gd")
var failures := 0

func _initialize():
	call_deferred("_run")

func _run():
	var blocks := [Vector2i.ZERO,Vector2i.DOWN,Vector2i.ONE,Vector2i(2,1),Vector2i(2,0)]
	var route := Patrol.new(blocks,0)
	route.search_block = blocks.back()
	for j in 4:
		if route.search_step(blocks[j]) != blocks[j+1]:
			failures += 1
	seed(73104)
	for trial in 8:
		var i := trial % 4
		var axis := Vector2i(Net.AXES[i])
		var order := [Vector2i.ZERO,axis,axis*2]
		var world := Node2D.new()
		root.add_child(world)
		var nav := Nav.new()
		var library := CB.CellDB.all_cells()
		var codes := ["0000","4444","6666"]
		codes[0][i] = "4"
		codes[1][i] = "6"
		for j in 3:
			var cell = library.filter(func(c): return c.get("base_level",-1) == [0,4,6][j] and c.levels == codes[j]).front()
			var piece := PB.build(PB.from_cell(cell))
			piece.position = CB.tile_pos(order[j].x*7,order[j].y*7)
			world.add_child(piece)
			var floor_points := Transform2D(0,piece.position)*PB.outline()
			if j == 0:
				nav.floor_outline = floor_points
			else:
				nav.extra_floor.append(floor_points)
		nav.props_path = NodePath("..")
		nav.keep_away = CB.NAV_KEEP_AWAY
		world.add_child(nav)
		for frame in 10:
			await physics_frame
		var guard = load("res://scenes/characters/guard_h1.tscn").instantiate()
		guard.position = CB.tile_pos(3+axis.x*14,3+axis.y*14)
		guard.patrol = Patrol.new(order,i)
		guard.patrol.searching = trial >= 4
		world.add_child(guard)
		var street := false
		var returned := false
		for frame in 5400:
			await physics_frame
			if guard.height == 0 and Patrol.block(guard.position) == Vector2i.ZERO:
				street = true
				guard.patrol.search_block = axis*2
			if street and guard.height == 324 and Patrol.block(guard.position) == axis*2:
				returned = true
				break
		print(i," street ",street," return ",returned," at ",CB.tile_of(guard.position)," h ",guard.height," goal ",CB.tile_of(guard.target))
		if not returned:
			failures += 1
		world.free()
		await physics_frame
	await _bridge()
	quit(int(failures>0))


func _bridge():
	var world := Node2D.new()
	root.add_child(world)
	var nav := Nav.new()
	var order := [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.RIGHT*2]
	var library := CB.CellDB.all_cells()
	for i in 3:
		var code: String = ["0400","4444","0040"][i]
		var cell = library.filter(func(c): return c.get("base_level",-1) == [0,4,0][i] and c.levels == code).front()
		var piece := PB.build(PB.from_cell(cell))
		piece.position = CB.tile_pos(i*7,0)
		world.add_child(piece)
		var ring := Transform2D(0,piece.position)*PB.outline()
		if i == 0:
			nav.floor_outline = ring
		else:
			if i == 1:
				for k in 4:
					ring[k] += CB.tile_pos(.1 if k in [0,3] else -.1,0)
			nav.extra_floor.append(ring)
	nav.props_path = NodePath("..")
	nav.keep_away = CB.NAV_KEEP_AWAY
	world.add_child(nav)
	for frame in 10:
		await physics_frame
	var guard = load("res://scenes/characters/guard_h1.tscn").instantiate()
	guard.position = CB.tile_pos(1,3)
	var route := Patrol.new(order,0)
	route.searching = true
	route.bridge_search = true
	route.search_point = CB.tile_pos(19,3)
	route.search_block = order.back()
	guard.patrol = route
	world.add_child(guard)
	var crossed := false
	var climbed := false
	for frame in 5400:
		await physics_frame
		climbed = climbed or guard.height >= 215.
		if climbed and guard.height == 0 and Patrol.block(guard.position) == order.back():
			crossed = true
			break
	print("Bridge climbed ",climbed," crossed ",crossed," end ",CB.tile_of(guard.position))
	if not crossed:
		failures += 1
	world.free()
