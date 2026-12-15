extends "res://tools/player_rig.gd"
## Bake Snapshot's 8-way player poses. Run after importing the atlas:
## godot --headless --path . --script res://tools/build_photographer_frames.gd
const ART := "res://art/photographer/neon/photographer"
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
const HEM = preload("res://scripts/rider_hems.gd").PHOTOGRAPHER

# Centers of the two hands in the unarmed sprint, in panel coordinates.
const HANDS := [
	[119,217,294,213], [557,211,792,206], [1021,210,1236,206], [1469,211,1706,206],
	[325,211,117,213], [760,209,519,201], [1188,199,963,203], [1650,199,1410,206],
]


func _initialize() -> void:
	_bake(ART, X, SOLE, LIGHTS, HEM, HANDS)
