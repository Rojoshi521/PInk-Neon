extends RefCounted
## Each run piece is a complete seven-tile square.
const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const Rim = preload("res://scripts/map/city_rim.gd")
const Stations = preload("res://scripts/run/station_db.gd")
const Locations = preload("res://scripts/map/location_cells.gd")

const Templates = preload("res://scripts/workshop/terrain_templates.gd")
const SIZE := CellDB.Network.SIZE
# Dress the free corner without changing exits or displacing a scheduled shop.
const STREET_FRONT := {
	"Arcade":"kit:capsule", "Power plant":"kit:power", "Hospital":"city:hq",
	"Residential":"city:flats", "Subway":"kit:transit", "Factory":"city:factory",
	"Warehouse":"kit:cargo", "Nightclub":"city:club", "Park":"city:sakura",
	"Water":"kit:chill", "Market":"kit:stall", "Rooftop":"kit:solar",
}


static func generate(theme: String, rng: RandomNumberGenerator, opening := false) -> Dictionary:
	var pool := CellDB.cells_of(theme).filter(func(c): return c.get("base_level",0) == 0)
	if opening:
		# One roll keeps seeded shops and rewards independent of the layout.
		var starts := pool.filter(func(c):
			if c.get("handmade",false): return true
			return not c.has("base_level") and c.signature[0]=="0" and c.signature.count("1") in [1,2])
		var roll := rng.randi()
		var courts := pool.filter(func(c): return c.get("levels","0000")=="0000")
		if starts and (not courts or roll % 10 < 4):
			return from_cell(starts[roll % starts.size()])
		if courts: pool = courts
		return {} if pool.is_empty() else from_cell(pool[roll % pool.size()])
	return {} if pool.is_empty() else from_cell(pool[rng.randi() % pool.size()])


## Leave the middle 3x3 and all four approaches free of optional equipment.
static func in_lane(tile: Vector2i) -> bool:
	var d := (tile-Vector2i(SIZE/2,SIZE/2)).abs()
	return d.x==0 or d.y==0 or (d.x<=1 and d.y<=1)


static func from_cell(cell: Dictionary) -> Dictionary:
	var floor_level: int = cell.get("base_level",0)
	var layout: String = "Network " + cell.get("signature","0000")
	if cell.has("base_level"):
		layout = "District floor L%d" % floor_level if floor_level else "Street access"
	return {"kind":"Standard", "theme":cell.theme, "layout":layout, "base_level":floor_level,
		"cells":[{"id":cell.id, "at":Vector2i.ZERO}]}


static func levels(piece: Dictionary) -> String:
	if piece.cells.size() != 1:
		return "0000"
	return CellDB.get_cell(piece.cells[0].id).get("levels", "0000")


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## What's wrong with a piece (empty = it can be offered).
static func problems(piece: Dictionary) -> Array:
	var out := []
	var cells := _resolve(piece)
	# fills the 7 x 7 exactly, no overlaps
	var covered := {}
	for pc in cells:
		var s: Vector2i = pc.cell.size
		for j in s.y:
			for i in s.x:
				var t: Vector2i = pc.at + Vector2i(i, j)
				if t.x < 0 or t.y < 0 or t.x >= SIZE or t.y >= SIZE:
					out.append("%s sticks out of the piece" % pc.cell.id)
				elif covered.has(t):
					out.append("%s overlaps %s" % [pc.cell.id, covered[t]])
				covered[t] = pc.cell.id
	if covered.size() != SIZE * SIZE:
		out.append("the piece isn't filled (%d of %d tiles)" % [covered.size(),SIZE*SIZE])
	# every cell reachable from every other through open shared sides
	if cells.size() > 1:
		var seen := {0: true}
		var queue := [0]
		while not queue.is_empty():
			var a: int = queue.pop_front()
			for b in cells.size():
				if not seen.has(b) and _joined(cells[a], cells[b]):
					seen[b] = true
					queue.append(b)
		if seen.size() < cells.size():
			var cut := []
			for b in cells.size():
				if not seen.has(b):
					cut.append(cells[b].cell.id)
			out.append("cut off inside the piece: " + ", ".join(cut))
	var lights := 0
	var cover := 0
	for pc in cells:
		var lc := light_and_cover(pc.cell)
		lights += lc.x
		cover += lc.y
	if lights == 0:
		out.append("no light")
	if cover == 0:
		out.append("no cover")
	if open_segments(piece).is_empty():
		out.append("no open side to attach by")
	return out


static func _resolve(piece: Dictionary) -> Array:
	var out := []
	for c in piece.cells:
		out.append({"cell": CellDB.get_cell(c.id), "at": c.at})
	return out


## Lights and cover in a cell, from its prop list.
static func light_and_cover(cell: Dictionary) -> Vector2i:
	var lights := 0
	var cover := 0
	for pr in cell.props:
		var what: String = pr[0]
		if CellBuilder.LIGHT_PROPS.has(what):
			lights += 1
		if CellBuilder.Elevation.is_span(pr) or CellBuilder.scenery_only(pr):
			continue
		if what.begins_with(CellBuilder.Kit.PREFIX) or CellBuilder.COVER_PROPS.has(what) or what.begins_with("city:") or what.begins_with(CellBuilder.Elevation.PREFIX):
			cover += 1
		elif what.begins_with("t:") or what.begins_with("p:"):
			if not CellBuilder.FLAT.has(what.get_file()):
				cover += 1
	return Vector2i(lights, cover)


## Openings of two neighbouring sides must overlap by this much (tiles) for people to cross.
const MIN_OVERLAP := 0.75


# The 3-tile segments along one side of a placed cell: [{from, runs}], 'from' = where the segment
# starts along the side (piece tiles), runs = its open stretches [a, b] in piece tiles.
static func _side_segments(pc: Dictionary, side: String) -> Array:
	var cell: Dictionary = pc.cell
	var at: Vector2i = pc.at
	var s: Vector2i = cell.size
	var out := []
	var along := s.y if side in ["nw", "se"] else s.x
	var base := at.y if side in ["nw", "se"] else at.x
	for k in along / 3:
		var from := base + 3 * k
		var runs := []
		for r in CellDB.openings(cell, side, k):
			runs.append([from + r[0], from + r[1]])
		out.append({"from": from, "runs": runs})
	return out


## Do two lists of open stretches overlap enough to walk through?
static func overlap(ra: Array, rb: Array) -> bool:
	for a in ra:
		for b in rb:
			if minf(a[1], b[1]) - maxf(a[0], b[0]) >= MIN_OVERLAP - 0.01:
				return true
	return false


# Do two placed cells share a side where their openings meet?
static func _joined(a: Dictionary, b: Dictionary) -> bool:
	var sa: Vector2i = a.cell.size
	var sb: Vector2i = b.cell.size
	var pairs := []
	if a.at.x + sa.x == b.at.x:
		pairs.append(["se", "nw"])
	if b.at.x + sb.x == a.at.x:
		pairs.append(["nw", "se"])
	if a.at.y + sa.y == b.at.y:
		pairs.append(["sw", "ne"])
	if b.at.y + sb.y == a.at.y:
		pairs.append(["ne", "sw"])
	for p in pairs:
		for x in _side_segments(a, p[0]):
			for y in _side_segments(b, p[1]):
				if x.from == y.from and overlap(x.runs, y.runs):
					return true
	return false


## The piece's own outer segments that are open: ["nw0", "ne1", ...].
static func open_segments(piece: Dictionary) -> Array:
	var out := []
	for side in ["nw", "ne", "se", "sw"]:
		for k in 2:
			if segment_open(piece, side, k):
				out.append(side + str(k))
	return out


static func segment_open(piece: Dictionary, side: String, index: int) -> bool:
	return not segment_runs(piece, side, index).is_empty()


## The open stretches of one outer segment of the piece (side nw/ne/se/sw, index 0 or 1 from the
## top corner), as [a, b] in tiles along that side of the piece (0..7).
static func segment_runs(piece: Dictionary, side: String, index: int) -> Array:
	var from := 3 * index
	for pc in _resolve(piece):
		var at: Vector2i = pc.at
		var s: Vector2i = pc.cell.size
		var on_side := false
		match side:
			"nw": on_side = at.x == 0
			"ne": on_side = at.y == 0
			"se": on_side = at.x + s.x == SIZE
			"sw": on_side = at.y + s.y == SIZE
		if not on_side:
			continue
		for seg in _side_segments(pc, side):
			if seg.from == from:
				return seg.runs
	return []


## Resolve the same station and terrain for the card and the live map.
static func location_template(location: String) -> Dictionary:
	var id: String = Locations.SPECS[location].theme+"/0000"
	var piece := from_cell(CellDB.get_cell(id))
	piece.location = location
	return resolve_cell(piece,id)


static func resolve_cell(piece: Dictionary, id: String) -> Dictionary:
	var cell := CellDB.get_cell(id)
	var location: String = piece.get("location","")
	if piece.get("kind")=="Standard" and cell.has("station_slot") and not piece.has("station"):
		var front: String = STREET_FRONT.get(location,"")
		if front or location=="Casino":
			cell = cell.duplicate(true)
			var slot: int = cell.station_slot
			if location=="Casino":
				cell.props[slot] = Stations.prop("slots",Vector2(5,1))
			elif front.begins_with("city:"):
				var prop: Array = Templates.ITEMS[front][1].duplicate()
				prop[1] = 5
				prop[2] = 1
				cell.props[slot] = prop
			else:
				cell.props[slot] = [front,5,1,1,0]
	if piece.has("station") and cell.has("station_slot"):
		# Reuse the furniture bay away from the four routes. Never edit the library.
		cell = cell.duplicate()
		cell.props = cell.props.duplicate()
		var bay: Array = cell.props[cell.station_slot]
		cell.props[cell.station_slot] = Stations.prop(piece.station, Vector2(bay[1],bay[2]))
	if piece.get("kind","Standard") != "Standard":
		cell = cell.duplicate(true)
		var building := ""
		match piece.kind:
			"Mega":
				building = ["factory","diner","club","flats"][piece.sector]
			"Landmark":
				building = "arcade"
			"Risk and reward", "Sanctuary":
				var safe: bool = piece.kind == "Sanctuary"
				building = "diner" if safe else "workshop"
				for i in range(1,6):
					cell.special[Vector2i(i,3)] = "blue" if safe else "hatched"
					cell.special[Vector2i(3,i)] = "blue" if safe else "hatched"
			"Corridor", "Intersection":
				for i in SIZE:
					for j in SIZE:
						var lane: int = j if piece.get("horizontal",false) else i
						var cross: bool = piece.kind == "Intersection"
						cell.special[Vector2i(i,j)] = "double" if lane == 3 or (cross and j == 3) else "lane"
						if cross and (i == 3 or j == 3) and (abs(i-3)+abs(j-3) == 2):
							cell.special[Vector2i(i,j)] = "zebra"
		if building != "":
			var prop: Array = Templates.ITEMS["city:"+building][1].duplicate()
			prop[1] = 1.2
			prop[2] = 1.2
			cell.props[0] = prop
	var perks: Dictionary = piece.get("perks",{})
	if cell.has("station_slot") and not cell.get("handmade",false):
		# The two secondary furniture bays double as the shopping district.
		# Otherwise furnish just one corner, leaving the opposite flank open.
		cell = cell.duplicate()
		cell.props = cell.props.duplicate()
		if not perks.has("shops"):
			var bay: int = cell.station_slot+1
			cell.props.remove_at(bay+posmod(hash([id,piece.get("seed",0)]),2))
			# Use an existing corner cover slot so the preview and live city
			# agree, and the four approaches and station bay stay clear.
			var roll := absi(hash([piece.get("seed",0),id,"barrel"]))
			if piece.get("kind")=="Standard" and Locations.SPECS.has(location):
				Locations.dress(cell,piece)
			elif piece.get("kind") == "Standard" and roll % 3 == 0:
				var site: Array = cell.props[bay]
				var kinds := CellBuilder.City.BARRELS
				var index := (roll / 3) % kinds.size()
				var pair := (roll / 18) % 4 == 0
				for i in (2 if pair else 1):
					var off := (.24 if i else -.24) if pair else 0.
					var key: String = kinds[(index+i)%kinds.size()]
					var drum := ["city:"+key,site[1]+off,site[2]-off,86.,Vector2.ONE*.28,Vector2(.5,.86)]
					if i == 0:
						cell.props[bay] = drum
					else:
						cell.props.append(drum)
	if perks and cell.has("station_slot"):
		cell = cell.duplicate(true)
		if perks.has("shops"):
			var shops := ["microchips","fence"]
			if piece.get("station") in shops:
				shops[shops.find(piece.station)] = "workbench"
			for i in shops.size():
				var slot: int = cell.station_slot+1+i
				var bay: Array = cell.props[slot]
				cell.props[slot] = Stations.prop(shops[i],Vector2(bay[1],bay[2]))
		if perks.has("power") or perks.has("pink") or perks.has("greenway"):
			var hue := "green" if perks.has("greenway") else ("pink" if perks.has("pink") else "blue")
			cell.props.append(["Streetlamp",1.35,4.03,0,false,0,{"hue":hue}])
			cell.props.append(["Streetlamp",4.5,2.15,0,true,0,{"hue":hue}])
	if not cell.get("handmade",false) and cell.has("station_slot"):
		_clear_stairs(cell)
	return CellBuilder.Patterns.furnish(cell,piece)


## Keep the approach at the bottom open, including after substituting
## storefronts, barrels, shops and bonus fixtures into the corner bays.
static func _clear_stairs(cell: Dictionary):
	for step in cell.props:
		if not step[0].begins_with("rise:") or CellBuilder.Elevation.is_span(step):
			continue
		var forward: Vector2 = CellBuilder.Elevation.AXES[step[4]]
		var at := Vector2(step[1],step[2])
		var outward := forward.orthogonal()
		if outward.dot(at-Vector2(3,3)) < 0: outward = -outward
		for i in range(cell.station_slot,cell.props.size()):
			var prop: Array = cell.props[i]
			var pos := Vector2(prop[1],prop[2])
			if (pos-Vector2(3,3)).dot(forward)>0.: continue
			var gap := (at-pos).dot(outward)
			if gap >= 1.25: continue
			pos -= (1.25-gap)*outward
			var moved := prop.duplicate()
			# Full-size two-tile buildings would project into the lane once
			# pulled off the curb. Fit both art and collision to the smaller bay.
			if prop[0] in ["city:hq","city:club","city:factory","city:flats"]:
				moved[3] = roundi(prop[3]*.75)
				moved[4] = prop[4]*.75
			moved[1] = pos.x
			moved[2] = pos.y
			cell.props[i] = moved


static func build(piece: Dictionary, seed := 0) -> Node2D:
	var root := Node2D.new()
	root.name = "Piece"
	root.y_sort_enabled = true
	root.set_meta("container", true)
	root.set_meta("piece", piece)
	var rim := Rim.new()
	rim.name = "Rim"
	rim.z_index = -8
	rim.corners = outline()
	rim.style = Rim.Border.style(piece)
	if Locations.SPECS.has(rim.style):
		rim.venue = rim.style.to_upper()
	rim.position.y = -piece.get("base_level",0) * CellBuilder.Elevation.STEP
	root.add_child(rim)
	var k := 0
	for c in piece.cells:
		k += 1
		var cell := resolve_cell(piece, c.id)
		var node := CellBuilder.build(cell, seed + k * 101)
		if not cell.get("handmade",false):
			for lamp in node.get_children():
				if lamp is CellBuilder.PatternLight and lamp.kind in CellBuilder.PatternLight.WALLS:
					rim.wall_lights.append(lamp)
		node.position = CellBuilder.tile_pos(c.at.x, c.at.y)
		root.add_child(node)
	return root


## The piece's outline on the floor (local pixels).
static func outline() -> PackedVector2Array:
	return CellBuilder.outline(Vector2i(SIZE, SIZE))
