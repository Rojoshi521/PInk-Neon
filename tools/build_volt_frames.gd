extends "res://tools/player_rig.gd"
## godot --headless --path . --script res://tools/build_volt_frames.gd
const ART := "res://art/volt/neon/volt"

# Anchor at the feet, or below the belt for the sleeveless walk panel.
# Panel order is the same as ACTIONS in player_rig, angles start facing south.
const X := [
	[234,673,1114,1550,226,659,1081,1541],
	[238,679,1122,1575,226,661,1100,1543],
	[228,667,1100,1546,238,667,1109,1556],
	[231,666,1109,1544,224,662,1104,1545],
	[230,670,1107,1542,220,666,1100,1540],
	[225,663,1094,1550,222,653,1111,1558],
	[218,650,1088,1532,219,659,1104,1552],
	[212,640,1091,1537,220,648,1109,1552],
]
const SOLE := [
	[424,423,424,425,423,422,423,423],
	[573,573,573,573,573,573,573,573],
	[425,424,425,423,408,407,412,412],
	[429,429,429,429,429,429,429,430],
	[421,422,422,421,418,417,417,418],
	[431,430,427,412,429,425,426,429],
	[437,432,427,428,431,425,424,429],
	[435,435,434,413,426,405,426,426],
]

# Each flash is attached to the corresponding animated frame.
const LIGHTS := {
	"aim_pistol": [[239,186],[779,173],[1243,178],[1679,165],[223,151],[541,165],[968,171],[1434,170]],
	"aim_rifle": [[240,204],[810,194],[1259,194],[1700,193],[220,151],[515,184],[946,185],[1410,184]],
}

# Trace the split coat and the slanted belt. The upper legs move behind
# this outline. Dashes keep the original drawing with both feet extended.
const HEM = preload("res://scripts/rider_hems.gd").VOLT

const HANDS := [
	[121,232,282,241], [531,235,765,215], [995,226,1207,209], [1455,230,1663,199],
	[303,214,114,234], [750,220,537,187], [1214,220,981,203], [1672,194,1449,204],
]


func _initialize() -> void:
	shoulder_seams = [63,51,7,42,55]
	shoulder_height = 227
	shoe_length = 119
	sleeve_length = 163
	_bake(ART, X, SOLE, LIGHTS, HEM, HANDS)


func _scale_for_pose() -> float:
	match action:
		"walk": return .76
		"crouch": return .83
		"aim_pistol": return 1.02
		"run", "run_rifle", "run_unarmed": return 1.0
	return 1.04


# His right eye is behind the lens. Register its dark silhouette separately so
# the lime tint never washes it out at gameplay scale. Each row gives the
# center in panel space, width, height and tilt for S, SE, E and SW.
const LENS := {
	"idle": [[218,129,10,18,0], [675,129,10,18,0], [1144,128,9,17,0], [1501,124,7,15,-3]],
	"walk": [[220,175,12,23,0], [685,174,12,23,0], [1173,174,11,22,0], [1497,168,10,21,-3]],
	"crouch": [[237,223,11,20,0], [702,221,11,20,1], [1182,214,9,19,3], [1476,219,8,18,-4]],
	"aim_pistol": [[218,134,9,16,0], [669,134,9,16,0], [1143,133,8,16,0], [1520,136,7,15,-2]],
	"aim_rifle": [[219,133,9,16,0], [670,133,9,16,0], [1132,132,8,16,0], [1520,128,7,15,-2]],
	"run_unarmed": [[218,161,11,19,3], [698,158,10,19,7], [1183,148,9,19,9], [1473,157,7,16,-9]],
	"run": [[214,154,10,16,1], [703,153,10,16,6], [1184,150,8,15,10], [1449,152,8,16,-7]],
	"run_rifle": [[216,159,11,19,0], [696,151,10,19,2], [1189,151,9,19,4], [1450,156,8,16,-5]],
}


func _pose() -> void:
	super()
	if direction not in [0,1,2,7]:
		return
	var lens: Array = LENS[action][3 if direction == 7 else direction]
	var eye := Vector2(lens[0], lens[1])
	var w: float = lens[2] * .5
	var h: float = lens[3] * .5
	var tilt := deg_to_rad(lens[4])
	# A brief moving reflection along the outer edge, below the eyebrow.
	if action == "idle" and direction != 7 and phase >= .5 and phase < .75:
		var x := -13.0 + (phase - .5) * 26
		var center := eye + Vector2(x, 0)
		_detail(center, [Vector2(1,-5), Vector2(4,-5), Vector2(-1,5), Vector2(-4,5)],
				Vector2(223,146))
	var points := [Vector2(-w,-h), Vector2(w,-h), Vector2(w,h-2),
			Vector2(w-2,h), Vector2(2-w,h), Vector2(-w,h-2)]
	for i in points.size():
		points[i] = points[i].rotated(tilt)
	_detail(eye, points, PARTS + ink)


func _detail(center: Vector2, points: Array, swatch: Vector2) -> void:
	var first := vertices.size()
	for p in points:
		vertices.append(FEET + _place(center + p))
		uvs.append(swatch / atlas.get_size())
	for i in range(1,points.size()-1):
		indices.append_array(PackedInt32Array([first,first+i,first+i+1]))
