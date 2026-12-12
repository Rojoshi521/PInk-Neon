extends SceneTree
## Bake the Photographer's 8-way player poses. Run after importing the atlas:
## godot --headless --path . --script res://tools/build_photographer_frames.gd
const ART := "res://art/photographer/neon/"
const PANEL := Vector2(1774,887)
const FEET := Vector2(280,450)
const DIR := ["s","se","e","ne","n","nw","w","sw"]
const ACTIONS := ["idle","walk","crouch","aim_pistol","aim_rifle","run_unarmed","run","run_rifle"]
# Horizontal centers and sole heights within the corresponding sheet row.
const X := [
	[260,678,1116,1542,250,662,1092,1544],
	[247,685,1124,1551,241,664,1094,1514],
	[229,662,1091,1534,234,665,1112,1561],
	[227,647,1093,1522,222,671,1116,1542],
	[226,648,1086,1520,222,649,1108,1552],
	[222,658,1102,1564,224,664,1102,1566],
	[221,646,1089,1537,227,653,1090,1546],
	[221,649,1081,1542,226,651,1097,1542],
]
const SOLE := [
	[423,423,423,423,422,422,422,422],
	[584,584,584,584,584,584,584,584],
	[418,418,418,418,418,418,418,418],
	[431,431,428,430,430,430,428,430],
	[431,431,429,431,428,428,428,428],
	[432,431,428,424,434,429,424,425],
	[431,426,428,427,424,425,410,424],
	[431,423,420,423,424,418,414,414],
]
# FX anchors travel with their corresponding pose, including on backward steps.
const LIGHTS := {
	"aim_pistol": [[230,166],[781,140],[1255,140],[1685,141],[222,147],[512,141],[951,141],[1407,142]],
	"aim_rifle": [[230,188],[804,182],[1269,182],[1685,167],[222,183],[504,173],[935,181],[1386,180]],
}
# Lower silhouette of each jacket in sheet coordinates. The articulated
# legs pass underneath. The original fully extended poses are kept for dash.
const HEM := {
	"aim_pistol": [
		[129,361,160,341,199,288,264,288,306,342,319,362],
		[542,360,568,341,625,284,706,287,737,338,764,331],
		[1008,353,1041,328,1091,337,1118,289,1152,288,1172,337],
		[1426,328,1495,344,1589,315,1608,356,1635,341],
		[112,351,153,325,221,344,291,329,327,358],
		[547,337,581,351,599,319,660,337,767,324],
		[1014,334,1046,288,1090,285,1124,332,1175,322,1211,351],
		[1439,337,1480,331,1510,292,1578,293,1624,341,1659,355],
	],
	"aim_rifle": [
		[141,370,184,298,205,281,263,281,310,356],
		[535,366,561,341,623,281,701,278,756,356],
		[1001,360,1031,318,1080,336,1106,282,1144,281,1170,350],
		[1421,335,1527,346,1599,320,1614,353,1640,345],
		[125,344,161,323,219,348,296,326,331,348],
		[537,334,580,351,594,310,673,340,752,329],
		[1021,340,1048,282,1092,280,1120,328,1176,316,1213,341],
		[1432,345,1465,324,1505,284,1580,285,1630,351,1669,349],
	],
	"run_unarmed": [
		[107,353,160,320,202,276,279,279,324,342],
		[485,339,530,298,568,305,616,265,684,277,744,296],
		[941,332,1008,296,1055,302,1102,271,1207,299],
		[1370,337,1416,310,1472,293,1551,333,1611,270,1660,275],
		[91,333,148,272,228,288,298,273,362,346],
		[538,251,584,261,625,324,682,299,737,302,808,335],
		[995,282,1061,265,1153,300,1197,279,1258,324],
		[1438,303,1518,280,1587,261,1624,276,1646,291,1661,279,1702,302,1721,308],
	],
	"run": [
		[106,335,164,310,208,272,281,274,322,334],
		[507,295,549,295,605,261,673,277,727,287],
		[935,287,979,289,1002,310,1093,263,1162,284],
		[1394,298,1448,293,1500,313,1579,308,1600,259,1680,261],
		[102,316,146,269,222,294,299,263,356,310],
		[478,240,571,245,616,311,681,267,736,268,795,291],
		[1010,270,1069,264,1168,307,1227,277,1269,302],
		[1450,279,1525,262,1597,260,1624,271,1657,282,1721,271],
	],
	"run_rifle": [
		[88,350,159,303,206,272,240,306,278,287,310,354],
		[488,316,546,276,586,274,621,266,698,284,740,301,833,279],
		[931,286,977,319,1040,298,1107,262,1177,288,1280,288],
		[1403,312,1458,299,1511,335,1600,272,1655,303,1743,295],
		[105,336,165,292,228,303,302,286,351,320],
		[466,286,553,272,598,322,655,281,692,286,781,306],
		[913,275,1015,278,1085,258,1202,301,1253,248],
		[1383,270,1466,280,1552,261,1621,285,1696,313],
	],
}

# Centers of the two hands in the unarmed sprint, in panel coordinates.
const HANDS := [
	[119,217,294,213], [557,211,792,206], [1021,210,1236,206], [1469,211,1706,206],
	[325,211,117,213], [760,209,519,201], [1188,199,963,203], [1650,199,1410,206],
]

var atlas: Texture2D
var frames := SpriteFrames.new()
var direction: int
var view: int
var sign_x: float
var forward: Vector2
var action: String
var anchor: Vector2
var origin: Vector2
var distance_scale: float
var running: bool
var moving: bool
var phase: float
var body: Vector2
var vertices := PackedVector2Array()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()


func _initialize() -> void:
	atlas = load(ART + "photographer.png")
	if not atlas or atlas.get_size() != PANEL * 3:
		push_error("Expected a 3 by 3 photographer atlas")
		quit(1)
		return
	frames.remove_animation("default")
	for d in DIR.size():
		direction = d
		view = mini(d, 8-d)
		sign_x = -1.0 if d > 4 else 1.0
		forward = Vector2.DOWN.rotated(-d * PI / 4)
		for sheet in ACTIONS.size():
			action = ACTIONS[sheet]
			anchor = Vector2(X[sheet][d], SOLE[sheet][d])
			origin = Vector2(sheet % 3, sheet / 3) * PANEL + Vector2(0, 444 if d >= 4 else 0)
			running = action.begins_with("run")
			distance_scale = .78 if action == "crouch" else 1.04
			if action == "walk":
				distance_scale = .74
			if running:
				_clip(action.replace("run", "dash"), 5, 30, false)
				_clip(action, 16, 32, true)
			elif action == "walk":
				_clip(action, 16, 26, true)
			else:
				_clip(action, 12, 5, false)
				if action != "idle":
					_clip(action + "_walk", 16, 19 if action == "crouch" else 22, true)
	var err := ResourceSaver.save(frames, ART + "player_frames.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked %d Photographer animations (%s)" % [frames.get_animation_names().size(), error_string(err)])
	quit(err)


func _clip(name: String, count: int, fps: int, steps: bool) -> void:
	var clip: String = name + "_" + DIR[direction]
	frames.add_animation(clip)
	frames.set_animation_speed(clip, fps)
	frames.set_animation_loop(clip, not name.begins_with("dash"))
	moving = steps
	for i in count:
		phase = float(i) / count
		vertices.clear()
		uvs.clear()
		indices.clear()
		_pose()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_TEX_UV] = uvs
		data[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var tex := MeshTexture.new()
		tex.base_texture = atlas
		tex.mesh = mesh
		tex.image_size = Vector2(560,480)
		if action in LIGHTS:
			var p: Array = LIGHTS[action][direction]
			tex.set_meta("effect_origin", _place(Vector2(p[0],p[1])))
		frames.add_frame(clip, tex)

# Positions in the atlas' final panel, ordered by angle and then limb.
const HIP_X := [94,244,445,600,807,961,1164,1316,1522,1678]
const KNEE_X := [88,251,433,596,794,957,1154,1319,1526,1681]
const SHOE_X := [90,248,435,589,789,951,1150,1315,1517,1681]
const SLEEVE_X := [94,250,442,603,803,962,1156,1318,1518,1679]
const PARTS := PANEL * 2


func _pose() -> void:
	var pulse := sin(TAU*phase)
	if moving:
		var lift := 13.0 if running else (4.0 if action == "crouch" else 7.0)
		body = Vector2(4.0 * pulse * forward.y, -lift * pulse * pulse)
	elif running: # dash
		body = Vector2(0, -13*sin(PI*phase))
	else:
		body = Vector2(0, -1.6*(1.0-cos(TAU*phase)))
	var near := 1 if direction <= 4 else -1
	if view == 4:
		near = -1
	if moving and action != "crouch":
		if action == "walk" and view != 0:
			_arm(-near)
		var pelvis := body + Vector2(0, -154 if running else -164)
		_oval(pelvis,Vector2(47+19*absf(forward.y),42),Vector2(94,94))
		_oval(pelvis,Vector2(43+19*absf(forward.y),38),Vector2(88,135))
		_leg(-near)
		_leg(near)
	_panel()
	if action == "walk":
		if view == 0:
			_arm(-near)
		_arm(near)


# Both planted feet move back at ground speed. At toe-off the trailing leg
# folds under the hip, then reaches forward with a level sole for contact.
func _leg(side: int) -> void:
	var t := fposmod(phase + (.5 if side < 0 else 0.0), 1.0)
	var contact := .33 if running else .5
	var swing := maxf(0,(t-contact)/(1-contact))
	var reach := 107.0 if running else (77.0 if action == "walk" else 46.0)
	var travel := reach * (1-2*t/contact) if t < contact else -reach*cos(PI*swing)
	var lift := sin(PI*swing) * (70 if running else 25)
	var spread := 32.0 if action == "walk" or running else 42.0
	var hip_y := -154.0 if running else -164.0
	var hip := Vector2(-side*spread*forward.y, hip_y) + body
	var ankle := Vector2(-side*(spread+6)*forward.y + forward.x*travel, -54-lift + travel*forward.y*.25)
	var turn := forward.x * sin(TAU*swing) * (.69 if running else .25)
	var span := Vector2(travel, -54-lift-hip.y)
	var length := 73.0 if running else 65.0
	var bend := sqrt(maxf(0.0, length*length - span.length_squared()*.25))
	var knee := (hip+ankle)*.5 + Vector2(forward.x*span.y,-span.x*absf(forward.x)).normalized()*bend*absf(forward.x)
	knee.x -= side * forward.y * (5+lift*.12)
	var i := 2*view + (0 if side == 1 else 1)
	var a := Vector2(HIP_X[i],143)
	var b := Vector2(KNEE_X[i],246)
	var c := Vector2(SHOE_X[i],350)
	_oval(hip,Vector2.ONE*34,Vector2(94,94))
	_oval(knee,Vector2.ONE*40,Vector2(94,94))
	_oval(knee,Vector2.ONE*35,Vector2(88,135))
	_oval(ankle,Vector2.ONE*26,Vector2(94,94))
	_piece(a,b-a,hip,knee-hip, .55, 53, 0, 49)
	_piece(b,c-b,knee,ankle-knee, .55, 49, 0, 10)
	_piece(c,Vector2.DOWN*115,ankle,Vector2.DOWN.rotated(turn)*56, .59, 19, 0, 0)


func _arm(side: int) -> void:
	var i := 2*view + (0 if side == 1 else 1)
	var s := Vector2(SLEEVE_X[i],613)
	var e := Vector2(SLEEVE_X[i],700)
	var swing := side*cos(TAU*phase-.16)
	var offset := -side*forward.y
	var seam: float = [60,49,8,39,56][view]
	var shoulder := body + Vector2(-side * (seam if view < 3 else -seam), -238)
	var elbow := shoulder + Vector2(offset*13+forward.x*(-26*swing-6),50)
	var hand := elbow + Vector2(forward.x*(13-42*swing)-offset*(12-10*swing),59-15*absf(swing)+9*forward.y*swing)
	_oval(elbow,Vector2.ONE*30,Vector2(94,94))
	_piece(s,e-s,shoulder,elbow-shoulder,.55,48,0,51)
	_piece(e,Vector2.DOWN*145,elbow,hand-elbow,.55,55,0,0)


# Underpaint joints with ink or fabric from the same sheet.
func _oval(at: Vector2, radii: Vector2, swatch: Vector2) -> void:
	var first := vertices.size()
	for j in 20:
		vertices.append(FEET + at + radii*Vector2.from_angle(TAU*j/20))
		uvs.append((PARTS+swatch)/atlas.get_size())
	for j in range(1,19):
		indices.append_array(PackedInt32Array([first,first+j,first+j+1]))


# Rigid limb sections with round overlapping ends. Their shared pivots
# let a toe, knee or elbow rotate without distorting the adjacent joint.
func _piece(a: Vector2, axis: Vector2, p: Vector2, span: Vector2, width: float,
		cap: int, before: int, after: int) -> void:
	var shoe := a.y == 350
	var half := 71 if a.y > 500 else 76
	var left := -half
	var right := 101 if shoe and view in [1,2,3] else half
	if shoe and view in [1,2,3]:
		left = -61
	var length := axis.y
	var outline := PackedVector2Array()
	if before > 0:
		outline.append(Vector2(left,-before))
		outline.append(Vector2(right,-before))
	else:
		outline.append(Vector2(left,13))
		for j in 11:
			outline.append(Vector2.from_angle(PI+j*PI/10)*cap)
		outline.append(Vector2(right,13))
	if after > 0:
		outline.append(Vector2(right,length-13))
		for j in 11:
			outline.append(Vector2(axis.x,length)+Vector2.from_angle(j*PI/10)*after)
		outline.append(Vector2(left,length-13))
	else:
		outline.append(Vector2(right,length+2))
		outline.append(Vector2(left,length+2))
	var scale := Vector2(width*sign_x,clampf(span.length()/length,.36,.81))
	var rotation := (axis*scale).angle_to(span)
	var first := vertices.size()
	for uv in outline:
		vertices.append(FEET + p + (uv*scale).rotated(rotation))
		uvs.append((PARTS + a + uv) / atlas.get_size())
	for idx in Geometry2D.triangulate_polygon(outline):
		indices.append(first+idx)


# Moving cloth and camera follow the torso with their own delays. Keep the
# face, hands and contact foot stable. Only the loose ends catch the wind.
func _place(p: Vector2) -> Vector2:
	var pos := (p - anchor) * distance_scale
	var angle := phase * TAU
	var depth := absf(forward.y)
	var x := pos.x
	var y := p.y * (.71 if action == "walk" else 1.0)
	var side := smoothstep(46,116,absf(x))
	var hair := (1-smoothstep(110,163,y)) * maxf(side,1-smoothstep(30,75,y))
	var hem := smoothstep(215,320,y) * side
	var accessory := (1-smoothstep(36,78,absf(y-237))) * (1-smoothstep(58,105,absf(x)))
	if not moving:
		var weight := 1.0 - smoothstep(274,389,y)
		pos += body * (1.0 if running else weight)
		if not running:
			hem *= 1-smoothstep(333,380,y)
	else:
		pos += body
		if action == "run_unarmed":
			var hands: Array = HANDS[direction]
			var pump := Vector2(14*sign_x, 13) * cos(angle-.25)
			for i in [0, 2]:
				var d := p.distance_to(Vector2(hands[i],hands[i+1]))
				pos += pump * (1.0 - smoothstep(25,89,d))
				pump = -pump
		if action == "crouch":
			var left := 1.0-smoothstep(-18,18,x)
			var step := lerpf(-1,1,left) * cos(angle)
			var toe := smoothstep(309,389,y)
			pos += (Vector2(forward.x*22*step, forward.y*step*6-10*maxf(0,sin(angle)*(2*left-1))) - body)*toe
			hem = 0
	if action == "crouch":
		hem = 0
		accessory = 0
	var beat := angle*(2 if moving else 1)
	var energy := (1.55 if running else 1.0) if moving else (2.1 if running else .32)
	var wind := -forward.x if absf(forward.x) > .1 else .35
	pos += Vector2(wind*4*sin(beat-.95), 5*cos(beat-.75))*hair*energy
	pos += Vector2(5*signf(x)*cos(beat-1.3),6*sin(beat-.9))*hem*energy
	pos += Vector2(4*sin(angle)*depth,4*cos(beat-.6))*accessory*energy
	return pos

func _panel() -> void:
	var col := direction % 4
	var left := floorf(col * PANEL.x/4) + 3
	var right := floorf((col+1) * PANEL.x/4) - 3
	var bottom := 441.0
	var edge: Array = []
	if moving and action in HEM:
		edge = HEM[action][direction]
		bottom = edge[1]
	var contour := [left,bottom] + edge
	contour.append_array([right,contour[-1]])
	# Each vertical strip ends on the coat outline. Use extra vertices at
	# the curl tips and cuffs so motion there leaves her face unaffected.
	var first := vertices.size()
	const ROWS := 15
	for k in range(2,contour.size(),2):
		var a := Vector2(contour[k-2],contour[k-1])
		var b := Vector2(contour[k],contour[k+1])
		var n := ceili((b.x-a.x)/32)
		for j in range(0 if k == 2 else 1,n+1):
			var stop := a.lerp(b,float(j)/n)
			for r in ROWS+1:
				var p := Vector2(stop.x,lerpf(2,stop.y,float(r)/ROWS))
				var i := vertices.size()
				vertices.append(FEET + _place(p))
				uvs.append((origin + p) / atlas.get_size())
				if r > 0 and i > first + ROWS+1:
					var prev := i-ROWS-1
					indices.append_array(PackedInt32Array([prev-1,i-1,i,prev-1,i,prev]))
