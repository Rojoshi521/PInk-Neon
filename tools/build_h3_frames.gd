extends "res://tools/henchman_rig.gd"
## godot --headless --path . --script res://tools/build_h3_frames.gd
const ART := "res://art/h3/neon/"
const BELT := [224, 562, 900, 1214, 1558]
const NECK := [223, 553, 875, 1204, 1560]
const COAT_LEFT := [158, 497, 839, 1150, 1494]
const COAT_RIGHT := [290, 629, 959, 1278, 1622]
# Register both sets of limbs to keep the wrist wrap and thigh pouch on his right.
const SHOULDER := [157,288, 496,620, 830,937, 1160,1275, 1486,1618]
const ELBOW := [148,296, 485,629, 830,942, 1154,1282, 1479,1622]
const HIP := [154,280, 494,615, 825,944, 1159,1281, 1494,1619]
const KNEE := [146,285, 480,616, 816,946, 1147,1283, 1484,1622]
const ANKLE := [141,290, 473,612, 811,941, 1145,1282, 1482,1627]


func _initialize() -> void:
	head_centers = NECK
	head_cut = 100
	head_scale = Vector2(1.20,1.41)
	head_base = 166
	head_top = 7
	head_width = 114
	sheet = load(ART + "henchman.png")
	idle_x = [248, 666, 1103, 1538, 249, 667, 1105, 1541]
	aim_x = [243, 661, 1088, 1524, 250, 669, 1110, 1541]
	fx = [Vector2(249,155), Vector2(791,152), Vector2(1267,155), Vector2(1696,155),
		Vector2(250,136), Vector2(526,153), Vector2(946,156), Vector2(1414,153)]
	art_scale = 1.07
	idle_split = 227
	aim_split = 236
	aim_ground = 431
	shoulder_width = [61, 49, 9, 48, 61]
	hip_widths = [34, 25, 5, 27, 34]
	shoulder_height = 79
	ink = Vector2(212, RIG+155)
	elbow_radius = 31
	knee_radius = 36
	ankle_radius = 29
	# This guard stops to aim. His non-looping throw sets the move duration.
	var clips := CLIPS.duplicate()
	clips.erase("advance")
	clips["throw"] = [72, 42.0, false]
	_bake(ART + "h3_frames.res", "aim_sniper", clips)


func _jacket(belt: Vector2, lean: float, t: float, running: bool, reacting: bool) -> void:
	var x: int = BELT[view]
	var waist := Vector2(x, RIG+291)
	var neck := Vector2(NECK[view], RIG+166)
	var size := Vector2(mirror, 1) * 0.92
	var pivot := belt + ((neck-waist)*size).rotated(lean)
	var nod := 0.0 if reacting else forward.x * sin(TAU*2*t-0.9) * (0.04 if running else 0.02)
	# Mask the fixed shoulder caps, and overlap the articulated hood at the collar.
	var edge: int = COAT_LEFT[view]
	_part(Rect2(edge,RIG+164,COAT_RIGHT[view]-edge,149), waist, belt, lean, size)
	_head(pivot,lean*0.7+nod,view)


func _pair_index(side: int) -> int:
	var right := side * mirror == (1 if view >= 3 else -1)
	return 2*view + (0 if right else 1)


func _sleeve(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> void:
	_draw_arm(shoulder, side, front, a, b)


func _draw_arm(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> Vector2:
	var i := _pair_index(side)
	# The rear-view pair both have wraps. Use the plain cuff from the side
	# view for the left hand in those angles.
	if i == 7 or i == 9:
		i = 5
	var scale := Vector2(mirror, 1) * (0.94 if front or view in [0,4] else 0.89)
	var x: int = SHOULDER[i]
	var pivot := Vector2(x, RIG+386)
	var joint := Vector2(ELBOW[i], RIG+448)
	var elbow := shoulder + ((joint-pivot)*scale).rotated(a)
	_rim(elbow, 33 * scale.y)
	_part(Rect2(x-50,RIG+344,100,110), pivot, shoulder, a, scale, Vector2.ZERO, joint)
	_part(Rect2(x-50,RIG+408,100,161), joint, elbow, b, scale, joint)
	return elbow + Vector2(0, 103*scale.y).rotated(b)


func _trousers(hip: Vector2, knee: Vector2, ankle: Vector2, turn: float, side: int) -> void:
	var i := _pair_index(side)
	var x: int = HIP[i]
	var a := Vector2(x, RIG+651)
	var b := Vector2(KNEE[i], RIG+730)
	var c := Vector2(ANKLE[i], RIG+803)
	_rim(knee, 35)
	_rim(ankle, 27)
	_part(Rect2(c.x-55,RIG+784,129,96), c, ankle, turn, Vector2(mirror,1)*0.92, c)
	_segment(Rect2(x-68,RIG+638,124,108), a, b, hip, knee, mirror, true)
	_segment(Rect2(b.x-55,RIG+690,110,122), b, c, knee, ankle, mirror, false)


func _move(action: String, t: float) -> void:
	if action != "throw":
		super(action, t)
		return
	# Keep the feet planted through the wind-up, release and recovery.
	var load_up := smoothstep(0.04, 0.47, t) - smoothstep(0.53, 0.75, t)
	var follow := smoothstep(0.53, 0.80, t) - smoothstep(0.81, 1.0, t)
	var lean := forward.x * (0.32*follow - 0.19*load_up)
	var belt := Vector2(forward.x * (16*follow-13*load_up), -200 + 10*load_up + 12*follow)
	var near := 1 if view >= 3 else -1
	if view != 0:
		_throw_arm(belt, lean, -near, t, load_up, follow, false)
	var stance := 0.0 if view >= 3 else 0.5
	var straight := view in [0,4]
	_leg(belt, -near, 0.5-stance, false, false, straight, 0.0)
	_leg(belt, near, stance, false, false, straight, 0.0)
	_jacket(belt, lean, t, false, true)
	if view == 0:
		_throw_arm(belt, lean, -near, t, load_up, follow, false)
	_throw_arm(belt, lean, near, t, load_up, follow, true)


func _throw_arm(belt: Vector2, lean: float, side: int, t: float, load_up: float, follow: float, front: bool) -> void:
	var shoulder := belt + Vector2(shoulder_width[view]*side*mirror, -shoulder_height).rotated(lean)
	if _pair_index(side) % 2 != 0:
		var reach := forward.x * (follow*0.65 - load_up*1.32)
		_sleeve(shoulder, side, front, reach, reach - 0.64*forward.x)
		return
	# Elbow leads the wrist. Seen head-on the arc swings outside the hood.
	var up := smoothstep(0.08, 0.50, t)
	var over := smoothstep(0.51, 0.76, t)
	var settle := smoothstep(0.75, 1.0, t)
	var sign_arc := -1.0 if view == 4 else mirror
	var wide := absf(forward.y)
	var a := 1.65*up + (3.16-1.87*wide)*over
	var b := 2.38*up + (1.93-0.95*wide)*smoothstep(0.61,0.79,t)
	a = sign_arc*lerpf(a, TAU, settle)
	b = sign_arc*lerpf(b, TAU-0.32, settle)
	effect = _draw_arm(shoulder, side, front, a, b)
	# Match the simulation's last held sample at the 72% release.
	if sample_index <= floori(.72*sample_count):
		_rim(effect, 18)
		_rim(effect, 14, Vector2(1555,RIG+110))
		_rim(effect + Vector2(-5,-5), 5, Vector2(222,RIG+239))
		_rim(effect + Vector2(-1,-11), 7, Vector2(248,887+153))
