extends "res://scripts/elite_rig.gd"
# Cut around the two hip pivots so the front and back legs can gallop independently.
const BODY := [Vector2(1209,846),Vector2(1209,647),Vector2(1522,647),Vector2(1522,839),
	Vector2(1452,839),Vector2(1420,844),Vector2(1390,855),Vector2(1374,874),
	Vector2(1330,856),Vector2(1277,844)]
const HIND := [Vector2(1185,853),Vector2(1237,853),Vector2(1263,802),Vector2(1320,802),
	Vector2(1334,872),Vector2(1340,993),Vector2(1185,993)]
const FRONT := [Vector2(1355,993),Vector2(1355,875),Vector2(1383,849),Vector2(1385,807),
	Vector2(1462,807),Vector2(1467,993)]
var flash := 0.0


func _init() -> void:
	sheet = preload("res://art/contractor/contractor.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	gait = move_toward(gait,1 if actor.velocity.length() > 1 else 0,dt*15)
	stride += dt*gait*24
	flash = .5+.5*sin(clock*38) if actor.armed else 0
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _piece(points: Array, pivot: Vector2, turn: float, bob: float) -> void:
	var ratio := Vector2(mirror*(.23+.10*forward.x),.292)
	var offset := (pivot-Vector2(1350,982))*ratio
	draw_set_transform(offset+Vector2(0,bob),turn*mirror,ratio)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	for pt in points:
		vertices.append(pt-pivot)
		uv.append(pt/sheet.get_size())
	draw_polygon(vertices,PackedColorArray([Color.WHITE.lerp(Color(2,.42,.38),flash)]),uv,sheet)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"flash"]

func _draw_pose() -> void:
	var bob := -absf(sin(stride))*gait*6+flash*3
	_piece(BODY,Vector2(1350,838),gait*.055*sin(stride),bob)
	_piece(HIND,Vector2(1278,848),gait*.48*cos(stride),bob)
	_piece(FRONT,Vector2(1406,836),-gait*.48*cos(stride),bob)
