extends Control
## UI illustration shared by selection cards and station buttons.
## The two sets have separate indices because a chip and an augment can
## share an ID. Sheet order is fixed, independent of the gameplay tables.
const Symbols = preload("res://scripts/run/chip_symbols.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const SURFACES := ["pink", "red", "orange", "purple", "blue", "green", "corrupted"]
const AUGMENTS := [
	"blackout", "refraction", "spectral_pulse", "chromatic_override", "false_reality",
	"cellular_repair", "life_drain", "adrenal_surge", "contagion", "mutation",
	"hardlight_dome", "repulsion", "mirror_field", "shield_surge", "singularity",
	"time_fracture", "neural_echo", "reboot_aug", "neural_hijack", "deja_vu",
	"phase_dash", "blink", "kinetic_slam", "afterimage_aug", "velocity",
	"rupture", "bullet_storm", "deathmark", "ricochet_array", "execution",
]
const EQUIPMENT := [
	"sentry_turret", "seeker_drone", "cluster_grenade", "rail_cannon", "proximity_mine",
	"grappling_launcher", "thruster_pack", "extraction_beacon", "kinetic_launchpad", "tether_mine",
	"emp_grenade", "overclock_station", "interference_drone", "stasis_projector", "signal_scrambler",
	"portable_barricade", "guardian_drone", "shield_generator", "interceptor_array", "magnetic_barrier",
	"medical_station", "auto_injector", "nanite_canister", "harvest_drone", "life_support",
	"portable_emitter", "null_lamp", "prism_grenade", "spectrum_drone", "lumen_transmitter",
]
const SHEETS := {
	"chip": [preload("res://art/ui/choices/chips.png")],
	"augment": [preload("res://art/ui/choices/aug_a.png"), preload("res://art/ui/choices/aug_b.png")],
	"equipment": [preload("res://art/ui/choices/eq_a.png"), preload("res://art/ui/choices/eq_b.png")],
}
# Hand-aligned cuts through the gutters between illustrations.
const X_CUTS := [0, 330, 649, 971, 1292, 1619]
const MOVEMENT_CUTS := [0, 330, 636, 971, 1292, 1619]
const Y_CUTS := [0, 323, 626, 965]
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
	var index: int
	if kind == "chip":
		index = SURFACES.find(data.color)
	else:
		index = (AUGMENTS if kind == "augment" else EQUIPMENT).find(item_id)
	assert(index >= 0, "Missing selection art for " + item_id)
	if index < 0:
		return
	tile = AtlasTexture.new()
	tile.atlas = SHEETS[kind][floori(index / 15.0)]
	tile.filter_clip = true
	if kind == "chip":
		var cell := tile.atlas.get_size() / Vector2(4, 2)
		tile.region = Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell).grow(-3)
	else:
		var x := index % 5
		var y := floori(index / 5.0) % 3
		var cuts := MOVEMENT_CUTS if kind == "augment" and index >= 20 and index < 25 else X_CUTS
		tile.region = Rect2(cuts[x], Y_CUTS[y], cuts[x+1]-cuts[x], Y_CUTS[y+1]-Y_CUTS[y]).grow(-2)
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
