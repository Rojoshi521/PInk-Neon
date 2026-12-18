extends RefCounted
## One catalogue for procedural districts, the workshop and the minimap.
const Elevation = preload("res://scripts/map/elevation.gd")
const NAMES := ["Sunburst","Night Watch","Sakura","Tollgate","Eclipse","Crossroads",
	"Fireflies","Switchback","Dance Floor","High Tide","Light Fins","Horizon",
	"Equalizer","Corner Pocket","Glasshouse","Step Sequence","Turntable","Skyrail",
	"Underpass","Relay Bridge"]
const SHEET = preload("res://art/props/pattern_lights.svg")
const DYE = preload("res://art/props/pattern_lights.gdshader")


static func sprite(key: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = SHEET
	s.region_enabled = true
	s.region_filter_clip_enabled = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.centered = false
	s.material = ShaderMaterial.new()
	s.material.shader = DYE
	frame(s, key)
	return s


static func frame(s: Sprite2D, key: String) -> void:
	var i := NAMES.find(key)
	var rect: Rect2
	var unit := 2.55
	if i >= 14:
		rect = Rect2((i-14)*144,1248,144,72)
		s.offset = -Vector2(72,46)
	elif i >= 10:
		rect = Rect2((i-10)%2*432,880+floori((i-10)/2.)*184,432,184)
		var origin := Vector2(-2.48,0) if i != 11 else Vector2(0,-2.48)
		if i == 13:
			origin = Vector2(-2.48,-2.48)
		s.offset = -Vector2(216,162) - Elevation.Grid.project(origin.x,origin.y)*(.73*35./Elevation.Grid.W)
		unit = Elevation.Grid.W / (35.*.73)
	else:
		if i == -1:
			i = 10 + ["Search","Drone","Horn","Cube","Flip"].find(key)
		rect = Rect2(i%4*216,floori(i/4.)*220,216,220)
		s.offset = -Vector2(108,180 if i<10 else 118)
		if i == 3:
			unit = Elevation.Grid.W / (35.*.9)
	s.region_rect = Rect2(rect.position*3.,rect.size*3.)
	s.offset *= 3.
	s.scale = Vector2.ONE * unit/3.


## Upgrade existing slots without changing fixture counts, shop bays or hand-made rooms.
static func furnish(cell: Dictionary, piece: Dictionary) -> Dictionary:
	if not cell.has("station_slot") or cell.get("handmade",false) or cell.has("boss"):
		return cell
	# The network puts its ground pair and optional landing light directly
	# before the station. District streets use the pair even on upper floors.
	var raised: bool = not cell.has("base_level") and cell.get("signature","0000")!="0000"
	var slot: int = cell.station_slot-(3 if raised else 2)
	if slot < 0 or cell.props[slot][0] not in ["Streetlamp","Betty","FloorLight"]:
		return cell
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([cell.id,piece.get("seed",0),piece.get("location","")])
	var out := cell.duplicate()
	out.props = cell.props.duplicate()
	var kind: String = NAMES[rng.randi_range(0,13)]
	var pos := Vector2(1.18,1.25)
	match kind:
		"Night Watch": pos = Vector2(1.52,1.55) if cell.levels[2]!=str(cell.get("base_level",0)) else Vector2(.45,4.45)
		"High Tide","Horizon": pos = Vector2(3,.1)
		"Light Fins","Equalizer": pos = Vector2(.1,3)
		"Corner Pocket": pos = Vector2(.15,.15)
		"Tollgate": pos = Vector2(3,.65)
		"Crossroads","Switchback": pos = Vector2(1.3,1.55)
	out.props[slot] = [kind,pos.x,pos.y,0,false,0]
	# Landings and stairs are generated in pairs, including district access.
	# Anchor surface lights to the actual pair instead of the old central roof.
	if raised:
		var style := rng.randi_range(14,19)
		var pair := rng.randi_range(0,slot/2-1)*2
		var site: Array = cell.props[pair+int(style==15)]
		out.props[slot+2] = [NAMES[style],site[1],site[2],0,false,0 if style==18 else 1]
	elif cell.has("access_rise") and rng.randf() < .4:
		var ramp: Array = cell.props[1]
		out.props[slot+1] = ["Step Sequence",ramp[1],ramp[2],0,false,1]
	return out
