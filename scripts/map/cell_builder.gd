extends RefCounted
## Builds a map cell (scripts/map/cell_db.gd) into game nodes: floor tiles, props, walls and
## other art with real collision, stairs you can walk up (scripts/walkable.gd), and the cell's
## player start point.
##
##   var node := CellBuilder.build(CellDB.get_cell("alley/0000"), 7)
##   map_world.add_child(node)        # a y-sorted node; set node.position to place it
##
## The cell node's position is tile (0, 0) of the cell. Everything solid stays inside the cell
## (footprints are trimmed to its edges); tall art may still be drawn past them.
##
## Collision follows the rest of the game: layer 1 = solid (Footprint, blocks walking), layer 2
## = Hitbox (stops bullets), layer 4 = climbable (only henchmen bump into it), layer 16 = parts of
## stairs people on the ground can't walk into (made by walkable.gd).

const CellDB = preload("res://scripts/map/cell_db.gd")
const ArtShapes = preload("res://scripts/map/art_shapes.gd")
const WalkableScript = preload("res://scripts/walkable.gd")
const City = preload("res://scripts/map/city_art.gd")
const Ground = preload("res://scripts/map/city_ground.gd")
const Kit = preload("res://scripts/map/street_kit.gd")
const Elevation = preload("res://scripts/map/elevation.gd")
const Patterns = preload("res://scripts/map/light_patterns.gd")
const PatternLight = preload("res://scripts/map/pattern_light.gd")

const Grid = preload("res://scripts/map/cell_grid.gd")
const TILE_W := Grid.W
const TILE_H := Grid.H

const PROP_SCENES := {
	"Halo":"res://scenes/props/betty.tscn",
	"Flood":"res://scenes/props/betty.tscn",
	"Twin":"res://scenes/props/betty.tscn",
	"Pylon":"res://scenes/props/betty.tscn",
	"Arc":"res://scenes/props/betty.tscn",
	"Spot":"res://scenes/props/betty.tscn",
	"Dumpster": "res://scenes/props/dumpster.tscn",
	"Barrel": "res://scenes/props/barrel.tscn",
	"Boxes": "res://scenes/props/boxes.tscn",
	"Streetlamp": "res://scenes/props/streetlamp.tscn",
	"LampOff": "res://scenes/props/streetlamp.tscn",
	"Betty": "res://scenes/props/betty.tscn",
	"HalfWall": "res://scenes/props/halfwall.tscn",
	"FloorLight": "res://scenes/props/floorlight.tscn",
	"ElectricalBox": "res://scenes/props/electrical_box.tscn",
	"Barrier": "res://scenes/props/barrier.tscn",
}
## Props that light the area (a piece needs one) and props that give cover.
const LIGHT_PROPS := ["Halo","Flood","Twin","Pylon","Arc","Spot","Streetlamp", "Betty", "HalfWall", "FloorLight"] + Patterns.NAMES
const COVER_PROPS := ["Dumpster", "Barrel", "Boxes", "HalfWall", "ElectricalBox", "Barrier"]


## Rubbish lying flat on the floor: drawn under everyone, nothing to bump into.
const FLAT := ["trash_newspaper", "trash_papers", "trash_cans", "trash_cigarettes", "trash_stain_big",
	"trash_stain", "trash_bottle_down", "trash_paper_bits", "trash_crumpled", "trash_can_pair",
	"trash_tray", "trash_rings", "trash_napkins", "trash_can_tab", "trash_bottle", "trash_cardboard",
	"trash_flat_box", "trash_green_bag", "trash_coffee", "trash_cup", "trash_bottles", "trash_pizza_box",
	"trash_pallet", "trash_spilled_can"]
## Long, thin pieces that stand along a line (walls, fences, railings, the roof's parapet): their
## collision is a strip along the line they run on. Not flipped = runs along j, flipped = along i.
const LINE_PREFIXES := ["walls_", "fences_chain", "fences_double_gate", "fences_door_gate", "fences_rail",
	"fences_spike", "roof_terrain_19"]
const LINE_THICKNESS := 0.32     # tiles (half of it is trimmed off when the wall sits on a cell edge)
## How far enemy pathfinding keeps from props on cell-built maps: the width of an enemy's feet
## (34 px). The Alley uses 44, but cells are tighter and the feet are only half as tall as wide.
const NAV_KEEP_AWAY := 34.0

# Ground contacts in percentages of the displayed sprite, before mirroring.
# These bases are offset or run diagonally across the image. A centered
# diamond or the silhouette of the old tile would block the wrong pavement.
const BASES := {
	"jersey": [5,57, 15,51, 96,85, 85,97],
	"bollard": [6,90, 49,82, 94,90, 51,98],
	"scissor": [16,85, 62,67, 85,80, 35,97],
	"lamp_pair": [12,89, 54,82, 89,90, 47,98],
	"striped": [5,81, 77,20, 94,32, 24,97],
	"trim": [6,82, 92,29, 97,39, 10,96],
	"roadlamp": [3,94, 15,89, 29,94, 16,99],
	"lamp": [4,94, 18,89, 37,94, 21,99],
	"arch": [5,94, 18,88, 37,94, 21,99],
	"flag": [5,91, 33,80, 80,89, 37,98],
	"boxes": [6,80, 55,67, 94,81, 66,97, 20,94],
	"stack": [5,84, 60,64, 96,76, 38,97],
	"pallets": [6,85, 68,64, 95,74, 34,97],
	"trolley": [10,84, 69,68, 92,78, 34,96],
	"generator": [7,83, 61,69, 94,81, 35,96],
	"motor": [5,84, 66,67, 96,79, 33,97],
	"bin": [8,82, 62,70, 93,79, 39,96],
	"cart": [11,85, 53,74, 88,85, 52,97],
	"scrap": [7,82, 57,65, 92,78, 40,97],
	"crate": [6,84, 60,69, 94,79, 38,97],
	"cargo": [5,85, 66,67, 94,77, 34,97],
	"chest": [6,86, 62,68, 95,77, 37,97],
	"fences_chain": [2,86, 95,47, 98,55, 5,95],
	"fences_double_gate": [3,73, 96,88, 96,98, 3,82],
	"fences_bike_rack": [4,85, 86,49, 97,57, 13,98],
	"fences_rail": [4,88, 92,64, 97,73, 8,98],
	"fences_rail2": [4,88, 92,61, 97,70, 8,98],
	"trash_crate": [7,77, 51,59, 93,80, 52,97],
	"trash_small_box": [5,76, 52,59, 95,79, 44,97],
	"trash_box": [6,80, 56,60, 95,78, 42,97],
	"trash_open_box": [6,81, 65,62, 95,79, 41,97],
	"roof_details_skylight": [5,84, 72,55, 96,69, 31,97],
	"rooftop_27": [5,84, 72,55, 96,69, 31,97],
	"rooftop_07": [5,72, 62,44, 95,66, 40,97],
	"roof_details_antenna": [37,94, 50,88, 63,94, 50,99],
	"rooftop_22": [37,94, 50,88, 63,94, 50,99],
	"deck": [5,85, 51,58, 95,73, 45,97],
	"service_ramp": [10,81, 61,55, 90,68, 39,94],
	"glass_steps": [5,88, 68,58, 95,70, 35,98],
	"escalator": [4,88, 67,59, 95,71, 34,98],
	"ramp": [4,81, 62,53, 96,68, 40,98],
	"steps": [4,83, 62,55, 96,70, 38,98],
}


static func _sprite_base(sprite: Sprite2D, key: String) -> PackedVector2Array:
	var coords: Array = BASES[key]
	var rect := sprite.get_rect()
	var result := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		var uv := Vector2(coords[i], coords[i + 1]) / 100.0
		if sprite.flip_h:
			uv.x = 1.0 - uv.x
		result.append(sprite.transform * (rect.position + rect.size * uv))
	return result

## Whole buildings (art pixels, from tools/build_alley.ps1): the walls' base (left, front,
## right corners), the stairs (bottom edge on the floor, top edge as drawn), the landing as drawn
## and how far up it is.
const BUILDINGS := {
	"bldg_fire_escape": {"body": [Vector2(125, 875), Vector2(455, 1040), Vector2(1075, 730)],
		"bottom": [Vector2(650, 945), Vector2(770, 1000)], "top": [Vector2(845, 612), Vector2(945, 662)],
		"landing": [Vector2(830, 600), Vector2(1025, 520), Vector2(1185, 595), Vector2(990, 680)], "height": 245.0},
	"bldg_balcony": {"body": [Vector2(260, 974), Vector2(465, 1070), Vector2(1060, 838)],
		"bottom": [Vector2(130, 1058), Vector2(262, 1092)], "top": [Vector2(345, 752), Vector2(455, 787)],
		"landing": [Vector2(346, 751), Vector2(362, 726), Vector2(995, 612), Vector2(1005, 655), Vector2(462, 800), Vector2(456, 786)], "height": 205.0},
	"bldg_rooftop_deck": {"body": [Vector2(45, 925), Vector2(520, 1055), Vector2(830, 895)],
		"bottom": [Vector2(1062, 962), Vector2(1160, 930)], "top": [Vector2(925, 680), Vector2(995, 660)],
		"landing": [Vector2(835, 570), Vector2(1010, 472), Vector2(1212, 537), Vector2(1000, 660), Vector2(925, 676), Vector2(835, 690)], "height": 202.0},
	"bldg_garage": {"body": [Vector2(70, 965), Vector2(550, 1055), Vector2(1010, 830)],
		"bottom": [Vector2(858, 1072), Vector2(972, 1084)], "top": [Vector2(999, 817), Vector2(1085, 827)],
		"landing": [Vector2(602, 782), Vector2(1010, 692), Vector2(1210, 760), Vector2(880, 882)], "height": 193.0},
}
## Pieces you walk up (from tools/build_alley.ps1): ground outline and climb low/high points as
## fractions of the art, height in screen pixels at the scale the Alley used.
const CLIMBS := {
	"loading_dock": {"scale": 0.6, "outline": [Vector2(0.01, 0.89), Vector2(0.2, 0.99), Vector2(0.68, 0.95), Vector2(0.97, 0.8), Vector2(0.55, 0.6), Vector2(0.25, 0.75)],
		"low": Vector2(0.105, 0.94), "high": Vector2(0.37, 0.82), "height": 135.0},
	"metal_stairs": {"scale": 0.42, "outline": [Vector2(0.02, 0.86), Vector2(0.3, 0.98), Vector2(0.52, 0.97), Vector2(0.92, 0.78), Vector2(0.78, 0.68), Vector2(0.2, 0.78)],
		"low": Vector2(0.18, 0.9), "high": Vector2(0.48, 0.88), "height": 350.0},
	"ramp": {"scale": 0.36, "outline": [Vector2(0.01, 0.78), Vector2(0.38, 0.97), Vector2(0.98, 0.65), Vector2(0.61, 0.46)],
		"low": Vector2(0.195, 0.875), "high": Vector2(0.555, 0.683), "height": 110.0},
	"concrete_stairs": {"scale": 0.36, "outline": [Vector2(0.0, 0.75), Vector2(0.4, 0.98), Vector2(0.99, 0.65), Vector2(0.59, 0.42)],
		"low": Vector2(0.318, 0.799), "high": Vector2(0.613, 0.634), "height": 145.0},
}
## Overhead pieces you walk under: only these parts stand on the floor (art pixels).
const OVERHEAD := {
	"walkway_bridge": [
		[Vector2(5, 1010), Vector2(150, 1080), Vector2(262, 1040), Vector2(110, 962)],        # the stairs
		[Vector2(298, 1045), Vector2(385, 1105), Vector2(472, 1050), Vector2(385, 995)],      # left pillar
		[Vector2(1008, 740), Vector2(1095, 805), Vector2(1182, 745), Vector2(1095, 690)],     # right pillar
	],
}
## Gutted rooms: the floor's front, left and right corners (fractions of the art, as in
## tools/build_alley.ps1) and how far back the walkable floor goes (the rest is furniture and walls).
const ROOM_FRONT := Vector2(0.5, 0.935)
const ROOM_LEFT := Vector2(0.06, 0.71)
const ROOM_RIGHT := Vector2(0.94, 0.71)
const ROOM_FLOOR_DEPTH := 0.82

static var _cache := {}


static func tile_pos(i: float, j: float) -> Vector2:
	return Grid.project(i, j)


static func tile_of(p: Vector2) -> Vector2:
	return Vector2((p.x / TILE_W + p.y / TILE_H) / 2.0, (p.y / TILE_H - p.x / TILE_W) / 2.0)


## The cell's outline on the floor (local pixels): top, right, bottom, left corners.
static func outline(size: Vector2i) -> PackedVector2Array:
	return PackedVector2Array([tile_pos(-0.5, -0.5), tile_pos(size.x - 0.5, -0.5),
		tile_pos(size.x - 0.5, size.y - 0.5), tile_pos(-0.5, size.y - 0.5)])


static func light_level(cell: Dictionary, pr: Array) -> int:
	if pr[0] not in LIGHT_PROPS:
		return 0
	var base: int = cell.get("base_level",0)
	if pr.size() > 5 and pr[5] == 0:
		return base
	return base + Elevation.deck_at(cell.props,Vector2(pr[1],pr[2]))


static func can_toggle(key: String) -> bool:
	if key.begins_with(Kit.PREFIX):
		return true
	if key.begins_with("city:"):
		return not key.begins_with("city:station_")
	if key.begins_with("p:") or key.begins_with("t:"):
		var file := key.substr(2).get_file()
		return not (CLIMBS.has(file) or BUILDINGS.has(file) or file.begins_with("room_"))
	return false


static func scenery_only(pr: Array) -> bool:
	return pr.back() is Dictionary and pr.back().get("scenery",false)


## Builds one cell. The same seed always gives the same floor and facade.
static func build(cell: Dictionary, seed := 0) -> Node2D:
	var root := Node2D.new()
	root.name = String(cell.name).to_pascal_case().replace("-", "")
	root.y_sort_enabled = true
	root.set_meta("cell_id", cell.id)
	root.set_meta("container", true)
	var info := {"errors": [], "lights": 0, "cover": 0, "overhang": [], "walkables": 0, "solids": 0}
	root.set_meta("info", info)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell.id) ^ seed
	_build_floor(cell, root, rng)
	var lift: float = cell.get("base_level",0) * Elevation.STEP
	if lift > 0:
		var deck := WalkableScript.new()
		deck.name = "District"
		deck.modular = true
		deck.district = true
		deck.base_height = lift
		deck.height = lift
		deck.position = tile_pos(3,3)
		deck.outline = Transform2D(0,-deck.position) * outline(cell.size)
		deck.clip_to = deck.outline
		deck.flat_outline = deck.outline
		root.add_child(deck)
		root.get_node("Floor").position.y = -lift
		var facade := preload("res://scripts/map/district_facade.gd").new()
		facade.corners = outline(cell.size)
		facade.lift = lift
		facade.z_index = -10
		root.add_child(facade)
	if cell.has("boss"):
		var paint: Node2D
		if cell.boss in ["sold_out","rummage","crescendo","toxolotl"]:
			paint = preload("res://scripts/map/encore_floor.gd").new()
			paint.name = "EncoreFloor"
		elif cell.boss in ["pinch","madame_static"]:
			paint = preload("res://scripts/map/arcade_floor.gd").new()
			paint.name = "ArcadeFloor"
		else:
			paint = preload("res://scripts/map/arena_floor.gd").new()
		paint.arena = cell.boss
		paint.position = tile_pos(4,4)
		paint.z_index = -9
		root.add_child(paint)
		var boss_start := Marker2D.new()
		boss_start.name = "BossStart"
		boss_start.position = tile_pos(cell.boss_spot.x,cell.boss_spot.y)
		root.add_child(boss_start)
	var decals := Node2D.new()
	decals.name = "Decals"
	decals.position.y = -lift
	decals.z_index = -9
	root.add_child(decals)
	var n := 0
	for pr in cell.props:
		n += 1
		var first := root.get_child_count()
		var first_decal := decals.get_child_count()
		if pr[0].begins_with(Kit.PREFIX):
			var art := Kit.new()
			art.name = "Sprite"
			art.setup(pr[0], pr[4])
			var body := StaticBody2D.new()
			body.name = "Street%d" % n
			# Low street furniture up through freight crates, in either rotation.
			body.set_meta("street_kit",pr[0])
			if art.lift <= 49:
				body.add_to_group("step_over")
			if art.lift <= 84:
				body.add_to_group("vaultable")
			body.collision_mask = 0
			body.position = tile_pos(pr[1],pr[2])
			body.add_child(art)
			root.add_child(body)
			City.shadow(body, art.get_rect().size.x)
			_add_solid_shapes(cell,body,[art.base],-art.lift,body.position,pr[0],info)
			info.cover += 1
		elif pr[0].begins_with(Elevation.PREFIX):
			_elevation(cell, pr, n, root, info)
		elif pr[0].begins_with("city:"):
			_city_prop(cell, pr, n, rng, root, decals, info)
		elif pr[0].begins_with("detail:"):
			City.scatter(decals, pr[0].substr(7), tile_pos(pr[1], pr[2]), pr[3], pr[4])
		else:
			_place(cell, pr, n, root, decals, info)
		if lift > 0 and pr[0] not in LIGHT_PROPS and not pr[0].begins_with(Elevation.PREFIX):
			for k in range(first,root.get_child_count()):
				var prop := root.get_child(k)
				prop.set_meta("floor_lift",lift)
				# Leave collision and station interaction in floor coordinates.
				if prop is StaticBody2D:
					for child in prop.get_children():
						if child is Node2D and not child is CollisionPolygon2D and not child is CollisionShape2D:
							child.position.y -= lift
				elif prop is Node2D:
					prop.position.y -= lift
		if scenery_only(pr) and can_toggle(pr[0]):
			for k in range(first,root.get_child_count()):
				var prop := root.get_child(k)
				if prop is StaticBody2D:
					for child in prop.get_children():
						if child is CollisionPolygon2D or child is Area2D:
							child.free()
		if cell.get("handmade", false):
			for k in range(first, root.get_child_count()):
				root.get_child(k).set_meta("prop_index", n - 1)
			for k in range(first_decal, decals.get_child_count()):
				decals.get_child(k).set_meta("prop_index", n - 1)
	for lamp in root.get_children():
		if lamp is PatternLight:
			lamp.bind_surfaces(root,lift)
	var spot := Marker2D.new()
	spot.name = "PlayerStart"
	spot.position = tile_pos(cell.spot.x, cell.spot.y)
	root.add_child(spot)
	# Standalone arenas own their border in the editor, playtests and runs.
	if cell.has("boss") or cell.id.begins_with("hidden/"):
		var rim := preload("res://scripts/map/city_rim.gd").new()
		rim.name = "Rim"
		rim.corners = outline(cell.size)
		rim.z_index = -8
		rim.position.y = -lift
		rim.style = rim.Border.style(cell)
		if cell.has("boss"):
			rim.venue = String(CellDB.BossCells.SPECS[cell.boss][1]).trim_prefix("The ").to_upper()
		root.add_child(rim)
	return root


static func _elevation(cell: Dictionary, pr: Array, n: int, root: Node2D, info: Dictionary) -> void:
	var art := Elevation.new()
	art.name = "Sprite"
	art.setup(pr[0], pr[4])
	art.suspended = Elevation.is_span(pr)
	var surface := WalkableScript.new()
	surface.name = "Elevation%d" % n
	surface.position = tile_pos(pr[1], pr[2])
	surface.modular = true
	surface.open_below = art.suspended
	surface.outline = art.base
	surface.district_lift = cell.get("base_level",0) * Elevation.STEP
	surface.height = surface.district_lift + art.level * Elevation.STEP
	surface.base_height = surface.district_lift + art.start_level * Elevation.STEP
	art.position.y = -surface.district_lift
	art.light = Elevation.LIGHTS[mini(Elevation.MAX_LEVEL,cell.get("base_level",0)+art.level)-1]
	surface.low_point = art.project(0, .5, false)
	surface.high_point = art.project(1, .5, false)
	if art.start_level == art.level:
		surface.flat_outline = art.base
	surface.clip_to = Transform2D(0, -surface.position) * outline(cell.size)
	surface.add_child(art)
	root.add_child(surface)
	_note_overhang(cell, art.base, surface.position, pr[0], info)
	info.walkables += 1
	if not art.suspended:
		info.cover += 1
		info.solids += 1


static func _load(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


# ---------------------------------------------------------------- floor

static func _build_floor(cell: Dictionary, root: Node2D, rng: RandomNumberGenerator) -> void:
	var fl := Node2D.new()
	fl.name = "Floor"
	fl.z_index = -10
	root.add_child(fl)
	for j in cell.size.y:
		for i in cell.size.x:
			var turns: int = cell.get("turns", {}).get(Vector2i(i,j), 0)
			var key := Ground.choose(cell, i, j, rng)
			var tile := Ground.tile(key, tile_pos(i, j), turns)
			if key=="manhole":
				tile.set_meta("manhole",true)
			fl.add_child(tile)


# ---------------------------------------------------------------- props

static func _place(cell: Dictionary, pr: Array, n: int, root: Node2D, decals: Node2D, info: Dictionary) -> void:
	var what: String = pr[0]
	if what == "Block":
		_block(cell, pr, n, root, info)
		return
	var at := tile_pos(pr[1], pr[2])
	if what in Patterns.NAMES:
		var lamp := PatternLight.new()
		lamp.name = "%s%d" % [what.replace(" ",""), n]
		lamp.setup(pr,light_level(cell,pr)*Elevation.STEP)
		root.add_child(lamp)
		info.lights += 1
		return
	if PROP_SCENES.has(what):
		var scene := _load(PROP_SCENES[what]) as PackedScene
		if scene == null:
			info.errors.append("missing prop scene " + what)
			return
		var node := scene.instantiate() as Node2D
		node.name = "%s%d" % [what, n]
		if what in ["HalfWall", "Barrier"]:
			node.add_to_group("vaultable")
		node.position = at
		root.add_child(node)
		if what == "LampOff":
			# starts broken and stays dark
			node.ready.connect(func(): node.switch_off(1.0e9), CONNECT_ONE_SHOT)
		if LIGHT_PROPS.has(what) or what == "LampOff":
			City.fixture(node, what, cell.id)
			if cell.has("boss") and what != "LampOff":
				var hues: Array = {"rampage":["orange","blue","red"], "prism":["pink","blue","purple"],
					"rgb01":["red","orange","green","blue","purple"], "pinch":["orange","red"],
					"madame_static":["orange","blue","purple"]}.get(cell.boss,["pink","blue","green"])
				node.colours.assign([hues[info.lights % hues.size()]])
			if pr.back() is Dictionary and pr.back().has("hue"):
				node.colours.assign([pr.back().hue])
			var tier := light_level(cell, pr)
			if tier > 0:
				node.mount_lift = tier * Elevation.STEP
				node.position.y -= node.mount_lift
				node.z_index = 1
				# Deck fixtures sit above the street physics plane. Keep that
				# plane clear and leave narrow walkways traversable.
				for shape in node.get_children():
					if shape is CollisionPolygon2D:
						shape.free()
			info.lights += 1 if what != "LampOff" else 0
		if COVER_PROPS.has(what):
			if not LIGHT_PROPS.has(what):
				City.cover(node, what, cell.id)
				if pr[4]:
					var sprite := node.get_node("Sprite") as Sprite2D
					sprite.flip_h = not sprite.flip_h
					node.get_node("Shadow").scale.x *= -1
					for shape in node.find_children("*", "CollisionPolygon2D", true, false):
						shape.polygon = _flip_x(shape.polygon)
			info.cover += 1
		# flipped: lights and half walls mirror themselves (collision too) when they start up
		var mirror := bool(pr[4]) and "mirrored" in node
		if mirror:
			node.mirrored = true
		var foot := node.get_node_or_null("Footprint") as CollisionPolygon2D
		if foot:
			# keep the solid part inside the cell (the picture may still reach past the edge),
			# so neighbouring cells' openings line up. Mirrored props are trimmed as they'll
			# stand, then flipped back so their own mirroring puts them right.
			var shape := _flip_x(foot.polygon) if mirror else foot.polygon
			_note_overhang(cell, shape, at, what, info)
			var parts := _clip_to_cell(cell, shape, at)
			if parts.is_empty():
				info.errors.append(what + " lies outside the cell")
			else:
				foot.polygon = _flip_x(parts[0]) if mirror else parts[0]
				for k in range(1, parts.size()):
					var extra := CollisionPolygon2D.new()
					extra.name = "Footprint%d" % (k + 1)
					extra.polygon = _flip_x(parts[k]) if mirror else parts[k]
					node.add_child(extra)
		return
	var file := what.substr(2).get_file()
	if FLAT.has(file):
		# Keep visual detail at the edges of the travel lanes.
		return
	var path := ""
	if what.begins_with("t:"):
		path = "res://art/tiles/" + what.substr(2) + ".png"
	elif what.begins_with("p:"):
		path = "res://art/props/" + what.substr(2) + ".png"
	else:
		info.errors.append("unknown prop " + what)
		return
	var tex: Texture2D
	if not City.RESKINS.has(file):
		tex = _load(path) as Texture2D
		if tex == null:
			info.errors.append("missing art " + path)
			return
	if not ArtShapes.SHAPES.has(path):
		info.errors.append("no shape for %s (run tests/bake_art_shapes.gd)" % path)
		return
	var art := Art.new(path, tex, ArtShapes.SHAPES[path], float(pr[3]), bool(pr[4]))
	if BUILDINGS.has(file):
		_building(cell, art, BUILDINGS[file], at, n, root, info)
	elif CLIMBS.has(file):
		_climb(cell, art, CLIMBS[file], at, n, root, info)
	elif OVERHEAD.has(file):
		_overhead(cell, art, OVERHEAD[file], at, n, root, info)
	elif file.begins_with("room_"):
		_room(cell, art, at, n, root, info)
	elif _is_line(file):
		_line(cell, art, at, n, root, info)
	else:
		_solid(cell, art, at, n, root, info, file)


static func _is_line(file: String) -> bool:
	for p in LINE_PREFIXES:
		if file.begins_with(p):
			return true
	return false


# District scenery has explicit ground dimensions in tiles. A canopy or
# overhanging sign is never part of the player's walking collision.
static func _city_prop(cell: Dictionary, pr: Array, n: int, rng: RandomNumberGenerator,
		root: Node2D, decals: Node2D, info: Dictionary) -> void:
	var at := tile_pos(pr[1], pr[2])
	var source: String = pr[0].substr(5)
	var key := source
	if not cell.get("handmade", false) and City.VARIANTS.has(pr[0]):
		var variants: Array = City.VARIANTS[pr[0]]
		key = variants[rng.randi() % variants.size()]
	var body := StaticBody2D.new()
	body.name = key.to_pascal_case() + str(n)
	if source in ["bench","barrier","divider","case","crate"]:
		body.add_to_group("vaultable")
	if key.begins_with("station_"):
		body.set_meta("station", key.trim_prefix("station_"))
	body.collision_mask = 0
	body.position = at
	root.add_child(body)
	var span: Vector2 = pr[4] * .5
	var foot := PackedVector2Array()
	for p in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		foot.append(tile_pos(p.x * span.x, p.y * span.y))
	# Variants keep the original building's base and hitbox height.
	var rect: Rect2 = City.Atlas.REGIONS[source][1]
	var s := Sprite2D.new()
	s.name = "Sprite"
	s.flip_h = pr.size() > 6 and pr[6]
	City.skin(s, key, pr[3], pr[5], pr[3] * rect.size.y / rect.size.x)
	body.add_child(s)
	if BASES.has(key):
		foot = _sprite_base(s, key)
	elif key.begins_with("station_"):
		# The two deck edges span 240 of the 256 drawing units.
		var front := 120 if key == "station_beacon" else (132 if key == "station_slots" else 156)
		var half := Vector2(front, 240 - front) * float(pr[3]) / 512.0
		for i in 4:
			var a := half.x if i < 2 else -half.x
			var b := half.y if i in [1, 2] else -half.y
			foot[i] = Vector2((a + b) * (-1 if s.flip_h else 1), (b - a) * .5)
		City.station_base(body, key)
	else:
		# A wide storefront's tile diamond can extend well past its front wall.
		var front := maxf(s.get_rect().end.y * s.scale.y, absf(foot[1].y) + .01)
		if foot[2].y > front:
			var left := foot[3].lerp(foot[2], inverse_lerp(foot[3].y, foot[2].y, front))
			var right := foot[1].lerp(foot[2], inverse_lerp(foot[1].y, foot[2].y, front))
			foot[2] = right
			foot.insert(3, left)
	_add_solid_shapes(cell, body, [foot], s.get_rect().position.y * s.scale.y, at, key, info)
	info.cover += 1
	City.shadow(body, pr[3])
	var first_decal := decals.get_child_count()
	City.dress(body, decals, key, pr[3])
	if s.flip_h:
		for child in body.get_children():
			if child is Sprite2D and child != s:
				child.position.x *= -1
		for index in range(first_decal, decals.get_child_count()):
			var decal := decals.get_child(index) as Sprite2D
			decal.position.x = 2 * at.x - decal.position.x
			decal.flip_h = not decal.flip_h


# A solid piece: footprint from the art's base (left, front, right corners), pulled in a little.
static func _solid(cell: Dictionary, art: Art, at: Vector2, n: int, root: Node2D, info: Dictionary, file: String) -> void:
	var body := _body(file.to_pascal_case() + str(n), at, art, root)
	var key: String = City.RESKINS[file][0] if City.RESKINS.has(file) else file
	var foot: PackedVector2Array
	if BASES.has(key):
		foot = _sprite_base(body.get_node("Sprite"), key)
	else:
		foot = art.lump_footprint()
		var center := _centroid(foot)
		for i in foot.size():
			foot[i] = center.lerp(foot[i], .9)
	_add_solid_shapes(cell, body, [foot], art.top_local(), at, file, info)
	info.cover += 1


# A wall, fence or railing: a strip along the line it stands on.
static func _line(cell: Dictionary, art: Art, at: Vector2, n: int, root: Node2D, info: Dictionary) -> void:
	var file := art.path.get_file().get_basename()
	var t := LINE_THICKNESS / 2.0
	var polys := []
	var here := tile_of(at)
	var body := _body(file.to_pascal_case() + str(n), at, art, root)
	var key: String = City.RESKINS[file][0] if City.RESKINS.has(file) else file
	var local_polys := []
	if BASES.has(key):
		local_polys.append(_sprite_base(body.get_node("Sprite"), key))
	elif CORNER_WALLS.has(file):
		# an inside corner: two arms from the corner it's placed on, along both back edges
		var arm := art.w * art.scale * 0.5 / TILE_W
		polys.append(PackedVector2Array([here + Vector2(-t, -t), here + Vector2(t, -t), here + Vector2(t, arm), here + Vector2(-t, arm)]))
		polys.append(PackedVector2Array([here + Vector2(-t, -t), here + Vector2(arm, -t), here + Vector2(arm, t), here + Vector2(-t, t)]))
	else:
		polys.append(_line_strip(art, at, t))
	for poly in polys:
		var local := PackedVector2Array()
		for p in poly:
			local.append(tile_pos(p.x, p.y) - at)
		local_polys.append(local)
	_add_solid_shapes(cell, body, local_polys, art.top_local(), at, file, info)
	info.cover += 1


## Walls with an inside corner (drawn from inside: two arms meeting at the back).
const CORNER_WALLS := ["walls_05"]


# A strip (tile coordinates) along the line a wall stands on.
static func _line_strip(art: Art, at: Vector2, t: float) -> PackedVector2Array:
	var ends := art.base_ends()
	var a := tile_of(at + art.local(ends[0]))
	var b := tile_of(at + art.local(ends[1]))
	var along_i: bool = art.flip       # flipped walls run along i, the others along j
	var poly := PackedVector2Array()
	if along_i:
		var j := (a.y + b.y) / 2.0
		var i0 := minf(a.x, b.x)
		var i1 := maxf(a.x, b.x)
		poly = PackedVector2Array([Vector2(i0, j - t), Vector2(i1, j - t), Vector2(i1, j + t), Vector2(i0, j + t)])
	else:
		var i := (a.x + b.x) / 2.0
		var j0 := minf(a.y, b.y)
		var j1 := maxf(a.y, b.y)
		poly = PackedVector2Array([Vector2(i - t, j0), Vector2(i + t, j0), Vector2(i + t, j1), Vector2(i - t, j1)])
	return poly


# A whole building: solid walls, plus stairs and a landing you can walk up.
static func _building(cell: Dictionary, art: Art, lay: Dictionary, at: Vector2, n: int, root: Node2D, info: Dictionary) -> void:
	var b: Array = lay.body
	var body_px := [b[0], b[1], b[2], b[0] + b[2] - b[1]]
	var foot := PackedVector2Array()
	for p in body_px:
		foot.append(art.local(p))
	var file := art.path.get_file().get_basename()
	var node := _body(file.to_pascal_case() + str(n), at, art, root)
	_add_solid_shapes(cell, node, [foot], art.top_local(), at, file, info)
	info.cover += 1
	var h: float = lay.height
	var stairs := PackedVector2Array([art.local(lay.bottom[0]) + at, art.local(lay.bottom[1]) + at,
		art.local(lay.top[1] + Vector2(0, h)) + at, art.local(lay.top[0] + Vector2(0, h)) + at])
	var flat := PackedVector2Array()
	for p in lay.landing:
		flat.append(art.local(p + Vector2(0, h)) + at)
	var w = WalkableScript.new()
	w.name = "Stairs%d" % n
	w.supports.append(node)
	w.stairs_outline = stairs
	w.flat_outline = flat
	w.height = h * art.scale
	w.clip_to = outline(cell.size)
	root.add_child(w)
	info.walkables += 1
	_note_overhang(cell, stairs, Vector2.ZERO, file + " stairs", info)
	_note_overhang(cell, flat, Vector2.ZERO, file + " landing", info)
	# Freestanding workshop buildings can be approached from behind.
	if cell.get("handmade", false):
		return
	# the ground behind the front walls is all building (hidden behind the picture): solid from
	# the walls back to the cell's back corner, except under the stairs and landing (those handle
	# themselves)
	var imax := -INF
	var jmax := -INF
	for p in foot:
		var t := tile_of(at + p)
		imax = maxf(imax, t.x)
		jmax = maxf(jmax, t.y)
	var behind := PackedVector2Array([tile_pos(-0.5, -0.5), tile_pos(imax, -0.5), tile_pos(imax, jmax), tile_pos(-0.5, jmax)])
	var parts: Array = [behind]
	for cut in [stairs, flat]:
		var next := []
		for part in parts:
			next.append_array(Geometry2D.clip_polygons(part, cut))
		parts = next
	var back := StaticBody2D.new()
	back.name = "Behind%d" % n
	w.supports.append(back)
	back.collision_mask = 0
	root.add_child(back)
	for part in parts:
		if Geometry2D.is_polygon_clockwise(part) != Geometry2D.is_polygon_clockwise(behind):
			continue    # a hole left by the cut, not floor
		for piece in _clip_to_cell(cell, part, Vector2.ZERO):
			var cp := CollisionPolygon2D.new()
			cp.name = _foot_name(back)
			cp.polygon = piece
			back.add_child(cp)


# A ramp, dock or stairs: henchmen bump into it, the player walks up it.
static func _climb(cell: Dictionary, art: Art, lay: Dictionary, at: Vector2, n: int, root: Node2D, info: Dictionary) -> void:
	var outline_local := PackedVector2Array()
	for f in lay.outline:
		outline_local.append(art.local(art.frac(f)))
	var file := art.path.get_file().get_basename()
	var body := _body(file.to_pascal_case() + str(n), at, art, root)
	body.collision_layer = 4
	var c := _centroid(outline_local)
	var shrunk := PackedVector2Array()
	for p in outline_local:
		shrunk.append(c + (p - c) * 0.95)
	var parts := _clip_to_cell(cell, shrunk, at)
	if parts.is_empty():
		info.errors.append(file + " lies outside the cell")
	for part in parts:
		var cp := CollisionPolygon2D.new()
		cp.name = _foot_name(body)
		cp.polygon = part
		body.add_child(cp)
	_note_overhang(cell, outline_local, at, file, info)
	var w = WalkableScript.new()
	w.name = "Walkable"
	w.outline = outline_local
	w.low_point = art.local(art.frac(lay.low))
	w.high_point = art.local(art.frac(lay.high))
	w.height = float(lay.height) * art.scale / float(lay.scale)
	var clip := PackedVector2Array()
	for p in outline(cell.size):
		clip.append(p - at)
	w.clip_to = clip
	body.add_child(w)
	info.walkables += 1
	info.solids += 1


# Something you walk under: only its feet are solid.
static func _overhead(cell: Dictionary, art: Art, feet: Array, at: Vector2, n: int, root: Node2D, info: Dictionary) -> void:
	var file := art.path.get_file().get_basename()
	var body := _body(file.to_pascal_case() + str(n), at, art, root)
	var polys := []
	for f in feet:
		var poly := PackedVector2Array()
		for p in f:
			poly.append(art.local(p))
		polys.append(poly)
	_add_solid_shapes(cell, body, polys, art.top_local(), at, file, info, false)
	info.cover += 1


# A gutted room in the back corner: its back walls and furniture block the cell's two back sides.
static func _room(cell: Dictionary, art: Art, at: Vector2, n: int, root: Node2D, info: Dictionary) -> void:
	var front := art.local(art.frac(ROOM_FRONT)) + at
	var left := art.local(art.frac(ROOM_LEFT)) + at
	var right := art.local(art.frac(ROOM_RIGHT)) + at
	if art.flip:
		var swap := left
		left = right
		right = swap
	# where the furniture starts along each back wall, in tiles
	var a_line := tile_of(front + (left - front) * ROOM_FLOOR_DEPTH)
	var b_line := tile_of(front + (right - front) * ROOM_FLOOR_DEPTH)
	var i_wall := a_line.x
	var j_wall := b_line.y
	var start := Vector2(-.5, -.5)
	var e := Vector2(cell.size) - Vector2(.5, .5)
	if cell.get("handmade", false):
		# Only the walls and furniture belong to a freely placed room.
		start = tile_of(left + right - front)
		e = tile_of(front)
	var strips := [
		PackedVector2Array([start, Vector2(i_wall, start.y), Vector2(i_wall, e.y), Vector2(start.x, e.y)]),
		PackedVector2Array([start, Vector2(e.x, start.y), Vector2(e.x, j_wall), Vector2(start.x, j_wall)]),
	]
	var polys := []
	for s in strips:
		var poly := PackedVector2Array()
		for p in s:
			poly.append(tile_pos(p.x, p.y) - at)
		polys.append(poly)
	var file := art.path.get_file().get_basename()
	var body := _body(file.to_pascal_case() + str(n), at, art, root)
	body.get_node("Sprite").z_index = -1     # the room is the floor and back walls: draw it under people
	_add_solid_shapes(cell, body, polys, art.top_local(), at, file, info)
	info.cover += 1
	info["room_walls"] = Vector2(i_wall, j_wall)


# ["Block", i0, j0, i1, j1]: solid floor with nothing drawn - ground hidden behind a big piece
# of art (behind a building wall, under a platform) that nobody should walk into.
static func _block(cell: Dictionary, pr: Array, n: int, root: Node2D, info: Dictionary) -> void:
	var body := StaticBody2D.new()
	body.name = "Block%d" % n
	body.collision_mask = 0
	root.add_child(body)
	var poly := PackedVector2Array([tile_pos(pr[1], pr[2]), tile_pos(pr[3], pr[2]), tile_pos(pr[3], pr[4]), tile_pos(pr[1], pr[4])])
	for part in _clip_to_cell(cell, poly, Vector2.ZERO):
		var cp := CollisionPolygon2D.new()
		cp.name = _foot_name(body)
		cp.polygon = part
		body.add_child(cp)
		info.solids += 1


# ---------------------------------------------------------------- shared helpers

static func _body(name: String, at: Vector2, art: Art, root: Node2D) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = name
	body.position = at
	body.collision_mask = 0
	var s := art.sprite()
	s.name = "Sprite"
	body.add_child(s)
	City.structure(body, s, art.path.get_file().get_basename(), art.w * art.scale, art.flip)
	root.add_child(body)
	return body


# Footprints (local to the body) trimmed to the cell, and a bullet hitbox: the footprint raised
# up to the top of the art.
static func _add_solid_shapes(cell: Dictionary, body: StaticBody2D, polys: Array, top: float, at: Vector2,
		label: String, info: Dictionary, raise := true) -> void:
	var made := 0
	for poly in polys:
		_note_overhang(cell, poly, at, label, info)
		for part in _clip_to_cell(cell, poly, at):
			var cp := CollisionPolygon2D.new()
			cp.name = "Footprint" if made == 0 else "Footprint%d" % made
			cp.polygon = part
			body.add_child(cp)
			made += 1
			var hit := Area2D.new()
			hit.name = "Hitbox" if made == 1 else "Hitbox%d" % made
			hit.collision_layer = 2
			hit.collision_mask = 0
			hit.monitoring = false
			var shape := CollisionPolygon2D.new()
			shape.name = "Shape"
			var lift := maxf(_centroid(part).y - top, 20.0) if raise else 0.0
			var pts: PackedVector2Array = part.duplicate()
			for p in part:
				pts.append(p - Vector2(0, lift))
			var hull := Geometry2D.convex_hull(pts)
			shape.polygon = hull if raise else part
			hit.add_child(shape)
			body.add_child(hit)
	if made == 0:
		info.errors.append(label + " lies outside the cell")
	info.solids += made


## A footprint (local to 'at') trimmed to the cell's edges.
static func _clip_to_cell(cell: Dictionary, poly: PackedVector2Array, at: Vector2) -> Array:
	var world := PackedVector2Array()
	for p in poly:
		world.append(p + at)
	var out := []
	for part in Geometry2D.intersect_polygons(world, outline(cell.size)):
		if Geometry2D.is_polygon_clockwise(part) and part.size() >= 3 and absf(_area(part)) < 1.0:
			continue
		if absf(_area(part)) < 4.0:
			continue
		var local := PackedVector2Array()
		for p in part:
			local.append(p - at)
		out.append(local)
	return out


## How much of a footprint lies outside the cell (fraction of its area), noted for the tests.
static func _note_overhang(cell: Dictionary, poly: PackedVector2Array, at: Vector2, label: String, info: Dictionary) -> void:
	var world := PackedVector2Array()
	for p in poly:
		world.append(p + at)
	var total := absf(_area(world))
	if total < 1.0:
		return
	var inside := 0.0
	for part in Geometry2D.intersect_polygons(world, outline(cell.size)):
		inside += absf(_area(part))
	info.overhang.append([label, 1.0 - inside / total])


static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / maxf(poly.size(), 1)


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s / 2.0


## A piece of art placed the way the cell previews drew it: the centre of its footprint (a
## quarter of its width above its bottom edge) on the given point.
class Art:
	var path: String
	var tex: Texture2D
	var shape: Array
	var scale: float
	var flip: bool
	var w: float
	var h: float

	func _init(p: String, t: Texture2D, sh: Array, s: float, f: bool) -> void:
		path = p
		tex = t
		shape = sh
		scale = s
		flip = f
		w = sh[0]
		h = sh[1]

	func sprite() -> Sprite2D:
		var s := Sprite2D.new()
		s.texture = tex
		s.material = City.enamel()
		s.scale = Vector2(scale, scale)
		s.flip_h = flip
		s.offset = Vector2(0, -h * 0.5 + w * 0.25)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return s

	## Art pixel -> position relative to where the art is placed.
	func local(px: Vector2) -> Vector2:
		var x := w - px.x if flip else px.x
		return scale * Vector2(x - w * 0.5, px.y - h + w * 0.25)

	func frac(f: Vector2) -> Vector2:
		return Vector2(f.x * w, f.y * h)

	## The base on the floor: left, front, right and back corners (local), with a minimum depth
	## for thin pieces.
	func footprint() -> PackedVector2Array:
		var l := local(Vector2(shape[2], shape[3]))
		var fr := local(Vector2(shape[4], shape[5]))
		var r := local(Vector2(shape[6], shape[7]))
		if l.x > r.x:
			var t := l
			l = r
			r = t
		var depth := maxf(10.0, 0.08 * (r.x - l.x))
		if fr.x - l.x < depth:
			fr = Vector2(l.x + depth, l.y + depth / 2.0)
		if r.x - fr.x < depth:
			fr = Vector2(r.x - depth, r.y + depth / 2.0)
		var quad := PackedVector2Array([l, fr, r, l + r - fr])
		return quad

	## The footprint for a solid lump (bags, crates, blocks): the base corners when the art shows
	## them, otherwise (art cut off at its bottom edge, so the base looks like a thin line) a
	## diamond as wide as most of the art, centred where the art is placed.
	func lump_footprint() -> PackedVector2Array:
		# the columns that reach the floor: within a quarter of the art's height of its lowest point
		var prof: Array = shape[9]
		var n := prof.size()
		var low := _lowest()
		var k0 := -1
		var k1 := -1
		for k in n:
			if prof[k] >= 0 and prof[k] >= low - 0.25 * h:
				if k0 < 0:
					k0 = k
				k1 = k
		if k0 < 0:
			var hw := w * scale * 0.4
			return PackedVector2Array([Vector2(-hw, 0), Vector2(0, hw / 2.0), Vector2(hw, 0), Vector2(0, -hw / 2.0)])
		var l := local(Vector2(k0 * w / n, prof[k0]))
		var r2 := local(Vector2((k1 + 1) * w / n, prof[k1]))
		if l.x > r2.x:
			var t := l
			l = r2
			r2 = t
		if r2.x - l.x < 24.0:
			var mid := (l + r2) / 2.0
			l = mid - Vector2(12, 0)
			r2 = mid + Vector2(12, 0)
		# iso rectangle with those as its side corners: edges at the floor's 2:1 slopes
		var fx := clampf(r2.y - l.y + 0.5 * (l.x + r2.x), l.x + 6.0, r2.x - 6.0)
		var front := Vector2(fx, l.y + 0.5 * (fx - l.x))
		return PackedVector2Array([l, front, r2, l + r2 - front])

	func _lowest() -> float:
		var low := -1.0
		for b in shape[9]:
			low = maxf(low, b)
		return low

	static func _area(p: PackedVector2Array) -> float:
		var s := 0.0
		for i in p.size():
			s += p[i].cross(p[(i + 1) % p.size()])
		return s / 2.0

	## The two ends of the line a wall or fence stands on (art pixels): a straight line fitted
	## through the bottoms of its columns (the middle 80%, ignoring the worst 20% - end caps,
	## pipes, posts sticking out).
	func base_ends() -> Array:
		var prof: Array = shape[9]
		var n := prof.size()
		var xs := []
		var ys := []
		var first := -1.0
		var last := -1.0
		for k in n:
			var x := (k + 0.5) * w / n
			if prof[k] >= 0:
				if first < 0.0:
					first = x
				last = x
			if k >= int(n * 0.1) and k <= int(n * 0.9) and prof[k] >= 0:
				xs.append(x)
				ys.append(float(prof[k]))
		var ab := _fit(xs, ys)
		var res := []
		for i in xs.size():
			res.append([absf(ys[i] - (ab.x + ab.y * xs[i])), i])
		res.sort()
		var xs2 := []
		var ys2 := []
		for r in res.slice(0, int(res.size() * 0.8)):
			xs2.append(xs[r[1]])
			ys2.append(ys[r[1]])
		ab = _fit(xs2, ys2)
		var x0 := first - w * 0.5 / n
		var x1 := last + w * 0.5 / n
		return [Vector2(x0, ab.x + ab.y * x0), Vector2(x1, ab.x + ab.y * x1)]

	static func _fit(xs: Array, ys: Array) -> Vector2:
		var n := xs.size()
		var sx := 0.0
		var sy := 0.0
		var sxx := 0.0
		var sxy := 0.0
		for i in n:
			sx += xs[i]
			sy += ys[i]
			sxx += xs[i] * xs[i]
			sxy += xs[i] * ys[i]
		var b := (n * sxy - sx * sy) / maxf(1e-9, n * sxx - sx * sx)
		return Vector2((sy - b * sx) / maxf(n, 1), b)

	func top_local() -> float:
		return local(Vector2(0, shape[8])).y


## Footprint, Footprint2, Footprint3... (the pathfinding looks for names starting "Footprint").
static func _foot_name(parent: Node) -> String:
	var n := 0
	for c in parent.get_children():
		if String(c.name).begins_with("Footprint"):
			n += 1
	return "Footprint" if n == 0 else "Footprint%d" % (n + 1)


static func _flip_x(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(poly.size() - 1, -1, -1):
		out.append(Vector2(-poly[i].x, poly[i].y))
	return out
