extends RefCounted
## Shared visuals for live cells, card previews and the walk-around scene.
const Atlas = preload("res://scripts/map/terrain_atlas.gd")
const PROP = preload("res://scripts/shaders/city_prop.gdshader")
const ROOT := "res://art/terrain/"
# Lettering inside each atlas region, measured on a 400 x 400 grid.
# Each band stores left, right, center Y and half-height. Slopes follow
# the sign's perspective so the frame and icons can turn with the building.
const SIGNS := {
	"phone": [Vector4(216, 349, 100, 15), -.19],
	"holo": [Vector4(140, 249, 111, 15), .01],
	"terminal": [Vector4(76, 258, 101, 13), .17],
	"cash": [Vector4(74, 172, 96, 16), .08],
	"tickets": [Vector4(208, 378, 105, 13), -.13],
	"diner": [Vector4(103, 218, 161, 22), .13],
	"ramen": [Vector4(118, 235, 163, 35), .13],
	"arcade": [Vector4(92, 226, 165, 22), .13],
	"boutique": [Vector4(75, 228, 164, 24), .11],
	"electronics": [Vector4(107, 275, 171, 27), .12],
	"market": [Vector4(84, 257, 158, 28), .13, Vector4(278, 312, 214, 22), -.17],
	"station_microchips": [Vector4(166, 338, 75, 18), -.09],
	"station_generator": [Vector4(170, 323, 99, 18), -.12],
	"station_tuner": [Vector4(166, 319, 87, 18), -.13],
	"station_bounty": [Vector4(156, 345, 84, 18), -.09],
	"station_fence": [Vector4(163, 304, 97, 18), -.13, Vector4(333, 374, 170, 50), -.13],
}
# Same footprint and silhouette, alternate storefronts on repeat visits.
const VARIANTS := {
	"city:hq": ["hq", "office", "museum"],
	"city:diner": ["diner", "diner", "corner", "grocery"],
	"city:ramen": ["ramen", "ramen", "kiosk"],
	"city:factory": ["factory", "plant", "freezer", "salvage"],
	"city:workshop": ["workshop", "repair"],
	"city:flats": ["flats", "corner_flats"],
	"city:club": ["club", "bar", "hotel"],
	"city:truck": ["truck", "buggy"],
}
# Keep the builder's measured footprints, climb zones and bullet hitboxes.
# Each replacement spans the width of its original base. The second value
# locates ground level, the third sets the height as a fraction of width.
const RESKINS := {
	"walls_01":["lift",.78,1.23], "walls_02":["glass",.78,1.29],
	"walls_03":["grate",.78,1.22], "walls_04":["damaged",.78,1.29],
	"walls_07":["broken",.78,1.1], "walls_08":["glass",.78,1.20],
	"walls_09":["lift",.78,1.2], "walls_10":["grate",.78,1.21],
	"walls_16":["ladder",.74,1.08],
	"trash_box_stack":["stack",.84,1.0], "trash_can_and_bag":["bin",.84,1.0],
	"trash_bag_pile":["scrap",.8,.68], "trash_big_bag":["cart",.84,1.17],
	"fences_bollard":["bollard",.88,2.25,.36],
	"fences_jersey_red":["jersey",.64,.82], "fences_jersey_small":["striped",.57,.65],
	"fences_jersey_yellow":["striped",.57,.65], "fences_sawhorse":["striped",.57,.74],
	"fences_rail_stripe":["jersey",.64,.85], "fences_rail_concrete":["jersey",.64,.85],
	"roof_terrain_12":["generator",.78,.88], "roof_terrain_06":["glass_steps",.76,.97],
	"roof_terrain_11":["hut",.8,.91], "roof_details_ac_big":["generator",.8,.86],
	"roof_details_ac_small":["motor",.8,1.0], "roof_details_duct":["motor",.8,.74],
	"rooftop_06":["hatch",.77,.83], "rooftop_02":["garage",.81,.85],
	"rooftop_28":["dish",.8,.97], "roof_details_shed_small":["cabinet",.84,1.07],
	"roof_terrain_17":["pylon",.9,2.23], "roof_terrain_18":["scissor",.78,1.15],
	"terrain_12":["sakura",.86,1.1,1.45], "terrain_03":["landing",.74,.85],
	"terrain_02":["escalator",.73,1.15], "terrain_04":["service_ramp",.68,.67],
	"terrain_05":["crate",.78,.81], "terrain_07":["deck",.74,.83],
	"terrain_11":["jersey",.66,.7], "terrain_13":["striped",.56,.58],
	"walkway_08":["lamp_pair",.92,1.69,1.16], "walkway_01":["deck",.77,1.0],
	"walkway_09":["pylon",.9,3.2], "walkway_06":["scissor",.78,.95],
}
static var _textures := {}
static var _enamel: ShaderMaterial
static var _paper: ShaderMaterial
static var _falloff: GradientTexture2D
static var _add: CanvasItemMaterial

static func enamel() -> ShaderMaterial:
	if not _enamel:
		_enamel = ShaderMaterial.new()
		_enamel.shader = PROP
		_enamel.set_shader_parameter("paper",false)
	return _enamel


static func texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(ROOT + file)
	return _textures[file]


## The anchor is the point where the object's base rests on the ground.
static func skin(s: Sprite2D, key: String, width: float, anchor := Vector2(0.5, 0.84),
		height := 0.0, fixture := false) -> void:
	if key == "station_exchange":
		key = "station_microchips"
		s.self_modulate = Color(2.1,1.5,.22)
	var entry: Array = Atlas.REGIONS[key]
	var rect: Rect2 = entry[1]
	var paper: bool = entry[0].ends_with(".jpg")
	s.texture = texture(entry[0])
	s.centered = true
	s.region_enabled = true
	s.region_rect = rect
	s.region_filter_clip_enabled = true
	s.scale = Vector2(width / rect.size.x, height / rect.size.y if height > 0 else width / rect.size.x)
	s.offset = (Vector2(0.5, 0.5) - anchor) * rect.size
	if s.flip_h:
		s.offset.x *= -1
	if paper or fixture:
		if _paper == null:
			_paper = ShaderMaterial.new()
			_paper.shader = PROP
		s.material = _paper
		var cutout: int = {"roadlamp":1,"lamp":1,"strip":2,"striped":3}.get(key,0)
		if fixture or cutout != 0 or SIGNS.has(key) or key.begins_with("station_"):
			s.material = _paper.duplicate()
			s.material.set_shader_parameter("station",key.begins_with("station_"))
			s.material.set_shader_parameter("cutout", cutout)
			s.material.set_shader_parameter("fixture", fixture)
			s.material.set_shader_parameter("paper", paper)
		if SIGNS.has(key):
			var bands: Array = SIGNS[key]
			s.material.set_shader_parameter("mirrored_sign", s.flip_h)
			s.material.set_shader_parameter("sign_region", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
			s.material.set_shader_parameter("sign_band", bands[0])
			s.material.set_shader_parameter("sign_slope", bands[1])
			if bands.size() > 2:
				s.material.set_shader_parameter("side_band", bands[2])
				s.material.set_shader_parameter("side_slope", bands[3])
	if not paper and not fixture:
		s.material = enamel()
		if key.begins_with("station_"):
			s.material = s.material.duplicate()
			s.material.set_shader_parameter("station",true)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if paper else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func sprite(key: String, width: float, anchor := Vector2(0.5, 0.84)) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "Sprite"
	skin(s, key, width, anchor)
	return s


## Contact shadows and local pools of shop light. These never register as
## gameplay lights (which change colour, can break and apply status effects).
static func pool(parent: Node2D, at: Vector2, size: Vector2, colour: Color, glow := true) -> void:
	if not _falloff:
		_falloff = GradientTexture2D.new()
		_falloff.width = 128
		_falloff.height = 128
		_falloff.fill = GradientTexture2D.FILL_RADIAL
		_falloff.fill_from = Vector2(.5, .5)
		_falloff.fill_to = Vector2(1, .5)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, .28, .6, 1])
		g.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.71), Color(1,1,1,.2), Color(1,1,1,0)])
		_falloff.gradient = g
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var s := Sprite2D.new()
	s.name = "Glow" if glow else "Contact"
	s.texture = _falloff
	s.scale = size / 128.0
	s.position = at
	s.modulate = colour
	s.z_index = -8 if glow else -9
	if glow:
		s.material = _add
	parent.add_child(s)


static func shadow(parent: Node2D, width: float) -> void:
	pool(parent, Vector2(0, 4), Vector2(width * 1.55, width * .67), Color(.006,.004,.04,.92), false)


static func cover(node: Node2D, kind: String, cell_id: String) -> void:
	var s: Sprite2D = node.get_node("Sprite")
	match kind:
		"Barrel":
			var drum: String = ["drum","chemical","fuel","toxic"][absi(hash(cell_id)) % 4]
			skin(s, "fire" if cell_id == "alley/barrel_fire" else drum, 76, Vector2(.5,.88), 115)
		"Barrier":
			s.flip_h = true
			skin(s, "jersey", 195, Vector2(.5,.65), 165)
		"ElectricalBox":
			skin(s, "cabinet", 183, Vector2(.5,.87), 222)
		"Dumpster":
			skin(s, "bin" if cell_id == "alley/dumpster_row" else "dumpster", 197, Vector2(.5,.84), 181)
		"Boxes":
			var box: String = {"yard/crate_stack":"stack", "yard/pallet_lane":"pallets",
				"yard/container_row":"cage", "yard/dock_front":"cargo"}.get(cell_id, "boxes")
			skin(s, box, 213, Vector2(.5,.83), 180)


static func structure(body: Node2D, s: Sprite2D, file: String, width: float, flip: bool) -> void:
	if RESKINS.has(file):
		var spec: Array = RESKINS[file]
		if spec.size() > 3:
			width *= spec[3]
		s.flip_h = not flip if spec[0] == "jersey" else flip
		skin(s, spec[0], width, Vector2(.5,spec[1]), width * spec[2])
		shadow(body, width)
		if file == "terrain_12":
			pool(body, Vector2(0,35), Vector2(248,115), Color(.02,.51,1,.25))
		return
	# Preserve the exact silhouettes of interactive stairs, room cutaways
	# and bridges. Add architectural lighting without blocking their routes.
	s.self_modulate = Color(.73,.77,1)
	if file.begins_with("room_"):
		pool(body, Vector2(0,21), Vector2(width,210), Color(.76,.13,.55,.22))
		var warm := file in ["room_kitchen", "room_living", "room_bar"]
		var lamp := sprite("bracket" if warm else "bracket_blue", 32)
		lamp.position = Vector2(-width * .36,-width * .37)
		body.add_child(lamp)
		pool(body, lamp.position, Vector2(140,132), Color(1,.07,.44,.34) if warm else Color(0,.54,1,.34))
	elif file.begins_with("bldg_"):
		pool(body, Vector2(-142,117), Vector2(560,218), Color(1,.045,.37,.26))
		pool(body, Vector2(112,65), Vector2(451,188), Color(.025,.51,1,.24))
	elif file.begins_with("fences_"):
		s.self_modulate = Color(.71,.66,.91)
	elif file.begins_with("walkway_"):
		pool(body, Vector2(0,22), Vector2(width,182), Color(.03,.55,.95,.22))


static func scatter(parent: Node2D, key: String, pos: Vector2, width: float, flip := false) -> void:
	var s := sprite(key, width)
	s.name = "Detail"
	s.position = pos
	s.flip_h = flip
	parent.add_child(s)


static func dress(body: Node2D, decals: Node2D, key: String, width: float) -> void:
	var at := body.position
	match key:
		"noodles":
			pool(body, Vector2(-62,99), Vector2(376,213), Color(1,.04,.48,.39))
			pool(body, Vector2(90,65), Vector2(294,183), Color(1,.34,.04,.46))
			pool(body, Vector2(181,6), Vector2(225,137), Color(0,.51,1,.32))
			scatter(decals, "grass", at + Vector2(9,99), 64)
			scatter(decals, "grass", at + Vector2(211,-4), 84, true)
		"sakura":
			pool(body, Vector2(0,18), Vector2(width * 1.28,180), Color(.02,.59,1,.26))
			pool(body, Vector2(-width * .09,-width * .68), Vector2(width * 1.58,width * 1.31), Color(1,.07,.48,.29))
			scatter(decals, "petals", at + Vector2(-74,96), 141)
			scatter(decals, "petals", at + Vector2(-145,43), 92, true)
			scatter(decals, "grass", at + Vector2(108,11), 59)
		"billboard":
			pool(body, Vector2(-47,4), Vector2(384,199), Color(.04,.32,1,.32))
			pool(body, Vector2(2,-145), Vector2(354,224), Color(.13,.37,1,.25))
			scatter(decals, "grass", at + Vector2(-110,66), 81)
			scatter(decals, "grass", at + Vector2(39,9), 90, true)
		"coupe", "truck", "van", "patrol", "buggy", "tow":
			pool(body, Vector2(-.24 * width,48), Vector2(240,116), Color(1,.14,.53,.24) if key in ["coupe","patrol"] else Color(1,.33,.05,.25))
		_:
			pool(body, Vector2(-width * .17,width * .14), Vector2(width * .9,width * .47), Color(1,.22,.17,.31))
			pool(body, Vector2(width * .23,width * .1), Vector2(width * .7,width * .37), Color(.08,.44,1,.32))


## Long light fixtures are split into independently y-sorted sections.
## Keep their sorting origins and use the same material for all sections.
static func _strip(node: Node2D, key: String, width: float, height: float, flip: bool) -> void:
	var slices: Array = node._art_sprites()
	var src := Sprite2D.new()
	skin(src, key, width, Vector2(.5,.68), height, true)
	var rect := src.region_rect
	var part := rect.size.x / slices.size()
	for k in slices.size():
		var s: Sprite2D = slices[k]
		var col := slices.size() - k - 1 if flip else k
		s.texture = src.texture
		s.material = src.material
		s.texture_filter = src.texture_filter
		s.region_rect = Rect2(rect.position + Vector2(col * part,0),Vector2(part,rect.size.y))
		s.flip_h = flip
		s.scale = src.scale
		s.offset = Vector2(-width * .5 + k * width / slices.size() - s.position.x,
			-height * (.64 if flip else .5) - s.position.y) / s.scale
	src.free()


# Atlas key, width, height, pool size. Use the same color controller,
# beam and breakable behavior as other working lights.
const FIXTURES := {
	"Halo":["halo",104,239,1.7], "Flood":["worklight",112,159,2.0],
	"Twin":["lamp_pair",117,166,1.65], "Pylon":["pylon",65,203,1.2],
	"Arc":["arch",120,236,1.9], "Spot":["spotlight",95,136,1.45]
}


static func fixture(node: Node2D, kind: String, cell_id: String) -> void:
	var s: Sprite2D = node.get_node("Sprite")
	if FIXTURES.has(kind):
		var spec: Array = FIXTURES[kind]
		skin(s,spec[0],spec[1],Vector2(.5,.91),spec[2],true)
		node.get_node("HeadGlow").hide()
		node.down_path = ""
		node.get_node("Light").texture_scale = spec[3]
		node.get_node("Beam").scale *= spec[3]
		node.get_node("Beam").position.y *= spec[3]
		node.get_node("Shadow").scale *= .6
		node.get_node("Footprint").polygon = PackedVector2Array([Vector2(0,-13),Vector2(26,0),Vector2(0,13),Vector2(-26,0)])
	match kind:
		"HalfWall":
			_strip(node, "jersey", 306, 261, true)
			node.beam_strength *= .58
		"FloorLight":
			_strip(node, "strip", 254, 158, false)
		"Betty":
			skin(s, "beacon", 87, Vector2(.5,.92), 216, true)
			node.get_node("HeadGlow").hide()
		"Streetlamp", "LampOff":
			var arch := cell_id in ["street/avenue","street/neon_row","street/bus_stop"]
			skin(s, "roadlamp" if arch else "lamp", 175, Vector2(.25,.95), 444, true)
	node.atlas_light = true


# A riveted service plinth follows the same projected corners as the machine.
static func station_base(body: Node2D, foot: PackedVector2Array, key: String) -> void:
	var accent := Color("53eee9")
	if key in ["station_beacon","station_vault","station_bounty"]:
		accent = Color("ff599f")
	elif key in ["station_slots","station_fence","station_microchips"]:
		accent = Color("ffb347")
	pool(body, Vector2(0,12), Vector2(360,136), Color(accent,.24))
	var plate := Node2D.new()
	plate.name = "ServiceBase"
	plate.show_behind_parent = true
	body.add_child(plate)
	body.move_child(plate,0)
	plate.draw.connect(func():
		var rim := PackedVector2Array()
		for p in foot:
			rim.append(p * 1.09 + Vector2(0,4))
		plate.draw_colored_polygon(rim,Color("485979"))
		for i in [1,2,3]:
			var a := rim[i]
			var b := rim[(i+1)%4]
			var down := Vector2(0,12)
			plate.draw_colored_polygon([a,b,b+down,a+down],Color("25334e" if i == 2 else "14192e"))
			plate.draw_polyline([a,b,b+down,a+down,a],Color("090f21"),3,true)
			plate.draw_line(a,b,Color("859cc0"),2,true)
			for t in [.12,.72]:
				plate.draw_line(a.lerp(b,t)+down*.5,a.lerp(b,t+.16)+down*.5,accent,4,true)
			plate.draw_circle(a+down*.5,2,Color("b2bdcd"))
	)
