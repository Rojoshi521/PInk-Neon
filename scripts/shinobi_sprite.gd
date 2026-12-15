extends "res://scripts/illustrated_rider.gd"
## Edges, waist X, crown, waist Y and sole. West mirrors east.
const PANELS := {
	"idle":[[129,458,293,12,390,711],[552,869,710,15,390,711],[932,1201,1080,13,390,711],[1338,1628,1479,11,390,711],[1732,2057,1895,12,390,711]],
	"rifle":[[94,392,236,11,390,709],[511,847,672,11,390,709],[911,1267,1064,14,390,709],[1359,1700,1505,13,390,709],[1795,2117,1942,11,390,709]],
	"seal":[[132,426,281,14,400,710],[537,855,711,14,400,710],[934,1222,1100,13,400,710],[1330,1622,1490,13,400,710],[1756,2046,1890,13,400,710]],
	"run":[[11,394,209,17,375,710],[395,802,590,17,375,710],[803,1291,1057,17,375,710],[1308,1760,1550,16,367,710],[1799,2171,2008,16,356,710]],
	"crouch":[[23,444,232,51,492,694],[457,856,584,45,480,694],[876,1264,990,49,480,694],[1296,1714,1444,43,480,694],[1730,2165,1929,43,480,694]]
}

func _init():
	art = load("res://art/volt/shinobi.res")
	panels = PANELS
	tips = {"rifle":[Vector2(380,291),Vector2(835,287),Vector2(1255,284),Vector2(1688,284),Vector2(2105,284)]}
	alternate = "_emperor"
	reference = [16,896,612,17,728,1269]
	cloth = Color("29232a")
	flash_color = Color("bdf900")

func pose() -> String:
	if c.dash_extension<.2 and c.shot<=0 and (c.cast_time>.025 or c.special>.025):
		return "seal"
	return super.pose()

func hem(key: String) -> float:
	return 61. if key=="run" else 70.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	c._segment(socket,knee,17.,cloth*shadow)
	c._segment(knee,ankle,12.,Color("201c27")*shadow)
	c.draw_set_transform(knee,knee.angle_to_point(ankle)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-10,2,20,17),Rect2(187,592,50,49),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-12,-12,34,23),Rect2(731,634,122,77),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _ribbon(start: Vector2,index: int,speed: float):
	var scarf := index==0
	var ink := Color("150e1b")
	var dye := Color("9672ff") if scarf else Color("db86ff")
	var wave := time*(4.+speed*5.)+index*1.8
	var pts := PackedVector2Array()
	for i in 21:
		var t := i*.05
		var length := (92. if scarf else 71.-index*6.)+speed*26.
		var fall := (49. if scarf else index*10.-12.)*(1.-speed)
		var y := t*(fall-19.*speed)+sin(t*6.-wave)*t*(11. if scarf else 6.)
		pts.append(start+Vector2(-c.side*t*(length+5.*sin(wave)),y))
	var width := 17. if scarf else 4.5
	c.draw_polyline(pts,ink,width+3.,true)
	c.draw_polyline(pts,dye,width,true)
	if scarf:
		for i in pts.size(): pts[i].y += 4.
		c.draw_polyline(pts,dye.darkened(.38),6.,true)
func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	var speed := maxf(c.stride,c.dash_extension)
	if key!="reference":
		var lean: float = [2.,17.,31.,20.,0.][view()] if key=="run" else 0.
		var neck := center+Vector2(lean*c.side,-46.).rotated(tilt())
		_ribbon(neck,0,speed)
		for i in [1,2]: _ribbon(neck+Vector2(0,-31.),i,speed)
	super.paint()
