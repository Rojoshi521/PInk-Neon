extends "res://tools/henchman_rig.gd"
## godot --headless --path . --script res://tools/build_h2_frames.gd
const ART := "res://art/h2/neon/"
const BELT := [218, 570, 901, 1229, 1575]
const NECK := [216, 568, 897, 1225, 1576]
# Each view has a pair of different sleeves and trouser legs. Keep
# the wrist wrap and cargo pocket together as he turns.
const SHOULDER := [145,281, 490,614, 824,940, 1159,1277, 1496,1641]
const ELBOW := [139,288, 481,619, 818,942, 1150,1282, 1489,1648]
const HIP := [148,267, 499,606, 825,945, 1162,1286, 1508,1630]
const KNEE := [142,273, 486,611, 818,944, 1151,1286, 1496,1635]
# The space between the toes varies across views.
const BOOT_LEFT := [83, 224, 430, 557, 761, 895, 1097, 1232, 1440, 1581]
const BOOT_RIGHT := [191, 335, 549, 687, 891, 1027, 1211, 1354, 1552, 1693]
const ANKLE := [137,275, 479,608, 810,942, 1147,1284, 1496,1637]


func _initialize() -> void:
	head_centers = NECK
	head_cut = 108
	head_scale = Vector2(1.19,1.32)
	head_base = 163
	head_top = 3
	head_width = 119
	sheet = load(ART + "henchman.png")
	idle_x = [224, 675, 1110, 1562, 224, 659, 1108, 1546]
	aim_x = [224, 676, 1119, 1553, 224, 666, 1103, 1546]
	fx = [Vector2(280,181), Vector2(784,167), Vector2(1246,173), Vector2(1677,171),
		Vector2(224,170), Vector2(538,164), Vector2(978,173), Vector2(1431,175)]
	art_scale = 1.08
	idle_split = 229
	aim_split = 245
	aim_ground = 430
	# Stop at the waistband, above the stationary trouser pockets.
	advance_edges = [250, 245, 244, 249, 251, 249, 244, 246]
	shoulder_width = [62, 50, 5, 49, 65]
	hip_widths = [36, 26, 6, 26, 36]
	shoulder_height = 75
	ink = Vector2(214, RIG+169)
	elbow_radius = 33
	knee_radius = 37
	ankle_radius = 31
	_bake(ART + "h2_frames.res", "aim_uzi")


func _jacket(belt: Vector2, lean: float, t: float, running: bool, reacting: bool) -> void:
	var x: int = BELT[view]
	var waist := Vector2(x, RIG + 299)
	var neck := Vector2(NECK[view], RIG + 163)
	var size := Vector2(mirror, 1) * 0.87
	var pivot := belt + ((neck-waist) * size).rotated(lean)
	# Stabilize the head against his forward lean. The ponytail follows
	# the nod a fraction of a stride after foot contact.
	var nod := 0.0
	if not reacting:
		nod = forward.x * sin(TAU*2*t - 0.8) * (0.035 if running else 0.018) - lean*0.32
	_part(Rect2(x-134, RIG+156, 268, 182), waist, belt, lean, size)
	_head(pivot,lean+nod,view)
	# Hang the pink ID from the buckle, pivoting independently of the hips.
	if view < 3:
		var ring := belt + (Vector2([1, 16, 30][view] * mirror, 17) * 0.87).rotated(lean)
		var swing := 0.0 if reacting else sin(TAU*t - 0.35) * (0.29 if running else 0.15)
		_tag(ring, lean + swing)


func _tag(ring: Vector2, angle: float) -> void:
	_part(Rect2(211,248,30,39), Vector2(226,248), ring, angle, Vector2.ONE*0.94)


func _advance(belt: Vector2, t: float) -> void:
	super(belt, t)
	if view <= 1:
		var ring := belt + Vector2(3.0 if view == 0 else 9.0 * mirror + 1, 3)
		_tag(ring, sin(TAU*t - 0.35) * 0.13)


func _pair_index(side: int) -> int:
	var right := side * mirror == (1 if view >= 3 else -1)
	return 2*view + (0 if right else 1)


func _sleeve(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> void:
	var i := _pair_index(side)
	var scale := Vector2(mirror, 1) * (0.92 if front or view in [0,4] else 0.87)
	var pivot := Vector2(SHOULDER[i], RIG+397)
	var joint := Vector2(ELBOW[i], RIG+451)
	var elbow := shoulder + ((joint-pivot)*scale).rotated(a)
	var x: int = SHOULDER[i]
	_rim(elbow, 36 * scale.y)
	_part(Rect2(x-57, RIG+353, 114, 104), pivot, shoulder, a, scale, Vector2.ZERO, joint)
	_part(Rect2(x-57, RIG+410, 114, 176), joint, elbow, b, scale, joint)


func _trousers(hip: Vector2, knee: Vector2, ankle: Vector2, turn: float, side: int) -> void:
	var i := _pair_index(side)
	var x: int = HIP[i]
	var a := Vector2(x, RIG+654)
	var b := Vector2(KNEE[i], RIG+730)
	var c := Vector2(ANKLE[i], RIG+808)
	_rim(knee, 36.5)
	_rim(ankle, 30.0)
	_part(Rect2(BOOT_LEFT[i], RIG+791, BOOT_RIGHT[i]-BOOT_LEFT[i], 91), c, ankle, turn, Vector2(mirror,1)*0.91, c)
	_segment(Rect2(x-61, RIG+620, 122, 113), a, b, hip, knee, mirror, true)
	_segment(Rect2(x-61, RIG+696, 122, 120), b, c, knee, ankle, mirror, false)
