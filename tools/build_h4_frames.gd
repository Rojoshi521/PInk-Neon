extends "res://tools/henchman_rig.gd"
## godot --headless --path . --script res://tools/build_h4_frames.gd
const ART := "res://art/h4/neon/"
const BELT := [222, 574, 891, 1216, 1556]
const NECK := [222, 573, 893, 1219, 1556]
const SHOULDER := [148,297, 489,632, 823,947, 1142,1280, 1474,1631]
const ELBOW := [141,300, 482,637, 820,953, 1136,1284, 1463,1642]
const HIP := [147,281, 482,617, 810,949, 1146,1278, 1483,1627]
const KNEE := [141,282, 477,620, 808,949, 1139,1278, 1479,1632]
const ANKLE := [136,286, 468,618, 803,948, 1141,1277, 1477,1632]


func _initialize() -> void:
	head_centers = NECK
	head_cut = 72
	head_scale = Vector2(1.57,1.83)
	head_base = 125
	head_top = 5
	head_width = 72
	trace_jaw = true
	sheet = load(ART + "henchman.png")
	idle_x = [234, 672, 1097, 1549, 234, 666, 1105, 1546]
	aim_x = [225, 649, 1078, 1523, 224, 669, 1130, 1555]
	fx = [Vector2(272,165), Vector2(799,149), Vector2(1264,151), Vector2(1700,141),
		Vector2(224,139), Vector2(496,138), Vector2(953,148), Vector2(1401,146)]
	art_scale = 1.065
	idle_split = 207
	idle_ground = 426
	aim_split = 225
	aim_ground = 431
	shoulder_width = [81, 65, 14, 64, 79]
	hip_widths = [40, 30, 7, 32, 40]
	shoulder_height = 87
	ink = Vector2(212,RIG+154)
	elbow_radius = 36
	knee_radius = 40
	ankle_radius = 30
	# Preserve the original duration. The AI derives roll travel from this clip.
	var clips := CLIPS.duplicate()
	clips.erase("advance")
	clips["roll"] = [60, 66.0, false]
	_bake(ART + "h4_frames.res", "aim_launcher", clips)


func _jacket(belt: Vector2, lean: float, t: float, running: bool, reacting: bool) -> void:
	var nod := 0.0 if reacting else forward.x * sin(TAU*2*t-0.6) * (0.032 if running else 0.014)
	_body(belt, lean, lean*0.72+nod, view, 1.0)


func _body(belt: Vector2, lean: float, nod: float, column: int, length: float) -> void:
	var x: int = BELT[column]
	var waist := Vector2(x, RIG+281)
	var neck := Vector2(NECK[column], RIG+124)
	var scale := Vector2(mirror,length)*0.91
	var pivot := belt + ((neck-waist)*scale).rotated(lean)
	_part(Rect2(x-116,RIG+114,232,198), waist, belt, lean, scale)
	_head(pivot+Vector2(0,(30 if column >= 3 else 21)*length).rotated(lean),nod,column)


# Each pair is ordered pouch side, plain side. Keep them on their anatomical
# sides through the turn, including when using the mirrored columns.
func _index(side: int) -> int:
	return 2*view + (0 if side*mirror == (1 if view >= 3 else -1) else 1)


func _sleeve(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> void:
	var i := _index(side)
	var size := 0.9 if front or view in [0,4] else 0.86
	var elbow := shoulder + (Vector2(ELBOW[i]-SHOULDER[i],67)*Vector2(mirror,1)*size).rotated(a)
	_arm_parts(i, shoulder, elbow, a, b, size, size)


func _arm_parts(i: int, shoulder: Vector2, elbow: Vector2, a: float, b: float, upper: float, lower: float) -> void:
	var x: int = SHOULDER[i]
	var pivot := Vector2(x,RIG+383)
	var joint := Vector2(ELBOW[i],RIG+450)
	_rim(elbow, 34)
	_part(Rect2(x-58,RIG+325,116,140), pivot, shoulder, a, Vector2(mirror*0.9,upper), Vector2.ZERO, joint)
	_part(Rect2(x-58,RIG+405,116,176), joint, elbow, b, Vector2(mirror*0.9,lower), joint)


func _trousers(hip: Vector2, knee: Vector2, ankle: Vector2, turn: float, side: int) -> void:
	var i := _index(side)
	var a := Vector2(HIP[i],RIG+641)
	var b := Vector2(KNEE[i],RIG+731)
	var c := Vector2(ANKLE[i],RIG+804)
	_rim(hip, 31)
	_rim(knee, 37)
	_rim(ankle, 28)
	_part(Rect2(c.x-60,RIG+784,139,97), c, ankle, turn, Vector2(mirror,1)*0.89, c)
	_segment(Rect2(a.x-60,RIG+602,120,141), a, b, hip, knee, mirror, true)
	_segment(Rect2(b.x-57,RIG+688,114,125), b, c, knee, ankle, mirror, false)


# Side-view roll keys in local artwork pixels. The first two columns give the
# belt position. Next are body pitch, both ankle offsets, wrist offset from the
# shoulder and boot angle. Contact and recovery stay outside the travel window.
const ROLL := [
	[0,-204,   3, -34,145,  34,145,   8,132,   0],
	[-5,-199,  6, -29,140,  39,140,  17,129,   0],
	[-15,-182,15, -19,123,  49,123,  32,107,   0],
	[-24,-161,27, -10,102,  58,102,  62, 72,   0],
	[-26,-143,40, -35, 84,  61, 84,  94, 75,   0],
	[-42,-139,56,-104, 80,  10, 80,  92, 98,  19],
	[-58,-148,74,-141, 25, -64, 76,  56,121,  44],
	[-62,-168,98,-138,-48,-107, 10,  31,119,  78],
	[-43,-204,132,-86,-58, -80,-12, -39, 91, 117],
	[ -4,-215,171,-19,-91, -57,-45, -86, 29, 161],
	[ 42,-199,210, 50,-80,   8,-69,-102,-14,205],
	[ 54,-153,239, 87,-42,  61,-68, -45,-89,245],
	[ 33,-105,264,111,-18, 116,-44,  57,-99,295],
	[  2, -72,292,119,  7, 140, 11, 116,-63,329],
	[-29, -77,332, 76, 18, 112, 18, 129,-23,352],
	[-48, -96,366, 36, 37,  88, 37, 130,  1,360],
	[-30,-124,389, 12, 65,  70, 65, 115, 25,360],
	[-21,-155,384,-11, 96,  55, 96,  89, 64,360],
	[-10,-188,373,-24,129,  44,129,  57,101,360],
	[  0,-204,363,-34,145,  34,145,  12,132,360],
]


# Forward travel is compressed in depth in the game's elevated view.
func _project(p: Vector2, lateral: float) -> Vector2:
	return Vector2(p.x*forward.x + lateral*forward.y, p.y + p.x*forward.y*0.34)


func _bend(span: Vector2, length: float) -> Vector2:
	var height := sqrt(maxf(0, length*length-span.length_squared()*0.25))
	return span*0.5 + Vector2(span.y,-span.x).normalized()*height


func _move(action: String, t: float) -> void:
	if action != "roll":
		super(action,t)
		return
	# The angles are already unwrapped across the somersault.
	var sample := t*(ROLL.size()-1)
	var a := mini(floori(sample),ROLL.size()-2)
	var k := PackedFloat32Array()
	for axis in ROLL[a].size():
		k.append(cubic_interpolate(ROLL[a][axis],ROLL[a+1][axis],
			ROLL[maxi(0,a-1)][axis],ROLL[mini(ROLL.size()-1,a+2)][axis],sample-a))
	var belt := Vector2(k[0], k[1])
	var pitch := deg_to_rad(k[2])
	var spine := Vector2.UP.rotated(pitch)
	# Allow for the larger head while inverted, keeping the boot contacts intact.
	belt.y -= 92.0 * pow(maxf(0,spine.y),2)
	var tuck := smoothstep(0.18,0.44,t) - smoothstep(0.65,0.88,t)
	var shoulder := belt + spine*91
	var body_center := belt + spine*66
	# Switch the visible side of the jacket as he rolls over his shoulder.
	var column := 4-view if cos(pitch) < 0.0 else view
	if view in [1,3] and absf(cos(pitch)) < 0.4:
		column = 2
	var neck := _project(spine, sin(pitch)*0.24*absf(forward.y))
	var tilt := Vector2.UP.angle_to(neck)
	var nod := tilt + 1.02*tuck*forward.x
	var length := clampf(neck.length(),0.46,1.0)
	var layers := []
	layers.append([body_center.x*forward.y, _body.bind(_project(belt,0), tilt, nod, column, length)])
	for side: int in [-1,1]:
		var right := side == -1
		var ankle := Vector2(k[3],k[4]) if right else Vector2(k[5],k[6])
		var knee := _bend(ankle, 81)
		var hip := _project(belt,side*36)
		var boot := _project(belt+ankle,side*44)
		var pad := _project(belt+knee,side*46)
		var angle := deg_to_rad(k[9])
		var turn := atan2(sin(angle)*forward.x,cos(angle))
		var index := side*int(mirror)*(1 if view < 3 else -1)
		var depth := (belt.x+knee.x)*forward.y - side*42*forward.x
		layers.append([depth, _trousers.bind(hip,pad,boot,turn,index)])
		var wrist := Vector2(k[7],k[8]) + Vector2(19,-15)*side*tuck
		var elbow := _bend(wrist, 68)
		var start := _project(shoulder, side*73)
		var joint := _project(shoulder+elbow, side*89)
		var end := _project(shoulder+wrist, side*(72-30*tuck))
		# Follow the visible sleeve seam on the turning jacket. Ease the
		# correction out along the arm, keeping his hand close to the floor.
		if side * forward.x < -0.5:
			var seam: float = [-66, -16, 50][column - 1]
			var socket := _project(belt,0) + Vector2(seam * mirror, -86*length).rotated(tilt)
			joint += (socket - start) * 0.54
			start = socket
		var upper := joint-start
		var lower := end-joint
		depth = (shoulder.x+elbow.x)*forward.y - side*80*forward.x
		layers.append([depth, _arm_parts.bind(_index(index),start,joint,Vector2.DOWN.angle_to(upper),
			Vector2.DOWN.angle_to(lower),clampf(upper.length()/67,0.52,1.04),clampf(lower.length()/85,0.48,1.0))])
	layers.sort_custom(func(a,b): return a[0] < b[0])
	for layer in layers:
		layer[1].call()
