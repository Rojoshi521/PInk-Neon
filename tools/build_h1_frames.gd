extends "res://tools/henchman_rig.gd"
## godot --headless --path . --script res://tools/build_h1_frames.gd
const ART := "res://art/h1/neon/"
const BELT := [210, 579, 892, 1218, 1563]
const SHOULDER := [204, 540, 881, 1229, 1565]
const ELBOW := [199, 531, 882, 1233, 1569]
const HIP := [207, 543, 878, 1220, 1568]
const KNEE := [200, 527, 879, 1218, 1574]
const ANKLE := [197, 515, 867, 1214, 1576]


func _initialize() -> void:
	head_centers = [209,575,896,1228,1563]
	head_cut = 74
	head_scale = Vector2(1.57,1.82)
	head_base = 125
	head_top = 9
	head_width = 72
	trace_jaw = true
	sheet = load(ART + "henchman.png")
	idle_x = [224, 674, 1103, 1542, 224, 665, 1111, 1547]
	aim_x = [224, 648, 1076, 1530, 224, 666, 1107, 1552]
	fx = [Vector2(224,140), Vector2(783,135), Vector2(1257,124), Vector2(1703,125),
		Vector2(224,123), Vector2(504,125), Vector2(925,125), Vector2(1395,127)]
	art_scale = 1.055
	idle_split = 213
	aim_split = 232
	aim_ground = 425
	advance_edges = [247, 247, 247, 247, 247, 247, 247, 247]
	shoulder_width = [91, 69, 6, 64, 94]
	hip_widths = [39, 30, 7, 30, 39]
	shoulder_height = 92
	ink = Vector2(210, RIG+122)
	elbow_radius = 42
	knee_radius = 42
	ankle_radius = 32
	_bake(ART + "h1_frames.res", "aim_pistol")


func _jacket(belt: Vector2, lean: float, _t: float, _running: bool, _reacting: bool) -> void:
	var x: int = BELT[view]
	_part(Rect2(x-130, RIG+92, 260, 207), Vector2(x,RIG+269), belt, lean, Vector2(mirror,1)*0.94)
	_head(belt+Vector2(0,-117).rotated(lean),lean,view)


func _sleeve(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> void:
	var size := 0.88 if front or view in [0,4] else 0.83
	var flip := -1.0 if side == 1 and view in [0,4] else mirror
	var pivot := Vector2(SHOULDER[view], RIG+374)
	var joint := Vector2(ELBOW[view], RIG+444)
	var scale := Vector2(flip, 1) * size
	var elbow := shoulder + ((joint-pivot)*scale).rotated(a)
	var x: int = SHOULDER[view]
	_rim(elbow, 45 * size)
	_part(Rect2(x-72, RIG+317, 144, 132), pivot, shoulder, a, scale, Vector2.ZERO, joint)
	_part(Rect2(x-72, RIG+409, 144, 177), joint, elbow, b, scale, joint)


func _trousers(hip: Vector2, knee: Vector2, ankle: Vector2, turn: float, side: int) -> void:
	var flip := -1.0 if side == 1 and view in [0,4] else mirror
	var x: int = HIP[view]
	var a := Vector2(x, RIG+634)
	var b := Vector2(KNEE[view], RIG+724)
	var c := Vector2(ANKLE[view], RIG+807)
	_rim(knee, 39.5)
	_rim(ankle, 31.0)
	_part(Rect2(x-81, RIG+790, 162, 93), c, ankle, turn, Vector2(flip,1)*0.90, c)
	_segment(Rect2(x-71, RIG+599, 142, 117), a, b, hip, knee, flip, true)
	_segment(Rect2(x-71, RIG+695, 142, 125), b, c, knee, ankle, flip, false)
