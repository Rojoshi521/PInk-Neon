extends "res://scripts/photographer_sprite.gd"
## Left edge, right edge, waist X, crown, waist Y, sole. Mirror west at draw time.
const PANELS := {
	"idle":[[63,420,253,12,390,710],[496,870,697,12,390,710],[891,1244,1110,12,390,710],[1297,1641,1490,12,410,710],[1730,2095,1913,12,410,710]],
	"camera":[[88,410,259,12,390,714],[470,835,680,12,390,714],[870,1250,1085,12,390,714],[1295,1657,1486,12,406,714],[1742,2078,1930,12,407,714]],
	"rifle":[[64,368,219,18,382,698],[384,844,604,18,382,698],[848,1342,1054,18,382,698],[1343,1774,1511,18,405,698],[1806,2111,1960,18,405,698]],
	"run":[[45,414,242,16,388,710],[458,868,665,16,384,710],[884,1326,1102,16,384,710],[1345,1752,1536,16,377,710],[1790,2124,1960,14,380,710]],
	"crouch":[[15,450,241,17,465,706],[454,905,675,17,465,706],[911,1265,1070,17,465,706],[1299,1700,1496,17,465,706],[1724,2143,1936,17,465,706]]
}
const BAG := [Vector2(136,465),Vector2(140,448),Vector2(154,437),Vector2(163,437),Vector2(166,426),Vector2(202,425),Vector2(207,438),Vector2(225,440),Vector2(233,448),Vector2(233,491),Vector2(181,498),Vector2(157,499),Vector2(143,491)]

func _init():
	art = load("res://art/photographer/paparazzi.res")
	panels = PANELS
	tips = {"rifle":[Vector2(231,275),Vector2(829,244),Vector2(1337,240),Vector2(1758,238),Vector2(1960,239)]}
	lenses = [Vector2(316,133),Vector2(772,130),Vector2(1199,130),Vector2(1603,129),Vector2(2015,130)]
	alternate = "_star"
	reference = [185,867,568,7,685,1267]
	cloth = Color("3b2d35")
	flash_color = Color("ff579e")

func hem(key: String) -> float:
	return 17. if key=="run" else 31.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,16.,cloth*shadow)
	c._segment(knee,ankle,14.,Color("30242a")*shadow)
	if view()<3:
		c.draw_set_transform(knee,socket.angle_to_point(knee)-PI/2,Vector2(-which,1))
		c.draw_texture_rect_region(tex,Rect2(-9,-6,18,12),Rect2(173,509,51,36),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-15,-16,43,27),Rect2(1019,603,177,107),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _bag(key: String):
	# Follow the shoulder strap across the seam between torso and moving legs.
	var tex := texture("idle")
	var uv := PackedVector2Array()
	var vertices := PackedVector2Array()
	for pt in BAG:
		uv.append(pt/tex.get_size())
		vertices.append(pt-Vector2(185,427))
	var offset: float = {"run":[-31,-26,-9,30,32],"rifle":[-31,-28,-7,30,30],"camera":[-27,-26,0,26,26]}.get(key,[0,0,0,0,0])[view()]
	var facing: float = c.side*(-1. if view()>2 else 1.)
	var anchor := pivot()+Vector2(offset*c.side,5 if key=="run" else 10).rotated(tilt())
	c.draw_set_transform(anchor,tilt()+.09*sin(time*13.),Vector2(facing,1.)*.35)
	c.draw_colored_polygon(vertices,Color.WHITE,uv,tex)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	super.paint()
	var key := pose()
	if key=="run" or c.stride>=.1 or c.dash_extension>=.02 or c.skid>0:
		_bag(key)
