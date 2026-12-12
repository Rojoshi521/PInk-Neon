extends Control
## UI illustration shared by selection cards and station buttons.
## The two sets have separate indices because a chip and an augment can
## share an ID. Sheet order is fixed, independent of the gameplay tables.
const Symbols = preload("res://scripts/run/chip_symbols.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const SURFACES := ["pink", "red", "orange", "purple", "blue", "green", "corrupted"]
# Sheet index and the bounds of each silhouette, in source pixels. Keep the
# padding small so narrow items also fill their thumbnail on the long axis.
const AUGMENTS := {
	"blackout": [0, Rect2(22, 14, 300, 314)],
	"refraction": [0, Rect2(334, 45, 300, 265)],
	"spectral_pulse": [0, Rect2(653, 15, 307, 309)],
	"chromatic_override": [0, Rect2(988, 15, 274, 306)],
	"false_reality": [0, Rect2(1290, 46, 321, 272)],
	"cellular_repair": [0, Rect2(23, 368, 282, 253)],
	"life_drain": [0, Rect2(320, 346, 316, 273)],
	"adrenal_surge": [0, Rect2(666, 333, 281, 300)],
	"contagion": [0, Rect2(957, 343, 315, 296)],
	"mutation": [0, Rect2(1297, 332, 310, 293)],
	"hardlight_dome": [0, Rect2(2, 650, 316, 299)],
	"repulsion": [0, Rect2(330, 652, 314, 294)],
	"mirror_field": [0, Rect2(660, 644, 287, 311)],
	"shield_surge": [0, Rect2(972, 644, 304, 312)],
	"singularity": [0, Rect2(1285, 649, 328, 302)],
	"time_fracture": [1, Rect2(15, 14, 291, 300)],
	"neural_echo": [1, Rect2(321, 21, 330, 297)],
	"reboot_aug": [1, Rect2(665, 8, 291, 309)],
	"neural_hijack": [1, Rect2(988, 1, 306, 333)],
	"deja_vu": [1, Rect2(1296, 33, 316, 274)],
	"phase_dash": [1, Rect2(5, 348, 314, 279)],
	"blink": [1, Rect2(342, 321, 271, 319)],
	"kinetic_slam": [1, Rect2(625, 323, 330, 321)],
	"afterimage_aug": [1, Rect2(968, 369, 325, 254)],
	"velocity": [1, Rect2(1293, 333, 319, 296)],
	"rupture": [1, Rect2(4, 651, 316, 302)],
	"bullet_storm": [1, Rect2(335, 660, 290, 280)],
	"deathmark": [1, Rect2(645, 644, 316, 314)],
	"ricochet_array": [1, Rect2(968, 654, 322, 290)],
	"execution": [1, Rect2(1314, 664, 289, 289)],
}
const EQUIPMENT := {
	"sentry_turret": [0, Rect2(27, 16, 282, 298)],
	"seeker_drone": [0, Rect2(328, 21, 317, 308)],
	"cluster_grenade": [0, Rect2(653, 20, 294, 289)],
	"rail_cannon": [0, Rect2(971, 32, 323, 281)],
	"proximity_mine": [0, Rect2(1315, 42, 288, 264)],
	"grappling_launcher": [0, Rect2(9, 329, 318, 297)],
	"thruster_pack": [0, Rect2(337, 333, 297, 307)],
	"extraction_beacon": [0, Rect2(670, 326, 268, 297)],
	"kinetic_launchpad": [0, Rect2(965, 371, 316, 242)],
	"tether_mine": [0, Rect2(1297, 328, 314, 290)],
	"emp_grenade": [0, Rect2(14, 649, 295, 307)],
	"overclock_station": [0, Rect2(348, 645, 276, 302)],
	"interference_drone": [0, Rect2(634, 635, 336, 315)],
	"stasis_projector": [0, Rect2(975, 648, 301, 299)],
	"signal_scrambler": [0, Rect2(1304, 637, 292, 316)],
	"portable_barricade": [1, Rect2(10, 35, 317, 279)],
	"guardian_drone": [1, Rect2(336, 40, 318, 260)],
	"shield_generator": [1, Rect2(667, 30, 288, 281)],
	"interceptor_array": [1, Rect2(984, 12, 298, 302)],
	"magnetic_barrier": [1, Rect2(1301, 44, 312, 265)],
	"medical_station": [1, Rect2(21, 339, 311, 283)],
	"auto_injector": [1, Rect2(367, 335, 262, 292)],
	"nanite_canister": [1, Rect2(674, 331, 252, 295)],
	"harvest_drone": [1, Rect2(960, 356, 334, 263)],
	"life_support": [1, Rect2(1295, 336, 319, 287)],
	"portable_emitter": [1, Rect2(10, 644, 318, 307)],
	"null_lamp": [1, Rect2(351, 639, 279, 320)],
	"prism_grenade": [1, Rect2(664, 636, 267, 322)],
	"spectrum_drone": [1, Rect2(976, 636, 297, 321)],
	"lumen_transmitter": [1, Rect2(1313, 638, 293, 322)],
}
const SHEETS := {
	"chip": [preload("res://art/ui/choices/chips.png")],
	"augment": [preload("res://art/ui/choices/aug_a.png"), preload("res://art/ui/choices/aug_b.png")],
	"equipment": [preload("res://art/ui/choices/eq_a.png"), preload("res://art/ui/choices/eq_b.png")],
}
const INK = preload("res://scripts/run/choice_art.gdshader")

var item_id: String
var item_kind: String
var tile: AtlasTexture
var tint: Color


func setup(kind: String, data: Dictionary, side: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2.ONE * side
	item_kind = kind
	item_id = data.id
	tint = Chips.COLORS[data.color]
	tile = AtlasTexture.new()
	tile.filter_clip = true
	if kind == "chip":
		var index := SURFACES.find(data.color)
		assert(index >= 0, "Missing chip surface for " + item_id)
		tile.atlas = SHEETS[kind][0]
		var cell := tile.atlas.get_size() / Vector2(4, 2)
		tile.region = Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell).grow(-3)
	else:
		var regions := AUGMENTS if kind == "augment" else EQUIPMENT
		assert(regions.has(item_id), "Missing selection art for " + item_id)
		if not regions.has(item_id):
			return
		var entry: Array = regions[item_id]
		tile.atlas = SHEETS[kind][entry[0]]
		tile.region = entry[1]
	var art := TextureRect.new()
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.texture = tile
	var mat := ShaderMaterial.new()
	mat.shader = INK
	art.material = mat
	add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if kind == "chip":
		var symbol := Control.new()
		symbol.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(symbol)
		symbol.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		symbol.draw.connect(Symbols.paint.bind(symbol, item_id, tint))
