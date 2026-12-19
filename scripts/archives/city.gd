extends RefCounted
## Save the minimap's lightweight geometry once, at the end of the run.
## Do not instantiate maps, NPCs or collision bodies to browse old cities.
const CB = preload("res://scripts/map/cell_builder.gd")
const Size = CB.CellDB.Network.SIZE
const Pen = preload("res://scripts/run/city_cartography.gd")
const Lamp = preload("res://scripts/lamp_colors.gd")
var pen := Pen.new()
var scale := 1.
var shift := Vector2.ZERO
var regions := []

static func _block(node,round_number: int,piece: Dictionary,arena := false) -> Dictionary:
	var row := {"origin":node.global_position,"round":round_number,"level":piece.get("base_level",0),
		"name":piece.get("location",piece.get("theme","Street")),"layout":piece.get("layout",""),
		"rarity":piece.get("rarity","Common"),"mutation":piece.get("mutation",""),
		"links":piece.get("mutation_links",{}).values(),"combos":piece.get("unlocks",[]).duplicate(),
		"decks":[],"patches":[],"lights":[],"cover":[],"cells":[],"arena":arena}
	for cell in ([node] if arena else node.get_children()):
		if not cell.has_meta("cell_id"): continue
		row.cells.append(cell.get_meta("cell_id"))
		for prop in cell.get_children():
			if prop is Lamp and not prop.decorative:
				row.lights.append([prop.global_position,prop.mount_lift,prop.colour])
	for deck in node.find_children("Elevation*","Node2D",true,false):
		if not deck.is_in_group("elevation"): continue
		var art = deck.get_node("Sprite")
		row.decks.append([art.global_transform,art.base,art.top,deck.height/CB.Elevation.STEP,art.start_level!=art.level])
	for shape in node.find_children("Footprint*","CollisionPolygon2D",true,false):
		if shape.disabled or shape.polygon.size()<3: continue
		row.cover.append(shape.global_transform*shape.polygon)
	return row

static func capture(d,player,lost: bool) -> Dictionary:
	var data := {"blocks":[],"arena":{},"lost":lost,"death":player.global_position,"height":player.height}
	var by_grid := {}
	for block in d._world().get_children():
		if not block.has_meta("grid"): continue
		var part := _block(block,block.get_meta("archive_round",1),block.get_meta("piece",{}))
		data.blocks.append(part)
		by_grid[block.get_meta("grid")] = part
	var tiles: Dictionary = d.terrain.tiles
	if d.arena:
		tiles = d.terrain._city.get("tiles",{})
		data.arena = _block(d.arena,Run.round_num,{"location":d.arena.get_meta("cell_id","Arena").get_file().capitalize()},true)
		for tile in d.terrain.tiles.values(): data.arena.patches.append(_patch(tile))
	for tile in tiles.values():
		var grid := Vector2i((Vector2(tile.key)/Size).floor())
		if by_grid.has(grid): by_grid[grid].patches.append(_patch(tile))
	data.blocks.sort_custom(func(a,b):return a.origin.y<b.origin.y)
	return data

static func _patch(tile: Dictionary) -> Dictionary:
	return {"key":tile.key,"kind":tile.kind,"lift":tile.lift,"axis":tile.get("axis",Vector2i.RIGHT)}

func project(point: Vector2,lift := 0.) -> Vector2:
	return shift+(point-Vector2(0,lift))*scale

func paint(c,rect: Rect2,city: Dictionary,at: int,final_round: int,arena: bool):
	regions.clear()
	var blocks: Array = [city.arena] if arena and city.arena else city.blocks.filter(func(b):return b.round<=at)
	if not blocks: return
	var size: int = CB.CellDB.BossCells.SIZE.x if arena else Size
	var outline := CB.outline(Vector2i.ONE*size)
	var bounds := Rect2(blocks[0].origin,Vector2.ZERO)
	for block in blocks:
		for pt in outline: bounds = bounds.expand(block.origin+pt)
		for deck in block.decks:
			for point in deck[2]: bounds = bounds.expand(deck[0]*point)
	scale = minf((rect.size.x-34)/bounds.size.x,(rect.size.y-60)/bounds.size.y)
	shift = rect.get_center()-bounds.get_center()*scale
	pen.begin(c,self)
	for block in blocks:
		var top := pen.draw_floor(block.origin,outline,block.level,size)
		regions.append([top,block])
		for shape in block.cover:
			var poly := PackedVector2Array()
			for v in shape: poly.append(project(v,block.level*CB.Elevation.STEP))
			pen._polygon(poly,Color("131127"),Color("746988"))
		pen.draw_patches(block.patches,block.origin if arena else Vector2.ZERO)
		for deck in block.decks: pen.draw_surface(deck[0],deck[1],deck[2],deck[3],deck[4])
		for l in block.lights:
			c.draw_circle(project(l[0],l[1]),clampf(scale*40.,2.,4.),Run.ChipDB.COLORS.get(l[2],Color.WHITE))
		var border := Color("ffcc61") if block.rarity=="Legendary" else Color("f083ff") if block.mutation else Color("72fff0") if block.combos else Color.TRANSPARENT
		if block.round==at: border = Color("fff5fe")
		if border.a:
			var rim := top.duplicate()
			rim.append(top[0])
			c.draw_polyline(rim,border,2.,true)
		if not arena and (size*CB.TILE_W*scale>36 or block.round==at):
			var mid := top[0].lerp(top[2],.5)
			c.draw_circle(mid,14.,Color("100c21e8"))
			c.draw_string(ThemeDB.fallback_font,mid+Vector2(-14,5),str(block.round),HORIZONTAL_ALIGNMENT_CENTER,28,14,Color.WHITE)
	if at==final_round and city.lost and arena==(not city.arena.is_empty()):
		var p := project(city.death,city.height)
		c.draw_circle(p,15,Color("300923"))
		for side in [-1,1]:
			var v := Vector2(9,9*side)
			c.draw_line(p-v,p+v,Color("ff376d"),5,true)
	pen.terrain = null
	pen.view = null
