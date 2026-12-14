extends RefCounted
## Project only the four corners of the top face. The bevels and curbs in
## the source illustrations would otherwise leave steps between tiles.
const Art = preload("res://scripts/map/city_art.gd")
const Grid = preload("res://scripts/map/cell_grid.gd")
const SHADER = preload("res://scripts/shaders/city_ground.gdshader")
const QUAD := [Vector2(0,-64.5), Vector2(129,0), Vector2(0,64.5), Vector2(-129,0)]
const SLAB := Color(.255,.268,.392)
const LANE := Color(.42,.47,.64)
const WET := Color(.285,.31,.49)
# Sheet, top, right, front, left, night tint (source pixels).
const TILES := {
	"paving": ["asphalt", 130,308, 235,387, 127,462, 22,386, SLAB],
	"squares": ["asphalt", 378,307, 485,385, 378,463, 272,385, SLAB],
	"plate": ["asphalt", 872,308, 979,384, 873,465, 768,385, SLAB],
	"manhole": ["asphalt", 1121,310, 1230,385, 1122,464, 1017,385, SLAB],
	"lane": ["asphalt", 150,101, 242,165, 118,249, 38,185, LANE],
	"dash": ["asphalt", 398,101, 486,165, 365,249, 281,185, LANE],
	"double": ["asphalt", 644,101, 731,165, 611,248, 527,185, LANE],
	"crack": ["asphalt", 892,101, 980,165, 858,249, 774,185, LANE],
	"arrow": ["markings", 154,63, 245,127, 127,211, 39,146, LANE],
	"zebra": ["markings", 154,273, 245,337, 127,420, 39,356, LANE],
	"hatched": ["markings", 642,273, 730,337, 612,420, 527,356, LANE],
	"junction": ["junctions", 733,741, 772,776, 734,810, 698,776, LANE],
	"tar": ["rooftops", 151,64, 242,127, 117,211, 32,147, LANE],
	"roof": ["rooftops", 399,65, 490,127, 367,211, 286,147, LANE],
	"vents": ["rooftops", 151,690, 240,751, 118,829, 33,770, SLAB],
	"stain": ["alleys", 126,284, 216,357, 119,426, 30,357, SLAB],
	"fracture": ["alleys", 349,94, 415,155, 321,234, 257,177, LANE],
	"oil": ["alleys", 138,1067, 207,1122, 108,1195, 40,1139, LANE],
	"marble": ["plaza", 379,307, 484,385, 379,463, 272,385, Color(.25,.28,.38)],
	"plaza": ["plaza", 624,307, 730,385, 624,463, 518,385, SLAB],
	"brass": ["plaza", 1121,307, 1229,385, 1121,463, 1015,385, SLAB],
	"platform": ["concourse", 136,207, 242,279, 133,349, 31,279, SLAB],
	"direction": ["concourse", 144,391, 250,462, 140,532, 40,462, Color(.38,.42,.56)],
	"freight": ["industrial", 394,70, 482,133, 366,217, 283,153, LANE],
	"metal": ["industrial", 396,1063, 484,1131, 366,1216, 282,1151, SLAB],
	"steel": ["industrial", 640,1061, 727,1128, 610,1211, 528,1150, SLAB],
	"grille": ["industrial", 1124,267, 1230,346, 1122,422, 1015,345, SLAB],
	"rain": ["rain", 130,308, 235,387, 127,462, 22,386, WET],
	"blue": ["rain", 378,307, 485,385, 378,463, 272,385, WET],
	"pink": ["rain", 624,307, 732,385, 624,463, 518,385, WET],
	"drain": ["rain", 624,971, 731,1057, 623,1134, 520,1055, WET],
	"pool": ["rain", 1122,972, 1230,1057, 1122,1136, 1014,1056, WET],
	"neon": ["rain", 147,101, 240,165, 120,249, 35,185, LANE],
	"split": ["rain", 892,101, 980,165, 858,248, 775,185, LANE],
	"grime": ["worn", 146,92, 242,155, 117,240, 34,179, LANE],
	"patch": ["worn", 399,93, 486,157, 367,240, 282,178, LANE],
}

const THEMES := {
	"alley": ["grime", "patch", "lane", "fracture", "crack", "oil", "neon", "grime"],
	"yard": ["steel", "metal", "steel", "metal", "steel", "grille"],
	"catwalk": ["metal", "metal", "tar", "tar", "roof", "grille"],
	"roof": ["tar", "roof", "roof", "tar", "roof", "vents"],
	"rooms": ["stain", "squares", "paving", "paving", "manhole"],
	"concrete": ["paving", "plaza", "marble", "plaza", "brass", "paving"],
	"landmarks": ["paving", "squares", "stain", "plate", "paving", "manhole"],
	"district": ["paving", "paving", "paving", "rain", "blue", "squares", "plate"],
}
const WATER := ["neon", "split", "pool", "neon"]
static var _material: ShaderMaterial


static func choose(cell: Dictionary, i: int, j: int, rng: RandomNumberGenerator) -> String:
	var special: String = cell.special.get(Vector2i(i, j), "")
	if special == "p":
		return WATER[rng.randi() % WATER.size()]
	if special == "x":
		return "zebra"
	if special != "":
		return special
	if cell.theme == "street":
		if i % 3 == 1:
			return "double" if cell.size.y >= 6 else "dash"
		return ["lane","lane","neon","crack","lane"][rng.randi() % 5]
	if cell.theme == "yard" and i == 1:
		return "freight" if j == 1 else "hatched"
	var choices: Array = THEMES[cell.theme]
	return choices[rng.randi() % choices.size()]


static func tile(key: String, at: Vector2, turns := 0) -> Polygon2D:
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	var data: Array = TILES[key]
	var s := Polygon2D.new()
	s.polygon = PackedVector2Array(QUAD)
	# Keep the shader's texture coordinates in the original art units.
	s.scale = Vector2.ONE * (Grid.W / 128.0)
	s.uv = PackedVector2Array([Vector2(data[1],data[2]), Vector2(data[3],data[4]),
		Vector2(data[5],data[6]), Vector2(data[7],data[8])])
	if turns:
		var uv := s.uv
		s.uv = uv.slice(4 - turns) + uv.slice(0, 4 - turns)
	s.position = at
	s.texture = Art.texture(data[0] + ".jpg")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.material = _material
	s.color = data[9]
	return s
