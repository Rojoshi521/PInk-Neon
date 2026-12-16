extends SceneTree
const Builder = preload("res://scripts/map/piece_builder.gd")
const DB = Builder.CellDB
const CB = Builder.CellBuilder
const Border = Builder.Rim.Border
const Layout = preload("res://scripts/map/map_layout.gd")
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
var preview := "--preview" in OS.get_cmdline_user_args()
var world := Node2D.new()
var camera := Camera2D.new()


func _initialize():
	call_deferred("_run")


func _snap(key: String, center: Vector2, zoom: float):
	if not preview: return
	camera.position = center
	camera.zoom = Vector2.ONE*zoom
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/border_"+key+".png")


func _check(rim, count: int):
	assert(rim.borders.size()==count)
	for side in 4:
		assert(rim.exposed[side]==rim.borders.has(side))
		if not rim.exposed[side]: continue
		var face = rim.borders[side]
		assert(face.z_index==-11 and not face.z_as_relative)
		assert(face.find_children("*","CollisionObject2D",true,false).is_empty())
		assert(face.slots in [7,9])
		if face.rear:
			assert(face.towers.size()==(5 if face.slots==7 else 6))
			for building in face.towers:
				var art = building[0]
				assert(art.position==building[1])
				if art is Sprite2D:
					assert(art.texture and face.theme in ["Park","growth","sakura"])
					continue
				var edge: Vector2 = rim.corners[1 if side==0 else 3]-rim.corners[0]
				assert(absf(art.transform.x.cross(edge.normalized()))<.00001)
				assert(art.transform.y.is_equal_approx(Vector2.DOWN))
				assert(absf(art.position.cross(edge.normalized()))<.001)
				assert(is_equal_approx(art.span*face.towers.size(),absf(edge.x)))
				if rim.venue and art==face.towers[1][0]: assert(art.label==rim.venue)
		else:
			assert(is_equal_approx(face.position.y+rim.position.y,rim.corners[2].y))


func _check_life(rim):
	var view := Rect2(-5000,-5000,10000,10000)
	rim.clock = 0.
	rim.animate(view,-4000.,true)
	var phases := {}
	for side in [0,3]:
		var viewers := 0
		var signs := 0
		for entry in rim.borders[side].towers:
			var art = entry[0]
			if art is Sprite2D: continue
			var fx = art.activity
			phases[fx.phase] = true
			var basis: Transform2D = art.transform*fx.vent
			assert(basis.y.is_equal_approx(Vector2.DOWN) and basis.x.is_equal_approx(Vector2.RIGHT))
			if art.label: signs += 1
			if fx.watching: viewers += 1
			var on: bool = fx.lit(1)
			var switched := false
			var venting := false
			var idle := false
			for n in 20:
				fx.advance(n*.55,4000.,true)
				switched = switched or fx.lit(1)!=on
				venting = venting or fx.plume_age<2.
				idle = idle or fx.plume_age>3.65
			assert(switched and idle and venting)
			assert(fx.look==art.facing)
			var before: float = fx.clock
			rim.animate(Rect2(6000,6000,100,100),0.,false)
			assert(fx.clock==before)
			fx.advance(0.,-4000.,false)
			assert(not fx.watching and fx.look==-art.facing)
		assert(viewers>0 and signs>0,rim.style+" needs windows and neon on both sides")
	assert(phases.size()>1)
	rim.animate(view,0.,true)


func _run():
	RenderingServer.set_default_clear_color(Color("08050d"))
	world.y_sort_enabled = true
	root.add_child(world)
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	root.add_child(camera)
	for floor_type in DB.THEMES:
		var style := Border.style({"theme":floor_type,"location":"Custom"})
		assert(Border.THEMES.has(style))
	for district in Border.DISTRICTS:
		var rim := Builder.Rim.new()
		rim.style = district
		rim.corners = CB.outline(DB.BossCells.SIZE)
		world.add_child(rim)
		_check_life(rim)
		rim.free()
	for location in Bonuses.LOCATIONS:
		var piece := Builder.from_cell(DB.get_cell("roof/district2_2222" if location=="Rooftop" else "street/0000"))
		piece.location = location
		var node := Builder.build(piece)
		world.add_child(node)
		var rim = node.get_node("Rim")
		assert(rim.style==location)
		_check(rim,4)
		_check_life(rim)
		var center := CB.tile_pos(3,3) + Vector2(0,rim.position.y*.5-162)
		await _snap(location.to_snake_case(),center,.59)
		node.free()
	var arenas := []
	for boss in DB.BossCells.SPECS:
		var cell := DB.BossCells.make(boss)
		var node := CB.build(cell)
		var rim = node.get_node("Rim")
		assert(rim.venue!="")
		world.add_child(node)
		_check(rim,4)
		_check_life(rim)
		if preview:
			DB.BossCells.preview(cell,node)
			await _snap(boss,CB.tile_pos(4,4)-Vector2(0,166),.50)
			node.hide()
			arenas.append(node)
		else:
			node.free()
	if preview:
		for i in arenas.size():
			arenas[i].position = Vector2(i%3-1,i/3-1)*Vector2(3590,2140)
			arenas[i].show()
		await _snap("boss_gallery",CB.tile_pos(4,4)-Vector2(0,166),.166)
		for arena in arenas: arena.free()
	var layout := Layout.new()
	# Card previews must omit joins within a Mega and against the live map.
	var first := Builder.from_cell(DB.get_cell("street/0000"))
	layout.place(first,Vector2i.ZERO)
	var card := Bonuses.Expansion.make(layout,Vector2i.RIGHT,"Mega",71)
	Bonuses.roll(layout.pieces,card,false)
	var viewport = load("res://scripts/run/piece_picker.gd")._picture(card,layout.pieces)
	root.add_child(viewport)
	var sides := 0
	for block in viewport.get_child(0).get_children():
		var rim = block.get_node("Rim")
		sides += rim.borders.size()
		assert(rim.style==block.get_meta("piece").location)
	assert(sides==7)
	if preview:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png("res://tests/results/border_card.png")
	viewport.free()
	layout.pieces.clear()
	var nodes := {}
	var cells := {Vector2i.ZERO:"Park",Vector2i.RIGHT:"Water",Vector2i.DOWN:"Market",Vector2i.ONE:"Hospital"}
	for at in cells:
		var piece := Builder.from_cell(DB.get_cell("street/0000"))
		piece.location = cells[at]
		layout.place(piece,at)
		var node := Builder.build(piece)
		var origin := Layout.tile_origin(at)
		node.position = CB.tile_pos(origin.x,origin.y)
		nodes[at] = node.get_node("Rim")
		world.add_child(node)
		for pos in nodes:
			nodes[pos].connect_piece(pos,layout)
			var edges := 4
			for heading in Builder.Rim.DIRECTIONS:
				if layout.has_piece(pos+heading):
					edges -= 1
					assert(not nodes[pos].exposed[Builder.Rim.DIRECTIONS.find(heading)])
			_check(nodes[pos],edges)
		if at==Vector2i.DOWN: await _snap("corner",CB.tile_pos(6.5,6.5)-Vector2(0,138),.38)
	await _snap("connected",CB.tile_pos(6.5,6.5)-Vector2(0,120),.38)
	print("Border animation and geometry passed for all locations, districts, boss arenas and joins")
	quit()
