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
}
# Alternate storefronts on repeat visits.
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
# Sprite anchors, tile spans and sign bands are baked with the artwork.
const MODELS = preload("res://art/terrain/cell_art.res")
const ALIASES := {
	"trash_box_stack":"stack", "trash_can_and_bag":"bin", "trash_bag_pile":"scrap",
	"trash_big_bag":"cart", "trash_open_box":"open", "trash_box":"cardboard",
	"trash_crate":"crate", "trash_small_box":"small",
	"fences_bollard":"bollard", "fences_sawhorse":"rail_stop",
	"fences_jersey_red":"jersey", "fences_jersey_small":"striped",
	"fences_jersey_yellow":"rail_yellow", "fences_rail_concrete":"rail_stop",
	"fences_rail_stripe":"striped", "roof_terrain_19":"parapet",
	"roof_terrain_12":"generator", "roof_terrain_06":"glass_steps", "roof_terrain_11":"hut",
	"roof_details_ac_big":"condenser", "roof_details_ac_small":"compressor",
	"roof_details_box_vent":"blower", "roof_details_pipe_column":"column",
	"roof_details_shed_small":"cabinet", "roof_terrain_17":"bollard_tall",
	"roof_terrain_16":"tower", "roof_terrain_15":"platform", "roof_terrain_18":"scissor",
	"rooftop_06":"hatch", "rooftop_02":"garage", "rooftop_28":"dish",
	"rooftop_07":"solar", "rooftop_22":"antenna", "rooftop_27":"skylight",
	"terrain_12":"sakura", "terrain_10":"walls_05", "terrain_03":"landing",
	"terrain_02":"escalator", "terrain_04":"service_ramp", "terrain_05":"crate",
	"terrain_07":"deck", "terrain_11":"jersey", "terrain_13":"striped",
	"walkway_08":"lamp_pair", "walkway_01":"deck", "walkway_09":"bollard_tall",
	"walkway_06":"scissor", "walkway_02":"bridge", "walkway_03":"corner_walk",
	"walkway_05":"gantry", "walkway_10":"walk", "walkway_11":"junction",
	"ramp":"access_ramp",
}
const COVER := {"Dumpster":"dumpster","Barrel":"drum","Barrier":"jersey","ElectricalBox":"cabinet","Boxes":"boxes"}

const BARRELS := ["drum", "chemical", "fuel", "fire", "frost", "toxic"]
const BARREL_LIGHT := {
	"chemical": Color(1,.035,.33,.22), "fuel": Color(.02,.95,1,.34),
	"frost": Color(.05,.53,1,.38), "toxic": Color(.54,.9,.02,.22),
}


static func _barrel_light(body: Node2D, key: String, width: float) -> void:
	if BARREL_LIGHT.has(key):
		pool(body, Vector2(0,width*.16), Vector2(1.8,.9)*width, BARREL_LIGHT[key])


static func model_key(file: String) -> String:
	return ALIASES.get(file,file.trim_prefix("roof_details_"))


static func model(s: Sprite2D, key: String, width: float) -> void:
	var entry: Dictionary = MODELS.get_meta(key)
	s.texture = entry.texture
	s.material = null
	s.region_enabled = false
	s.centered = true
	s.scale = Vector2.ONE * (width/entry.span)
	s.offset = s.texture.get_size()*.5-entry.anchor
	if s.flip_h:
		s.offset.x *= -1
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.set_meta("model",key)
	if s.flip_h and entry.has("sign"):
		var mat := ShaderMaterial.new()
		mat.shader = PROP
		mat.set_shader_parameter("paper",false)
		mat.set_shader_parameter("enamel",false)
		mat.set_shader_parameter("mirrored_sign",true)
		mat.set_shader_parameter("sign_band",entry.sign)
		s.material = mat


static func base_size(key: String, width: float, flipped: bool) -> Vector2:
	var span: Vector2 = MODELS.get_meta(key).base*width
	return Vector2(span.y,span.x) if flipped else span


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
	if not fixture and MODELS.has_meta(key):
		model(s,key,width)
		return
	atlas_skin(s, key, width, anchor, height, fixture)


static func atlas_skin(s: Sprite2D, key: String, width: float, anchor: Vector2,
		height := 0.0, fixture := false) -> void:
	var entry: Array = Atlas.REGIONS[key]
	var rect: Rect2 = entry[1]
	var paper: bool = entry[0].ends_with(".jpg")
	s.texture = texture(entry[0])
	s.centered = true
	s.region_enabled = true
	s.region_rect = rect
	s.region_filter_clip_enabled = true
	s.scale = Vector2(width / rect.size.x, height / rect.size.y if height > 0 else width / rect.size.x)
	# Align the projected center of the deck, including older saved cells.
	if key.begins_with("station_"):
		anchor.y = 1.0 - 132.0 / rect.size.y
	s.offset = (Vector2(0.5, 0.5) - anchor) * rect.size
	if s.flip_h:
		s.offset.x *= -1
	if paper or fixture:
		if _paper == null:
			_paper = ShaderMaterial.new()
			_paper.shader = PROP
		s.material = _paper
		var cutout: int = {"roadlamp":1,"lamp":1,"strip":2,"striped":3}.get(key,0)
		if fixture or cutout != 0 or SIGNS.has(key):
			s.material = _paper.duplicate()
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
		s.material = null if key.begins_with("station_") else enamel()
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
			if cell_id == "alley/barrel_fire":
				drum = "fire"
			skin(s, drum, 76)
			_barrel_light(node, drum, 76)
		"Barrier":
			skin(s, "jersey", 195, Vector2(.5,.65), 165)
		"ElectricalBox":
			skin(s, "cabinet", 183, Vector2(.5,.87), 222)
		"Dumpster":
			skin(s, "bin" if cell_id == "alley/dumpster_row" else "dumpster", 197, Vector2(.5,.84), 181)
		"Boxes":
			var box: String = {"yard/crate_stack":"stack", "yard/pallet_lane":"pallets",
				"yard/container_row":"cage", "yard/dock_front":"cargo"}.get(cell_id, "boxes")
			skin(s, box, 213, Vector2(.5,.83), 180)


static func structure(body: Node2D, s: Sprite2D, file: String, width: float) -> void:
	var key := model_key(file)
	if file=="fences_bollard":
		width *= .36
	if MODELS.has_meta(key):
		model(s,key,width)
		if file.begins_with("room_"):
			pool(body,Vector2(0,21),Vector2(width,210),Color(.76,.13,.55,.22))
		else:
			shadow(body,width)
	elif key=="sakura" or key=="lamp_pair":
		skin(s,key,width,Vector2(.5,.86 if key=="sakura" else .92))
		shadow(body,width)
	else:
		s.self_modulate = Color(.73,.77,1)
		if file.begins_with("bldg_"):
			pool(body, Vector2(-142,117), Vector2(560,218), Color(1,.045,.37,.26))
			pool(body, Vector2(112,65), Vector2(451,188), Color(.025,.51,1,.24))


static func scatter(parent: Node2D, key: String, pos: Vector2, width: float, flip := false) -> void:
	var s := Sprite2D.new()
	s.name = "Detail"
	s.position = pos
	s.flip_h = flip
	skin(s, key, width)
	parent.add_child(s)


static func dress(body: Node2D, decals: Node2D, key: String, width: float) -> void:
	if BARRELS.has(key):
		_barrel_light(body, key, width)
		return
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
static func _strip(node: Node2D, key: String, width: float) -> void:
	var slices: Array = node._art_sprites()
	var entry: Dictionary = MODELS.get_meta(key)
	var mat := ShaderMaterial.new()
	mat.shader = PROP
	mat.set_shader_parameter("paper", false)
	mat.set_shader_parameter("strip_light", true)
	var part: float = float(entry.texture.get_width()) / slices.size()
	for k in slices.size():
		var s: Sprite2D = slices[k]
		s.texture = entry.texture
		s.material = mat
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.region_rect = Rect2(k * part, 0, part, s.texture.get_height())
		s.flip_h = false
		s.scale = Vector2.ONE * (width / entry.span)
		s.offset = s.region_rect.position - entry.anchor - s.position / s.scale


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
			_strip(node, "jersey", 306)
			node.beam_strength *= .58
		"FloorLight":
			_strip(node, "strip", 254)
		"Betty":
			skin(s, "beacon", 87, Vector2(.5,.92), 216, true)
			node.get_node("HeadGlow").hide()
		"Streetlamp", "LampOff":
			var arch := cell_id in ["street/avenue","street/neon_row","street/bus_stop"]
			skin(s, "roadlamp" if arch else "lamp", 175, Vector2(.25,.95), 444, true)
	node.atlas_light = true


# The sprite includes its plinth. Only the reflected light sits below it.
static func station_base(body: Node2D, key: String) -> void:
	var accent := Color("53eee9")
	if key in ["station_beacon","station_vault","station_bounty"]:
		accent = Color("ff599f")
	elif key in ["station_slots","station_fence","station_microchips","station_exchange"]:
		accent = Color("ffb347")
	pool(body, Vector2(0,12), Vector2(360,136), Color(accent,.24))
