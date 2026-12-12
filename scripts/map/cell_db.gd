extends RefCounted
## The map cell library (docs/map_cells.md, round 3): every cell the map can be built from.
##
## Shapes: square 3 x 3 tiles, long 6 x 3 (runs down-right, along i) or 3 x 6 (runs down-left,
## along j), landmark 6 x 6. A piece (6 x 6) is filled from one theme - see piece_builder.gd.
## Cells are built into the game by cell_builder.gd; tests/test_cells.gd checks every one.
##
## Map coordinates: tile (i, j) is drawn at ((i - j) * 128, (i + j) * 64). A cell covers i and j
## from -0.5 to size - 0.5. Its four sides:
##   "nw" = i = -0.5 (top-left)       "ne" = j = -0.5 (top-right)
##   "se" = i = size.x - 0.5          "sw" = j = size.y - 0.5      (the two camera-side edges)
## A side is cut into 3-tile segments (one on a 3-tile side, two on a 6-tile side). A wall or
## fence across a segment blocks it; pieces join only where open segments meet.

const ALLEY := ["floor_floor_06", "floor_floor_07", "floor_floor_08", "floor_floor_16", "floor_floor_17", "floor_floor_18", "floor_floor_19", "floor_floor_20"]
const PUDDLE := ["floor_puddles_11", "floor_puddles_12", "floor_puddles_13", "floor_puddles_14", "floor_puddles_15"]
const ROAD := ["floor_floor_01", "floor_floor_04", "floor_floor_02"]
const METAL := ["floor_floor_11", "floor_floor_12", "floor_floor_13", "floor_floor_14", "floor_floor_15"]
const ROOF := ["floor_floor_06", "floor_floor_07", "floor_floor_08", "floor_floor_16", "floor_floor_18", "floor_floor_20"]

const S3 := Vector2i(3, 3)    # square cell
const LI := Vector2i(6, 3)    # long cell running down-right
const LJ := Vector2i(3, 6)    # long cell running down-left
const BIG := Vector2i(6, 6)   # landmark

const W := 1.3    # tile-set structures: walls, terrain, roof terrain, rooftop, walkways
const D := 0.85   # roof details
const R := 0.4    # trash
const F := 0.75   # fences
const B := 0.6    # big props (dock, stairs, ramp, bridge)
const J := 0.5    # jersey barriers

# Cell: [name, focus, size, floors, special tiles {Vector2i: "p" puddle / "x" crosswalk}, props, player spot]
# Prop: [what, i, j, scale, flip]. what = a prop scene (Dumpster, Barrel, Boxes, Streetlamp, LampOff,
# Betty, HalfWall, FloorLight, ElectricalBox, Barrier) or "t:folder/file" (art/tiles) or "p:file" (art/props).
# Art is placed by the centre of its footprint. Walls: not flipped = runs along the top-LEFT edge,
# flipped = runs along the top-RIGHT edge. A cell covers i, j from -0.5 to size - 0.5.
const THEMES := {
	"alley": ["BACK ALLEY", [
		["Dumpster Corner", "corner", S3, ALLEY, {Vector2i(2, 2): "p", Vector2i(1, 2): "p"}, [
			["Dumpster", 0.15, 0.25, 0, false], ["t:trash/trash_bag_pile", 1.0, -0.1, R, false],
			["t:trash/trash_can_and_bag", -0.1, 1.05, R, false], ["t:trash/trash_cardboard", 1.1, 1.0, R, false],
			["Betty", 2.0, 0.2, 0, false]], Vector2(1.6, 1.8)],
		["Brick Wall", "side", S3, ALLEY, {Vector2i(2, 2): "p", Vector2i(0, 2): "p"}, [
			["t:walls/walls_01", 0.45, -0.5, W, true], ["t:walls/walls_04", 1.75, -0.5, W, true],
			["t:trash/trash_box_stack", 0.3, 0.35, R, false], ["t:trash/trash_bottles", 2.0, 0.35, R, false],
			["t:trash/trash_newspaper", 1.2, 1.4, R, false]], Vector2(1.2, 1.9)],
		["Trash Heap", "centre", S3, ALLEY, {Vector2i(0, 0): "p", Vector2i(2, 2): "p", Vector2i(2, 0): "p"}, [
			["t:trash/trash_big_bag", 1.0, 0.9, R, false], ["t:trash/trash_bag_pile", 0.6, 1.3, R, false],
			["t:trash/trash_green_bag", 1.4, 0.6, R, false], ["t:trash/trash_open_box", 1.55, 1.45, R, false],
			["t:trash/trash_pizza_box", 0.4, 0.6, R, false]], Vector2(0.2, 2.1)],
		["Back Door", "side", S3, ALLEY, {Vector2i(1, 2): "p"}, [
			["t:walls/walls_03", 1.0, -0.5, W, true], ["Dumpster", 2.15, 0.35, 0, false],
			["t:trash/trash_can_pair", -0.1, 0.3, R, false], ["t:trash/trash_crumpled", 0.9, 0.9, R, false]], Vector2(0.6, 1.6)],
		["Fenced Lot", "corner", S3, ALLEY, {Vector2i(2, 1): "p"}, [
			["t:fences/fences_chain", 1.0, -0.5, F, true], ["t:fences/fences_chain_rust", -0.5, 1.0, F, false],
			["Barrel", 0.2, 0.2, 0, false], ["Barrel", 0.65, 0.15, 0, false], ["Barrel", 0.2, 0.7, 0, false],
			["t:trash/trash_tray", 1.6, 1.6, R, false]], Vector2(1.6, 1.2)],
		["Graffiti Nook", "corner", S3, ALLEY, {Vector2i(2, 2): "p"}, [
			["t:walls/walls_05", -0.5, -0.5, W, false], ["t:trash/trash_cans", 0.25, 0.35, R, false],
			["t:trash/trash_newspaper", 1.4, 0.2, R, false], ["t:trash/trash_cigarettes", 0.3, 1.5, R, false],
			["Betty", 2.1, 1.9, 0, false]], Vector2(1.4, 1.2)],
		["Barred Window", "side", S3, ALLEY, {Vector2i(0, 2): "p", Vector2i(1, 2): "p"}, [
			["t:walls/walls_02", 1.0, -0.5, W, true], ["HalfWall", 1.3, 1.2, 0, true],
			["t:trash/trash_bottles", 2.1, 0.3, R, false], ["t:trash/trash_box", -0.1, 0.3, R, false]], Vector2(0.4, 1.9)],
		["Barrel Fire", "centre", S3, ALLEY, {Vector2i(0, 0): "p"}, [
			["Barrel", 1.0, 1.0, 0, false], ["t:trash/trash_flat_box", 0.4, 1.2, R, false],
			["t:trash/trash_cardboard", 1.5, 1.4, R, false], ["t:trash/trash_open_box", 0.6, 0.45, R, false],
			["t:trash/trash_tray", 1.6, 0.4, R, false]], Vector2(2.2, 0.2)],
		["Puddle Pocket", "centre", S3, ALLEY, {Vector2i(0, 0): "p", Vector2i(2, 0): "p", Vector2i(0, 2): "p", Vector2i(2, 2): "p", Vector2i(1, 1): "p"}, [
			["Betty", 1.0, 1.0, 0, false], ["t:trash/trash_crumpled", 0.3, 1.0, R, false],
			["t:trash/trash_paper_bits", 1.7, 0.6, R, false]], Vector2(0.3, 2.0)],
		["Gated Yard", "side", S3, ALLEY, {Vector2i(2, 2): "p"}, [
			["t:fences/fences_double_gate", 1.0, -0.5, F, true], ["Barrel", 0.0, 0.35, 0, false],
			["t:trash/trash_can_tab", 2.1, 0.4, R, false], ["t:trash/trash_papers", 1.0, 1.4, R, false]], Vector2(1.0, 1.8)],
		["Can Row", "side", S3, ALLEY, {Vector2i(2, 1): "p"}, [
			["t:walls/walls_16", -0.5, 1.0, W, false], ["t:trash/trash_can_pair", 0.15, 0.2, R, false],
			["t:trash/trash_cans", 0.15, 1.1, R, false], ["t:trash/trash_can_and_bag", 0.15, 2.0, R, false]], Vector2(1.7, 1.0)],
		["Alley Lane", "side", LI, ALLEY, {Vector2i(2, 2): "p", Vector2i(4, 1): "p", Vector2i(5, 2): "p"}, [
			["t:walls/walls_01", 0.5, -0.5, W, true], ["t:walls/walls_03", 2.5, -0.5, W, true], ["t:walls/walls_02", 4.5, -0.5, W, true],
			["Dumpster", 1.5, 0.35, 0, false], ["t:trash/trash_bag_pile", 3.5, 0.2, R, false],
			["t:trash/trash_can_pair", 5.2, 0.4, R, false], ["t:trash/trash_newspaper", 3.0, 1.6, R, false],
			["Betty", 0.1, 2.0, 0, false]], Vector2(2.6, 1.3)],
		["Fire Door Run", "side", LJ, ALLEY, {Vector2i(2, 1): "p", Vector2i(1, 4): "p"}, [
			["t:walls/walls_07", -0.5, 0.5, W, false], ["t:walls/walls_03", -0.5, 2.5, W, false], ["t:walls/walls_10", -0.5, 4.5, W, false],
			["t:trash/trash_box_stack", 0.25, 1.3, R, false], ["Dumpster", 0.4, 3.6, 0, false],
			["t:trash/trash_newspaper", 1.5, 2.4, R, false], ["t:trash/trash_bag_pile", 0.45, 4.95, R, false]], Vector2(1.5, 4.2)],
		["Fence Line", "centre", LI, ALLEY, {Vector2i(1, 0): "p", Vector2i(4, 2): "p"}, [
			["t:fences/fences_chain", 0.6, 1.0, F, true], ["t:fences/fences_chain_torn", 2.4, 1.0, F, true],
			["t:fences/fences_chain_rust", 5.1, 1.0, F, true], ["Barrel", 0.3, 0.1, 0, false],
			["t:trash/trash_bag_pile", 4.8, 0.2, R, false], ["t:trash/trash_cardboard", 2.0, 2.1, R, false],
			["Betty", 3.8, 2.1, 0, false]], Vector2(3.8, 0.9)],
		["Dumpster Row", "centre", LJ, ALLEY, {Vector2i(0, 2): "p", Vector2i(2, 3): "p"}, [
			["Dumpster", 1.0, 1.0, 0, false], ["t:trash/trash_bag_pile", 1.0, 2.2, R, false],
			["HalfWall", 1.0, 2.9, 0, false], ["Dumpster", 1.0, 4.2, 0, false],
			["Betty", 2.1, -0.1, 0, false], ["Betty", -0.1, 5.1, 0, false], ["t:trash/trash_cans", 0.0, 3.4, R, false]], Vector2(2.0, 3.4)],
	]],
	"street": ["NEON STREET", [
		["Lamp Island", "centre", S3, ROAD, {}, [
			["Streetlamp", 1.0, 1.0, 0, false], ["t:fences/fences_bollard", 0.35, 1.0, F, false],
			["t:fences/fences_bollard", 1.65, 1.0, F, false], ["t:fences/fences_bollard", 1.0, 0.35, F, false],
			["t:fences/fences_bollard", 1.0, 1.65, F, false]], Vector2(0.2, 2.2)],
		["Crosswalk", "side", S3, ROAD, {Vector2i(0, 2): "x", Vector2i(1, 2): "x", Vector2i(2, 2): "x"}, [
			["t:fences/fences_sawhorse", 0.5, 0.8, F, false], ["t:fences/fences_jersey_small", 1.6, 0.9, F, false],
			["Streetlamp", 2.2, -0.2, 0, false]], Vector2(1.0, 1.9)],
		["Bus Stop Corner", "corner", S3, ROAD, {}, [
			["HalfWall", 0.35, 0.35, 0, false], ["Betty", -0.1, 1.3, 0, false],
			["t:fences/fences_bike_rack", 1.4, 0.0, F, true], ["t:trash/trash_cup", 0.9, 0.9, R, false],
			["t:trash/trash_coffee", 0.4, 1.4, R, false]], Vector2(1.8, 1.8)],
		["Roadblock", "centre", S3, ROAD, {}, [
			["t:fences/fences_jersey_red", 0.6, 1.1, J, false], ["t:fences/fences_jersey_yellow", 1.4, 0.7, J, false],
			["t:fences/fences_sawhorse", 1.0, 1.85, F, false], ["t:trash/trash_spilled_can", 0.3, 0.4, R, false]], Vector2(2.1, 2.0)],
		["Dead Lamp", "centre", S3, ROAD, {}, [
			["LampOff", 1.0, 1.0, 0, false], ["t:trash/trash_spilled_can", 0.3, 1.4, R, false],
			["t:fences/fences_sawhorse", 1.7, 0.4, F, true], ["t:trash/trash_napkins", 1.6, 1.7, R, false]], Vector2(0.2, 0.3)],
		["Bike Racks", "side", S3, ROAD, {}, [
			["t:fences/fences_bike_rack", 0.5, -0.1, F, true], ["t:fences/fences_bike_rack", 1.7, -0.1, F, true],
			["t:fences/fences_bollard", 2.2, 1.5, F, false], ["Betty", -0.2, 1.8, 0, false], ["t:trash/trash_cup", 1.1, 1.0, R, false]], Vector2(1.1, 1.8)],
		["Bollard Row", "side", S3, ROAD, {}, [
			["t:fences/fences_bollard", -0.1, 0.1, F, false], ["t:fences/fences_bollard", 0.8, 0.1, F, false],
			["t:fences/fences_bollard", 1.7, 0.1, F, false], ["Streetlamp", 2.2, 2.2, 0, false],
			["t:trash/trash_coffee", 0.6, 1.5, R, false]], Vector2(1.0, 1.3)],
		["Rail Corner", "corner", S3, ROAD, {}, [
			["t:fences/fences_rail", 1.2, -0.45, F, true], ["t:fences/fences_rail", -0.45, 1.2, F, false],
			["Streetlamp", 0.1, 0.1, 0, false], ["t:trash/trash_coffee", 1.5, 0.9, R, false]], Vector2(1.6, 1.7)],
		["Roadworks", "centre", S3, ROAD, {}, [
			["t:fences/fences_sawhorse", 0.4, 0.6, F, false], ["t:fences/fences_sawhorse", 1.7, 1.4, F, true],
			["Barrier", 1.0, 1.0, 0, false], ["t:fences/fences_jersey_small", 0.5, 1.7, F, false]], Vector2(2.1, 0.2)],
		["Avenue", "side", LI, ROAD, {Vector2i(3, 0): "x", Vector2i(3, 1): "x", Vector2i(3, 2): "x"}, [
			["Streetlamp", 0.2, -0.2, 0, false], ["Streetlamp", 5.2, -0.2, 0, false],
			["t:fences/fences_rail", 1.5, -0.45, F, true], ["t:fences/fences_rail2", 4.0, -0.45, F, true],
			["t:fences/fences_bollard", 2.6, 1.2, F, false], ["t:fences/fences_bollard", 3.4, 1.2, F, false],
			["t:trash/trash_cup", 1.2, 1.8, R, false]], Vector2(1.6, 1.0)],
		["Barricade Line", "centre", LJ, ROAD, {}, [
			["t:fences/fences_jersey_red", 0.1, 2.5, J, true], ["t:fences/fences_jersey_yellow", 1.9, 2.5, J, true],
			["Streetlamp", -0.2, 0.0, 0, false], ["Streetlamp", -0.2, 4.6, 0, false],
			["t:fences/fences_sawhorse", 1.0, 4.2, F, false], ["t:trash/trash_spilled_can", 1.4, 0.9, R, false]], Vector2(1.0, 1.4)],
		["Bus Stop", "side", LI, ROAD, {}, [
			["HalfWall", 1.4, 0.2, 0, false], ["HalfWall", 2.4, 0.2, 0, false], ["Betty", 3.3, 0.0, 0, false],
			["t:fences/fences_bike_rack", 4.6, -0.1, F, true], ["Streetlamp", 5.2, 2.2, 0, false],
			["t:trash/trash_cup", 2.0, 1.2, R, false], ["t:trash/trash_coffee", 0.2, 0.4, R, false]], Vector2(2.6, 1.6)],
		["Neon Row", "side", LJ, ROAD, {}, [
			["Streetlamp", -0.2, 0.4, 0, false], ["Streetlamp", -0.2, 2.6, 0, false], ["Streetlamp", -0.2, 4.8, 0, false],
			["t:fences/fences_bollard", 0.3, 1.5, F, false], ["t:fences/fences_bollard", 0.3, 3.7, F, false],
			["t:fences/fences_jersey_small", 1.8, 3.0, F, false], ["t:trash/trash_napkins", 1.4, 1.0, R, false]], Vector2(1.5, 4.4)],
	]],
	"yard": ["LOADING YARD", [
		["Crate Stack", "centre", S3, METAL, {}, [
			["Boxes", 1.0, 1.0, 0, false], ["Barrel", 0.35, 1.45, 0, false], ["Barrel", 1.6, 0.5, 0, false],
			["t:trash/trash_pallet", 1.55, 1.6, R, false]], Vector2(0.2, 0.2)],
		["Barrel Corner", "corner", S3, METAL, {}, [
			["Barrel", 0.0, 0.0, 0, false], ["Barrel", 0.45, 0.0, 0, false], ["Barrel", 0.0, 0.45, 0, false],
			["Barrel", 0.5, 0.5, 0, false], ["ElectricalBox", 1.6, 0.0, 0, false],
			["t:trash/trash_crate", 0.0, 1.3, R, false]], Vector2(1.7, 1.7)],
		["Pallet Lane", "side", S3, METAL, {}, [
			["t:trash/trash_pallet", 0.2, 0.0, R, false], ["t:trash/trash_crate", 1.0, -0.1, R, false],
			["Boxes", 2.0, 0.1, 0, false], ["FloorLight", -0.2, 1.6, 0, false]], Vector2(1.2, 1.5)],
		["Power Corner", "corner", S3, METAL, {}, [
			["ElectricalBox", 0.15, 0.15, 0, false], ["t:fences/fences_spike", 1.6, -0.45, F, true],
			["t:fences/fences_spike", -0.45, 1.6, F, false], ["FloorLight", 2.1, 2.1, 0, false]], Vector2(1.3, 1.4)],
		["Barrier Pen", "centre", S3, METAL, {}, [
			["Barrier", 1.0, 0.2, 0, false], ["Barrier", 1.0, 1.9, 0, false],
			["FloorLight", 2.2, -0.1, 0, false], ["t:trash/trash_small_box", 0.2, 1.0, R, false]], Vector2(0.1, 2.1)],
		["Forklift Lane", "side", S3, METAL, {}, [
			["FloorLight", 0.1, 0.0, 0, false], ["FloorLight", 0.1, 1.0, 0, false], ["FloorLight", 0.1, 2.0, 0, false],
			["t:trash/trash_pallet", 1.9, 0.2, R, false], ["Boxes", 2.0, 1.8, 0, false]], Vector2(0.9, 1.0)],
		["Crate Maze", "centre", S3, METAL, {}, [
			["Boxes", 0.2, 0.3, 0, false], ["Boxes", 1.8, 1.7, 0, false], ["t:trash/trash_crate", 2.05, -0.05, R, false],
			["t:trash/trash_crate", -0.05, 2.05, R, false]], Vector2(1.9, 0.9)],
		["Gate Post", "side", S3, METAL, {}, [
			["t:fences/fences_spike", 0.2, -0.45, F, true], ["t:fences/fences_door_gate", 1.7, -0.45, F, true],
			["FloorLight", 2.2, 1.7, 0, false], ["Barrel", 0.0, 1.9, 0, false]], Vector2(1.0, 1.2)],
		["Dock Front", "side", LI, METAL, {}, [
			["p:loading_dock", 1.7, 1.0, B, false], ["Boxes", 4.6, 2.0, 0, false],
			["Barrel", 4.8, 0.2, 0, false], ["Barrel", 5.3, 0.6, 0, false], ["FloorLight", 3.2, 2.2, 0, false],
			["t:trash/trash_pallet", 4.0, 0.0, R, false]], Vector2(4.0, 1.2)],
		["Ramp Run", "side", LJ, METAL, {}, [
			["p:ramp", 1.1, 1.6, B, false], ["Boxes", 0.4, 4.6, 0, false], ["Barrel", 1.7, 3.8, 0, false],
			["FloorLight", 1.9, 5.05, 0, false]], Vector2(1.0, 3.5)],
		["Stair Tower", "corner", LI, METAL, {}, [
			["p:metal_stairs", 1.6, 1.1, B, false], ["Block", -0.5, -0.5, 0.95, 2.5], ["t:trash/trash_crate", 3.4, 0.0, R, false],
			["ElectricalBox", 5.0, 0.2, 0, false], ["FloorLight", 3.2, 2.2, 0, false], ["Barrel", 5.2, 2.0, 0, false]], Vector2(3.6, 1.2)],
		["Container Row", "side", LJ, METAL, {}, [
			["Boxes", 0.2, 0.3, 0, false], ["Barrel", 0.0, 1.2, 0, false], ["Boxes", 0.2, 2.2, 0, false],
			["Barrel", 0.1, 3.2, 0, false], ["Boxes", 0.2, 4.2, 0, false], ["FloorLight", 2.2, 5.3, 0, false],
			["t:trash/trash_pallet", 1.8, 1.6, R, false]], Vector2(2.0, 2.9)],
	]],
	"roof": ["ROOFTOPS", [
		["AC Block", "centre", S3, ROOF, {}, [
			["t:roof_terrain/roof_terrain_12", 1.0, 1.0, W, false], ["t:roof_details/roof_details_pipes", 0.0, 1.9, D, false],
			["t:roof_details/roof_details_vent", 1.9, 0.0, D, false]], Vector2(0.1, 0.3)],
		["Stair Platform", "corner", S3, ROOF, {}, [
			["t:roof_terrain/roof_terrain_06", 0.45, 0.45, W, false], ["t:roof_details/roof_details_ac_small", 2.0, 0.2, D, false],
			["t:roof_details/roof_details_box_vent", 0.2, 2.0, D, false]], Vector2(1.7, 1.7)],
		["Roof Shed", "side", S3, ROOF, {}, [
			["t:roof_terrain/roof_terrain_11", 1.0, 0.25, W, false], ["t:roof_details/roof_details_turbine", 2.2, 1.6, D, false],
			["t:roof_details/roof_details_chimney", -0.1, 1.3, D, false]], Vector2(1.0, 1.9)],
		["Skylight", "centre", S3, ROOF, {}, [
			["t:roof_details/roof_details_skylight", 1.0, 1.0, 1.0, false], ["t:roof_details/roof_details_turbine", 0.0, 0.0, D, false],
			["t:roof_details/roof_details_turbine", 2.0, 2.0, D, false], ["t:roof_details/roof_details_ac_big", 2.0, 0.1, D, false]], Vector2(0.2, 1.9)],
		["Parapet Edge", "side", S3, ROOF, {}, [
			["t:roof_terrain/roof_terrain_19", 0.45, -0.5, W, true], ["t:roof_terrain/roof_terrain_19", 1.75, -0.5, W, true],
			["t:roof_details/roof_details_ac_big", 1.0, 1.3, D, false], ["t:roof_details/roof_details_antenna", 2.1, 1.9, D, false]], Vector2(0.3, 1.4)],
		["Duct Run", "side", S3, ROOF, {}, [
			["t:roof_details/roof_details_duct", 1.0, 0.1, D, true], ["t:roof_details/roof_details_pipe_column", 2.2, 0.0, D, false],
			["t:roof_details/roof_details_vent", 0.1, 1.9, D, false]], Vector2(1.3, 1.6)],
		["Roof Hatch", "centre", S3, ROOF, {}, [
			["t:rooftop/rooftop_06", 1.0, 1.0, W, false], ["t:roof_details/roof_details_turbine", 2.2, -0.1, D, false]], Vector2(0.0, 2.2)],
		["Solar Deck", "centre", S3, ROOF, {}, [
			["t:rooftop/rooftop_07", 1.0, 1.0, W, false], ["t:roof_details/roof_details_antenna", -0.1, 2.1, D, false]], Vector2(2.2, 0.1)],
		["Antenna Mast", "corner", S3, ROOF, {}, [
			["t:rooftop/rooftop_22", 0.1, 0.1, W, false], ["t:roof_details/roof_details_ac_small", 1.5, 0.0, D, false],
			["t:roof_details/roof_details_box_vent", 0.0, 1.5, D, false], ["Betty", 2.1, 2.1, 0, false]], Vector2(1.5, 1.5)],
		["Access Hut", "corner", S3, ROOF, {}, [
			["t:rooftop/rooftop_02", 0.5, 0.5, W, false], ["t:roof_details/roof_details_pipes", 2.2, 0.0, D, false]], Vector2(1.9, 1.9)],
		["AC Farm", "centre", LI, ROOF, {}, [
			["t:roof_details/roof_details_ac_big", 1.0, 1.0, D, false], ["t:roof_details/roof_details_ac_big", 2.6, 1.0, D, false],
			["t:roof_details/roof_details_ac_big", 4.2, 1.0, D, false], ["t:roof_details/roof_details_turbine", 0.0, 2.1, D, false],
			["t:roof_details/roof_details_turbine", 5.3, -0.1, D, false], ["t:roof_details/roof_details_box_vent", 3.4, 2.1, D, false]], Vector2(1.8, 2.2)],
		["Lookout", "corner", LJ, ROOF, {}, [
			["t:rooftop/rooftop_28", 0.7, 0.7, W, false], ["t:roof_details/roof_details_ac_small", 2.0, 3.0, D, false],
			["t:roof_details/roof_details_chimney", 0.2, 3.5, D, false], ["t:rooftop/rooftop_27", 1.2, 4.9, W, false]], Vector2(1.5, 2.4)],
		["Parapet Run", "side", LI, ROOF, {}, [
			["t:roof_terrain/roof_terrain_19", 0.5, -0.5, W, true], ["t:roof_terrain/roof_terrain_19", 2.5, -0.5, W, true],
			["t:roof_terrain/roof_terrain_19", 4.5, -0.5, W, true], ["t:roof_details/roof_details_ac_small", 1.5, 0.7, D, false],
			["t:roof_details/roof_details_antenna", 4.8, 1.8, D, false], ["t:roof_details/roof_details_box_vent", 3.0, 1.7, D, false]], Vector2(2.4, 1.6)],
		["Shed Row", "side", LJ, ROOF, {}, [
			["t:roof_terrain/roof_terrain_11", 0.4, 1.0, W, false], ["t:roof_details/roof_details_shed_small", 0.2, 3.3, D, false],
			["t:roof_details/roof_details_turbine", 2.1, 2.2, D, false], ["t:roof_details/roof_details_duct", 0.5, 5.0, D, false]], Vector2(1.8, 3.6)],
	]],
	"concrete": ["CONCRETE WORKS", [
		["Planter Block", "centre", S3, ALLEY, {}, [
			["t:terrain/terrain_12", 1.0, 1.0, W, false], ["Betty", -0.2, -0.2, 0, false], ["Betty", 2.2, 2.2, 0, false]], Vector2(2.0, 0.2)],
		["L-Wall Corner", "corner", S3, ALLEY, {Vector2i(2, 2): "p"}, [
			["t:terrain/terrain_10", 0.35, 0.35, W, false], ["t:trash/trash_paper_bits", 1.4, 0.6, R, false],
			["t:trash/trash_bottle_down", 0.6, 1.5, R, false]], Vector2(1.6, 1.6)],
		["Pillar Row", "side", S3, ALLEY, {}, [
			["t:roof_terrain/roof_terrain_17", -0.1, 0.25, W, false], ["t:roof_terrain/roof_terrain_16", 1.0, 0.25, W, false],
			["t:roof_terrain/roof_terrain_17", 2.1, 0.25, W, false], ["t:trash/trash_stain_big", 1.0, 1.5, R, false]], Vector2(1.5, 1.7)],
		["Raised Deck", "centre", S3, ALLEY, {}, [
			["t:terrain/terrain_03", 1.0, 0.9, W, false], ["FloorLight", 2.2, 2.0, 0, false]], Vector2(0.1, 2.1)],
		["Block Maze", "centre", S3, ALLEY, {}, [
			["t:terrain/terrain_05", 0.2, 0.3, W, false], ["t:terrain/terrain_13", 1.5, 1.1, W, false],
			["t:terrain/terrain_05", 0.4, 1.9, W, false]], Vector2(2.2, 0.1)],
		["Rail Ledge", "side", S3, ALLEY, {}, [
			["t:terrain/terrain_07", 0.1, 0.4, W, false], ["t:terrain/terrain_07", 0.1, 1.7, W, false],
			["t:trash/trash_stain", 1.5, 1.0, R, false]], Vector2(1.6, 1.1)],
		["Ramp Deck", "centre", S3, ALLEY, {}, [
			["t:terrain/terrain_04", 1.0, 1.0, W, false], ["Betty", 2.2, -0.1, 0, false]], Vector2(2.1, 2.1)],
		["Barrier Wall", "side", S3, ALLEY, {}, [
			["t:fences/fences_rail_concrete", 0.4, -0.4, F, true], ["t:fences/fences_rail_stripe", 1.8, -0.4, F, true],
			["t:terrain/terrain_05", 1.0, 1.3, W, false]], Vector2(1.9, 1.9)],
		["Stair Terrace", "side", LI, ALLEY, {}, [
			["t:terrain/terrain_03", 1.0, 0.7, W, false], ["t:terrain/terrain_02", 4.3, 0.6, W, true],
			["HalfWall", 2.7, 1.8, 0, false], ["FloorLight", 5.3, 2.2, 0, false]], Vector2(2.55, 0.3)],
		["Wall Run", "side", LJ, ALLEY, {Vector2i(2, 4): "p"}, [
			["t:walls/walls_09", -0.5, 0.5, W, false], ["t:walls/walls_10", -0.5, 2.5, W, false], ["t:walls/walls_08", -0.5, 4.5, W, false],
			["t:terrain/terrain_05", 1.3, 1.4, W, false], ["t:terrain/terrain_05", 1.0, 3.9, W, false]], Vector2(1.9, 2.7)],
		["Colonnade", "centre", LI, ALLEY, {}, [
			["t:roof_terrain/roof_terrain_17", 0.5, 0.2, W, false], ["t:roof_terrain/roof_terrain_17", 2.0, 0.2, W, false],
			["t:roof_terrain/roof_terrain_17", 3.5, 0.2, W, false], ["t:roof_terrain/roof_terrain_17", 5.0, 0.2, W, false],
			["t:roof_terrain/roof_terrain_16", 1.2, 1.8, W, false], ["t:roof_terrain/roof_terrain_16", 4.2, 1.8, W, false],
			["Betty", 2.7, 1.9, 0, false]], Vector2(2.8, 1.0)],
		["Low Wall Maze", "centre", LJ, ALLEY, {}, [
			["t:terrain/terrain_11", 0.5, 0.8, W, false], ["t:terrain/terrain_13", 1.5, 2.7, W, false],
			["t:terrain/terrain_10", 0.6, 4.2, W, false], ["t:terrain/terrain_05", 1.9, 5.1, W, false]], Vector2(1.7, 1.2)],
		["Grand Stairs", "side", LI, ALLEY, {}, [
			["p:concrete_stairs", 0.75, 1.1, B, false], ["Betty", 3.6, -0.1, 0, false],
			["t:terrain/terrain_05", 4.2, 1.6, W, false], ["t:trash/trash_papers", 5.2, 0.6, R, false]], Vector2(3.4, 1.5)],
	]],
	"catwalk": ["CATWALK WORKS", [
		["Scaffold Tower", "corner", S3, METAL, {}, [
			["t:walkway/walkway_08", 0.0, 0.0, W, false], ["Barrel", 1.4, 0.0, 0, false],
			["FloorLight", 2.1, 2.1, 0, false]], Vector2(1.2, 1.5)],
		["Small Platform", "centre", S3, METAL, {}, [
			["t:walkway/walkway_01", 1.0, 1.0, W, false], ["t:walkway/walkway_09", 2.1, 1.2, W, false]], Vector2(0.1, 2.2)],
		["Corner Gantry", "corner", S3, METAL, {}, [
			["t:walkway/walkway_03", 0.6, 0.6, W, false], ["FloorLight", 2.2, 2.2, 0, false]], Vector2(1.3, 0.2)],
		["T-Junction", "centre", S3, METAL, {}, [
			["t:walkway/walkway_11", 1.0, 1.0, W, false], ["Barrel", 2.2, 2.0, 0, false]], Vector2(0.1, 2.1)],
		["Beam Brace", "side", S3, METAL, {}, [
			["t:roof_terrain/roof_terrain_18", 1.0, -0.2, W, false], ["t:roof_terrain/roof_terrain_15", 0.2, 1.7, W, false],
			["t:trash/trash_crate", 2.1, 1.9, R, false]], Vector2(1.7, 1.0)],
		["Gantry Run", "side", LI, METAL, {}, [
			["t:walkway/walkway_02", 1.5, 0.9, W, false], ["t:walkway/walkway_09", 2.9, 1.3, W, false], ["t:walkway/walkway_01", 4.4, 0.9, W, false],
			["FloorLight", 2.8, 2.2, 0, false], ["Barrel", 0.0, 2.1, 0, false]], Vector2(3.45, 1.45)],
		["Tower Lane", "side", LJ, METAL, {}, [
			["t:walkway/walkway_08", 0.3, 0.6, W, false], ["t:walkway/walkway_05", 1.1, 3.1, W, false],
			["t:walkway/walkway_10", 1.0, 5.0, W, false], ["FloorLight", 2.2, 1.0, 0, false]], Vector2(1.8, 3.9)],
		["Scaffold Yard", "centre", LI, METAL, {}, [
			["t:roof_terrain/roof_terrain_15", 1.0, 1.0, W, false], ["t:walkway/walkway_06", 2.7, 0.7, W, false],
			["t:roof_terrain/roof_terrain_15", 4.6, 1.0, W, false], ["Boxes", 4.0, 2.2, 0, false], ["FloorLight", 0.0, 2.2, 0, false]], Vector2(2.3, 2.1)],
	]],
	"rooms": ["GUTTED ROOMS", [
		["Bar", "corner", S3, ALLEY, {}, [["p:room_bar", 0.55, 0.55, 0.45, false], ["t:trash/trash_bottles", 2.1, 0.4, R, false]], Vector2(1.9, 2.0)],
		["Kitchen", "corner", S3, ALLEY, {}, [["p:room_kitchen", 0.55, 0.55, 0.45, false], ["t:trash/trash_pizza_box", 0.4, 2.1, R, false]], Vector2(2.0, 1.8)],
		["Living Room", "corner", S3, ALLEY, {}, [["p:room_living", 0.55, 0.55, 0.45, false], ["t:trash/trash_newspaper", 2.1, 0.6, R, false]], Vector2(1.9, 2.0)],
		["Office", "corner", S3, ALLEY, {}, [["p:room_office", 0.55, 0.55, 0.45, false], ["t:trash/trash_papers", 2.1, 1.0, R, false]], Vector2(1.8, 2.1)],
		["Bathroom", "corner", S3, ALLEY, {}, [["p:room_bathroom", 0.55, 0.55, 0.45, false], ["t:trash/trash_napkins", 1.0, 2.1, R, false]], Vector2(2.0, 1.9)],
		["Entry Hall", "corner", S3, ALLEY, {}, [["p:room_entry", 0.55, 0.55, 0.45, false], ["Betty", 2.1, 2.1, 0, false]], Vector2(1.9, 1.5)],
		["Stairwell", "corner", S3, ALLEY, {}, [["p:room_stairwell", 0.55, 0.55, 0.45, false], ["t:trash/trash_cans", 2.1, 0.3, R, false]], Vector2(1.9, 2.0)],
		["Utility Room", "corner", S3, ALLEY, {}, [["p:room_utility", 0.55, 0.55, 0.45, false], ["ElectricalBox", 2.1, 0.3, 0, false]], Vector2(1.7, 2.1)],
	]],
	# city props: key, tile i / j, drawn width in pixels, solid span in
	# tiles along i / j, and the ground anchor as a fraction of the sprite.
	"district": ["AFTER HOURS", [
		["Sakura Crossing", "corner", BIG, ALLEY, {
			Vector2i(2, 2): "drain", Vector2i(1, 2): "pink", Vector2i(1, 3): "neon",
			Vector2i(3, 3): "pool", Vector2i(3, 2): "blue", Vector2i(4, 3): "neon",
			Vector2i(4, 5): "zebra", Vector2i(5, 5): "zebra"}, [
			["city:noodles", 0.45, 1.45, 482, Vector2(1.31,2.02), Vector2(.5,.78)],
			["city:sakura", 2.93, .56, 367, Vector2(.86,.86), Vector2(.5,.865)],
			["city:billboard", 5.12, 3.36, 238, Vector2(.45,1.5), Vector2(.5,.82)],
			["HalfWall", 1.68, 4.92, 0, true]], Vector2(2.55,2.63)],
		["Midnight Arcade", "side", BIG, ALLEY, {
			Vector2i(1,2):"pink", Vector2i(4,4):"neon", Vector2i(3,2):"drain"}, [
			["city:arcade", .72, 1.1, 486, Vector2(1.86,1.33), Vector2(.5,.865)],
			["city:coupe", 4.62, 1.68, 349, Vector2(.94,1.51), Vector2(.5,.75)],
			["city:vending", 2.73, .16, 136, Vector2(.43,.52), Vector2(.5,.92)],
			["Streetlamp", 1.16, 4.76, 0, false]], Vector2(3,3)],
		["Last Train", "side", BIG, ALLEY, {Vector2i(3,1):"blue"}, [
			["city:metro", 1.13, .58, 488, Vector2(1.95,1.46), Vector2(.5,.78)],
			["city:tickets", .31, 2.42, 169, Vector2(.52,.68), Vector2(.5,.9)],
			["city:shelter", 4.62, 2.96, 422, Vector2(.87,1.98), Vector2(.5,.79)],
			["Betty", 2.35, 4.68, 0, false]], Vector2(2.29,2.55)],
		["Service Lane", "corner", BIG, ALLEY, {
			Vector2i(2,2):"arrow", Vector2i(2,3):"lane", Vector2i(2,4):"dash", Vector2i(2,5):"lane"}, [
			["city:workshop", .65, 1.23, 465, Vector2(1.46,1.76), Vector2(.5,.85)],
			["city:bench", .58, 3.42, 165, Vector2(.47,.63), Vector2(.5,.9)],
			["city:tow", 4.4, .96, 335, Vector2(.99,1.47), Vector2(.5,.76)],
			["FloorLight", 4.68, 4.18, 0, false]], Vector2(2.71,2.88)],
		["Skyline Plaza", "corner", BIG, ALLEY, {Vector2i(3,3):"brass",Vector2i(2,3):"marble"}, [
			["city:hq", 1.1, 1.12, 552, Vector2(2.02,2.02), Vector2(.5,.84)],
			["city:sakura", 4.4, 1.12, 320, Vector2(.76,.76), Vector2(.5,.865)],
			["city:terminal", 1.2, 4.38, 129, Vector2(.48,.51), Vector2(.5,.86)],
			["Betty", 4.7, 4.62, 0, false]], Vector2(3.13,3.08)],
		["Night Shift", "side", BIG, ALLEY, {
			Vector2i(3,1):"hatched",Vector2i(3,2):"freight",Vector2i(3,3):"hatched"}, [
			["city:factory", 1.32, .71, 545, Vector2(1.85,1.97), Vector2(.5,.83)],
			["city:truck", 1.36, 4.39, 337, Vector2(1,1.46), Vector2(.5,.76)],
			["Boxes", 4.84, 3.61, 0, false], ["FloorLight", 4.48, .68, 0, true]], Vector2(2.96,2.75)],
		["Lantern Row", "side", BIG, ALLEY, {
			Vector2i(2,3):"neon",Vector2i(3,2):"pink",Vector2i(1,4):"rain"}, [
			["city:ramen", .51, 2.67, 415, Vector2(1.36,1.47), Vector2(.5,.84)],
			["city:diner", 2.42, .52, 448, Vector2(1.62,1.46), Vector2(.5,.84)],
			["city:phone", 4.78, 4.5, 151, Vector2(.59,.61), Vector2(.5,.88)],
			["Streetlamp", .49, 4.9, 0, false]], Vector2(2.72,2.8)],
		["Motel Strip", "side", BIG, ALLEY, {Vector2i(3,3):"junction",Vector2i(4,4):"neon"}, [
			["city:flats", .69, 1.5, 497, Vector2(1.45,2.05), Vector2(.5,.81)],
			["city:van", 4.26, 1.14, 322, Vector2(.97,1.47), Vector2(.5,.78)],
			["city:cart", 1.07, 3.7, 94, Vector2(.4,.4), Vector2(.5,.9)],
			["Betty", 3.81, 4.68, 0, false]], Vector2(2.51,2.67)],
		["Club Circuit", "corner", BIG, ALLEY, {
			Vector2i(1,2):"pink",Vector2i(2,2):"pool",Vector2i(3,3):"neon"}, [
			["city:club", 1.01, .74, 502, Vector2(1.97,1.74), Vector2(.5,.855)],
			["city:billboard", 1.3, 4.44, 240, Vector2(.45,1.5), Vector2(.5,.82)],
			["city:patrol", 4.79, 2.6, 340, Vector2(.97,1.52), Vector2(.5,.76)],
			["FloorLight", 3.41, .38, 0, false]], Vector2(2.77,2.86)],
	]],
	"landmarks": ["LANDMARKS", [
		["Garage", "corner", BIG, ALLEY, {Vector2i(5, 4): "p", Vector2i(4, 5): "p"}, [
			["p:bldg_garage", 2.0, 2.0, 0.95, false], ["Dumpster", 3.7, 3.3, 0, false],
			["Boxes", 5.1, 3.9, 0, false], ["Streetlamp", 5.2, 5.2, 0, false]], Vector2(4.2, 4.6)],
		["Fire Escape", "corner", BIG, ALLEY, {Vector2i(5, 1): "p"}, [
			["p:bldg_fire_escape", 1.9, 1.9, 0.85, false], ["t:trash/trash_bag_pile", 4.6, 0.4, R, false], ["HalfWall", 2.6, 4.9, 0, true],
			["Betty", 5.0, 4.0, 0, false], ["t:trash/trash_can_pair", 0.3, 4.7, R, false]], Vector2(4.2, 4.6)],
		["Balcony House", "corner", BIG, ALLEY, {Vector2i(1, 5): "p"}, [
			["p:bldg_balcony", 2.0, 2.0, 0.95, false], ["Barrel", 4.8, 0.5, 0, false], ["t:fences/fences_chain", 5.1, 3.0, F, false],
			["Streetlamp", 4.6, 5.0, 0, false]], Vector2(3.6, 4.8)],
		["Rooftop Deck", "corner", BIG, ALLEY, {}, [
			["p:bldg_rooftop_deck", 1.8, 1.8, 0.8, false], ["Boxes", 4.6, 0.6, 0, false], ["Barrel", 0.4, 4.6, 0, false],
			["FloorLight", 4.0, 4.0, 0, false], ["t:trash/trash_pallet", 5.0, 3.0, R, false]], Vector2(3.4, 4.6)],
		["Under the Bridge", "centre", BIG, ROAD, {}, [
			["p:walkway_bridge", 2.6, 2.6, B, false], ["t:fences/fences_jersey_red", 0.6, 4.6, J, false],
			["t:fences/fences_jersey_yellow", 4.6, 0.6, J, false], ["Streetlamp", 0.0, 0.0, 0, false], ["Streetlamp", 5.0, 5.0, 0, false]], Vector2(1.5, 3.8)],
	]],
}

## Where each side can be walked across is measured from the real collision and kept in
## cell_openings.gd (tests/test_cells.gd writes it: run it with UPDATE_OPENINGS=1 after changing a
## cell). Segments: "nw0", "ne1"... = the 3-tile pieces of each side, counted from the top corner.
const Openings = preload("res://scripts/map/cell_openings.gd")

## Themes a piece can be offered from. "filler": cells of another theme that fill the rest of a
## piece (Gutted Rooms only work in a piece's back slots - see piece_builder.gd).
const THEME_RULES := {
	"rooms": {"filler": "alley", "max": 2},
}


const Design = preload("res://scripts/map/cell_design.gd")
static var _cells: Array = []
static var _by_id := {}


## Every cell as a dictionary: id, name, theme, theme_title, focus, size, shape ("square",
## "long", "landmark"), floors, special, props, spot (player start, tile coords).
static func all_cells() -> Array:
	if _cells.is_empty():
		for theme in THEMES:
			for c in THEMES[theme][1]:
				var size: Vector2i = c[2]
				var d := {
					"id": theme + "/" + String(c[0]).to_snake_case().replace("-", "_"),
					"name": c[0], "theme": theme, "theme_title": THEMES[theme][0], "focus": c[1],
					"size": size, "shape": shape_of(size), "floors": c[3], "special": c[4],
					"props": declutter(c[5], size), "props_full": c[5], "spot": c[6],
				}
				_cells.append(d)
				_by_id[d.id] = d
		for path in Design.files():
			var design := Design.read(path)
			if design and not design.live.is_empty():
				var cell: Dictionary = design.live
				if THEMES.has(cell.theme) and not _by_id.has(cell.id):
					_cells.append(cell)
					_by_id[cell.id] = cell
	return _cells


## Cells are kept open so you can move and shoot (playtest, Dec 2026: "constantly running into
## stuff and no line of sight"). From each cell's prop list above the game keeps:
##   - its lights, and any building, stairs, ramp, bridge or room (what the cell is about)
##   - walls and fences standing on the cell's edges (they don't get in the way inside)
##   - at most MAX_OBSTACLES of everything else that's solid, the biggest kinds first
##     (terrain blocks, then half walls / barriers / dumpsters, then crates and barrels, then trash)
##   - at most MAX_DECALS bits of flat rubbish
## The full list stays in each cell's "props_full". To make cells busier again, raise the numbers.
const MAX_OBSTACLES := {"square": 1, "long": 2, "landmark": 2}
const MAX_DECALS := 1
const KEEP_PROPS := ["Streetlamp", "LampOff", "Betty", "FloorLight", "Block"]
const STRUCTURES := ["loading_dock", "metal_stairs", "ramp", "concrete_stairs", "walkway_bridge"]
const BIG_COVER := ["HalfWall", "Barrier", "Dumpster", "ElectricalBox"]
## (the same as cell_builder.gd's FLAT and LINE_PREFIXES)
const DECALS := ["trash_newspaper", "trash_papers", "trash_cans", "trash_cigarettes", "trash_stain_big",
	"trash_stain", "trash_bottle_down", "trash_paper_bits", "trash_crumpled", "trash_can_pair",
	"trash_tray", "trash_rings", "trash_napkins", "trash_can_tab", "trash_bottle", "trash_cardboard",
	"trash_flat_box", "trash_green_bag", "trash_coffee", "trash_cup", "trash_bottles", "trash_pizza_box",
	"trash_pallet", "trash_spilled_can"]
const LINES := ["walls_", "fences_chain", "fences_double_gate", "fences_door_gate", "fences_rail",
	"fences_spike", "roof_terrain_19"]


static func declutter(props: Array, size: Vector2i) -> Array:
	var keep := []          # [index, prop]
	var others := []        # [priority, index, prop]
	var decals := 0
	for k in props.size():
		var pr: Array = props[k]
		var what: String = pr[0]
		var file := what.substr(2).get_file() if what.contains(":") else what   # "t:walls/walls_01" -> walls_01, "p:ramp" -> ramp
		if KEEP_PROPS.has(what) or what.begins_with("city:") or file.begins_with("bldg_") or file.begins_with("room_") or STRUCTURES.has(file):
			keep.append([k, pr])
		elif _is_line(file) and _on_edge(pr, size):
			keep.append([k, pr])
		elif DECALS.has(file):
			if decals < MAX_DECALS:
				keep.append([k, pr])
				decals += 1
		else:
			others.append([_priority(what, file), k, pr])
	# biggest kinds first; the same kind: the one listed first (the cell's main piece)
	others.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for o in others.slice(0, MAX_OBSTACLES[shape_of(size)]):
		keep.append([o[1], o[2]])
	keep.sort_custom(func(a, b): return a[0] < b[0])
	return keep.map(func(e): return e[1])


static func _priority(what: String, file: String) -> int:
	for folder in ["t:terrain/", "t:roof_terrain/", "t:rooftop/", "t:walkway/"]:
		if what.begins_with(folder):
			return 3
	if BIG_COVER.has(what) or file.begins_with("fences_jersey"):
		return 2
	if file.begins_with("trash_"):
		return 0
	return 1


static func _is_line(file: String) -> bool:
	for p in LINES:
		if file.begins_with(p):
			return true
	return false


# A wall or fence standing on one of the cell's edges (not flipped = runs along j at its i).
static func _on_edge(pr: Array, size: Vector2i) -> bool:
	var v: float = pr[2] if bool(pr[4]) else pr[1]
	var n: int = size.y if bool(pr[4]) else size.x
	return absf(v + 0.5) < 0.45 or absf(v - (n - 0.5)) < 0.45


static func get_cell(id: String) -> Dictionary:
	all_cells()
	return _by_id.get(id, {})


static func themes() -> Array:
	return THEMES.keys()


static func cells_of(theme: String, shape := "") -> Array:
	var out := []
	for c in all_cells():
		if c.theme == theme and (shape == "" or c.shape == shape):
			out.append(c)
	return out


static func shape_of(size: Vector2i) -> String:
	if size == BIG:
		return "landmark"
	if size == LI or size == LJ:
		return "long"
	return "square"


## The segments of a cell's sides: [{side, index, open}]. A 3-tile side has one segment, a
## 6-tile side two (index 0 starts at the top corner of that side).
static func segments(cell: Dictionary) -> Array:
	var out := []
	var size: Vector2i = cell.size
	for side in ["nw", "ne", "se", "sw"]:
		var length := size.y if side in ["nw", "se"] else size.x
		for k in length / 3:
			out.append({"side": side, "index": k, "open": is_open(cell, side, k)})
	return out


## The open stretches of one segment: [[from, to], ...] in tiles along it (0..3).
static func openings(cell: Dictionary, side: String, index: int) -> Array:
	var edges: Dictionary = cell.get("openings", Openings.OPENINGS.get(cell.id, {}))
	return edges.get(side + str(index), [])


static func is_open(cell: Dictionary, side: String, index: int) -> bool:
	return not openings(cell, side, index).is_empty()
