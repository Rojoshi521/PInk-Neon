extends RefCounted
## Catalog of paintable surfaces, functional props and scenery. Templates use
## the same prop arrays as CellBuilder so a layout needs no conversion at run time.
const DB = preload("res://scripts/map/cell_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const City = CB.City
const Ground = CB.Ground

const Stations = preload("res://scripts/run/station_db.gd")
const GROUPS := ["Essentials", Stations.GROUP, "Floors", "Working lights", "Buildings", "Street props",
	"Vehicles", "Decorative lights", "Structures", "Details", "Climbable", "Walls & fences",
	"Interiors", "Other terrain"]
const FAVORITES := ["floor:paving", "floor:lane", "floor:pink", "Streetlamp", "Betty", "HalfWall",
	"city:noodles", "city:sakura", "city:billboard", "city:arcade", "city:ramen", "city:kiosk",
	"city:coupe", "city:dumpster", "city:vending", "detail:grass", "detail:petals", "detail:cone"]
const LIGHT_ART := {"Streetlamp":"lamp", "Betty":"beacon", "HalfWall":"jersey", "FloorLight":"strip",
	"LampOff":"lamp", "Dumpster":"dumpster", "Barrel":"drum", "Boxes":"boxes",
	"ElectricalBox":"cabinet", "Barrier":"jersey"}
const LABELS := {"Betty":"Beacon", "HalfWall":"Light wall", "LampOff":"Broken lamp",
	"city:noodles":"Noodle shop", "city:striped":"Striped curb", "city:sakura":"Cherry tree",
	"city:lamp":"Lamp prop", "city:beacon":"Beacon prop", "city:strip":"Strip prop"}
var templates := {}
var categories := {}


func _init() -> void:
	for key in Ground.TILES:
		categories["floor:" + key] = "Floors"
	for key in CB.PROP_SCENES:
		templates[key] = [key, 0.0, 0.0, 0, false]
		categories[key] = "Working lights" if key in CB.LIGHT_PROPS else "Street props"
	for key in City.Atlas.REGIONS:
		var station := Stations.kind("city:" + key)
		if not station.is_empty():
			var data: Array = Stations.ITEMS[station]
			templates["city:" + key] = ["city:" + key, 0.0, 0.0, data[2], data[3], Vector2(.5,.86)]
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
	# Prefer the tuned sizes from the original layouts. Keep working stairs,
	# walls and rooms available separately from the decorative atlas versions.
	for cell in DB.all_cells():
		if cell.get("handmade", false):
			continue
		for pr in cell.props_full:
			var what: String = pr[0]
			if what.begins_with("city:"):
				templates[what] = pr.duplicate()
			elif what.begins_with("p:") or what.begins_with("t:"):
				var file := what.substr(2).get_file()
				if file in CB.FLAT or templates.has(what):
					continue
				templates[what] = [what, 0.0, 0.0, pr[3], false]
				var group := "Other terrain"
				if CB.CLIMBS.has(file) or CB.BUILDINGS.has(file):
					group = "Climbable"
				elif file.begins_with("room_"):
					group = "Interiors"
				elif CB._is_line(file) or file.begins_with("fences_"):
					group = "Walls & fences"
				categories[what] = group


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
	if key.begins_with(Stations.PREFIX):
		return Stations.ITEMS[Stations.kind(key)][0]
	if LABELS.has(key):
		return LABELS[key]
	var file := key.get_slice(":", 1).get_file() if key.contains(":") else key
	return file.trim_prefix("bldg_").trim_prefix("fences_").trim_prefix("trash_").capitalize()


static func caption(key: String) -> String:
	if key.begins_with(Stations.PREFIX):
		return Stations.ITEMS[Stations.kind(key)][1]
	return label(key)


static func thumbnail(key: String) -> Node2D:
	if key.begins_with("floor:"):
		var t := Ground.tile(key.substr(6), Vector2.ZERO)
		t.scale = Vector2.ONE * .35
		t.self_modulate = Color(1.65, 1.65, 1.65)
		return t
	var art: String = LIGHT_ART.get(key, key.get_slice(":", 1))
	if key.begins_with("t:") or key.begins_with("p:"):
		art = City.RESKINS.get(key.substr(2).get_file(), [""])[0]
	var s: Sprite2D
	if art.is_empty():
		var folder := "res://art/tiles/" if key.begins_with("t:") else "res://art/props/"
		s = Sprite2D.new()
		s.texture = load(folder + key.substr(2) + ".png")
	else:
		s = City.sprite(art, 90, Vector2(.5,.5))
	var bounds := s.get_rect().size
	s.scale = Vector2.ONE * minf(90.0 / bounds.x, 75.0 / bounds.y)
	return s
