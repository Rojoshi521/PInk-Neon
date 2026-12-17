extends RefCounted
## Catalog of paintable surfaces, functional props and scenery. Templates use
## the same prop arrays as CellBuilder so a layout needs no conversion at run time.
const DB = preload("res://scripts/map/cell_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const City = CB.City
const Ground = CB.Ground
const Kit = CB.Kit
const Elevation = CB.Elevation

const Presets = preload("res://scripts/workshop/terrain_templates.gd")
const Stations = preload("res://scripts/run/station_db.gd")
const GROUPS := ["Essentials", Stations.GROUP, "Floors", Kit.GROUP] + Elevation.GROUPS + ["Working lights", "Buildings", "Street props",
	"Vehicles", "Decorative lights", "Structures", "Details", "Climbable", "Walls & fences",
	"Interiors", "Other terrain"]
const FAVORITES := ["floor:paving", "floor:lane", "floor:pink", "Streetlamp", "Betty", "HalfWall",
	"kit:stall", "kit:case", "kit:divider", "kit:cooler", "rise:ramp2", "rise:plaza2",
	"city:coupe", "city:dumpster", "city:vending", "detail:grass", "detail:petals", "detail:cone"]
const LIGHT_ART := {"Streetlamp":"lamp", "Betty":"beacon", "HalfWall":"jersey", "FloorLight":"strip",
	"LampOff":"lamp"}
const LABELS := {"Halo":"Halo lamp","Flood":"Floodlight","Twin":"Twin lamps","Pylon":"Neon pylon","Arc":"Arc lamp","Spot":"Spotlight","Betty":"Beacon", "HalfWall":"Light wall", "LampOff":"Broken lamp",
	"city:noodles":"Noodle shop", "city:striped":"Striped curb", "city:sakura":"Cherry tree",
	"city:lamp":"Lamp prop", "city:beacon":"Beacon prop", "city:strip":"Strip prop"}
var templates := {}
var categories := {}


func _init() -> void:
	for kind in Kit.PARTS:
		var key: String = Kit.PREFIX + kind
		categories[key] = Kit.GROUP
		templates[key] = [key,0.0,0.0,1,0]
	var raised := Elevation.catalog()
	for key in raised:
		categories[key] = raised[key]
		templates[key] = [key, 0.0, 0.0, 1.0, 0]
	for key in Ground.TILES:
		categories["floor:" + key] = "Floors"
	for key in CB.PROP_SCENES.keys() + CB.Patterns.NAMES:
		templates[key] = [key, 0.0, 0.0, 0, false]
		categories[key] = "Working lights" if key in CB.LIGHT_PROPS else "Street props"
	for key in City.Atlas.REGIONS:
		var station := Stations.kind("city:" + key)
		if not station.is_empty():
			templates["city:" + key] = Stations.prop(station, Vector2.ZERO)
			categories["city:" + key] = Stations.GROUP
			continue
		var sheet: String = City.Atlas.REGIONS[key][0].get_basename()
		var group := "Street props"
		var width := 150.0
		var anchor := .86
		match sheet:
			"services", "clubs", "factories", "transit", "offices", "civic", "storefronts", "kiosks", "flats", "garages":
				group = "Buildings"
				width = 442.0
				anchor = .83
			"cars":
				group = "Vehicles"
				width = 340.0
				anchor = .76
			"beacons", "floodlights", "lamps", "brackets", "strips", "posts":
				group = "Decorative lights"
				width = 91.0 if sheet in ["beacons", "brackets", "posts"] else 146.0
				anchor = .90
			"ladders", "pads", "escalators", "lifts", "ramps", "stairs":
				group = "Structures"
				width = 231.0
				anchor = .76
			"drums":
				width = 86.0
			"sakura":
				group = "Buildings" if key == "noodles" else "Street props"
		if key in ["grass", "petals", "cone", "drain", "strip", "pad"]:
			var w: float = {"grass":70,"petals":138,"cone":60}.get(key, 128)
			templates["detail:" + key] = ["detail:" + key, 0.0, 0.0, w, false]
			categories["detail:" + key] = "Details"
		else:
			var span := Vector2(.97, 1.47) if sheet == "cars" else Vector2.ONE * width / 285.0
			templates["city:" + key] = ["city:" + key, 0.0, 0.0, width, span, Vector2(.5,anchor)]
			categories["city:" + key] = group
	for key in Presets.ITEMS:
		var preset: Array = Presets.ITEMS[key]
		categories[key] = preset[0]
		templates[key] = preset[1].duplicate()


func items(group: String, query: String) -> Array:
	if query.is_empty() and group == "Essentials":
		return FAVORITES
	var out := []
	for key in categories:
		if query.is_empty():
			if categories[key] == group:
				out.append(key)
		elif (label(key) + " " + key + " " + categories[key] + " " + caption(key)).containsn(query):
			out.append(key)
	return out


static func label(key: String) -> String:
	if key.begins_with(Kit.PREFIX):
		return Kit.PARTS[key.trim_prefix(Kit.PREFIX)][0]
	if key.begins_with(Elevation.PREFIX):
		return Elevation.label(key)
	if key.begins_with(Stations.PREFIX):
		return Stations.info(Stations.kind(key))[0]
	if LABELS.has(key):
		return LABELS[key]
	var file := key.get_slice(":", 1).get_file() if key.contains(":") else key
	return file.trim_prefix("bldg_").trim_prefix("fences_").trim_prefix("trash_").capitalize()


static func caption(key: String) -> String:
	if key.begins_with(Elevation.PREFIX):
		return Elevation.caption(key)
	if key.begins_with(Stations.PREFIX):
		return Stations.info(Stations.kind(key))[1]
	return label(key)


static func thumbnail(key: String) -> Node2D:
	if key in CB.Patterns.NAMES:
		var lamp := CB.Patterns.sprite(key)
		lamp.offset = -lamp.region_rect.size*.5
		lamp.scale = Vector2.ONE*minf(100./lamp.region_rect.size.x,80./lamp.region_rect.size.y)
		return lamp
	if key.begins_with(Elevation.PREFIX) or key.begins_with(Kit.PREFIX):
		var holder := Node2D.new()
		var piece = Kit.new() if key.begins_with(Kit.PREFIX) else Elevation.new()
		piece.setup(key, 0)
		var rect: Rect2 = piece.get_rect()
		piece.position = -rect.get_center()
		holder.scale = Vector2.ONE * minf(100.0 / rect.size.x, 79.0 / rect.size.y)
		holder.add_child(piece)
		return holder
	if key.begins_with("floor:"):
		var t := Ground.tile(key.substr(6), Vector2.ZERO)
		t.scale = Vector2.ONE * .35
		t.self_modulate = Color(1.65, 1.65, 1.65)
		return t
	var art: String = LIGHT_ART.get(key, City.COVER.get(key, key.get_slice(":", 1)))
	if City.FIXTURES.has(key):
		art = City.FIXTURES[key][0]
	if key.begins_with("t:") or key.begins_with("p:"):
		art = City.model_key(key.substr(2).get_file())
		if not City.MODELS.has_meta(art) and not City.Atlas.REGIONS.has(art):
			art = ""
	var s: Sprite2D
	if art.is_empty():
		var folder := "res://art/tiles/" if key.begins_with("t:") else "res://art/props/"
		s = Sprite2D.new()
		s.material = City.enamel()
		s.texture = load(folder + key.substr(2) + ".png")
	else:
		s = City.sprite(art, 90, Vector2(.5,.5))
		s.offset = Vector2.ZERO
	var bounds := s.get_rect().size
	s.scale = Vector2.ONE * minf(90.0 / bounds.x, 75.0 / bounds.y)
	return s
