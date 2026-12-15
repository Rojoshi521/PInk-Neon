extends "res://scripts/illustrated_rider.gd"
## Left, right, waist X, crown, waist Y, sole. Mirror west at draw time.
const PANELS := {
	"idle":[[43,420,247,13,378,710],[470,880,709,12,378,710],[893,1231,1121,11,378,710],[1295,1672,1518,11,378,710],[1748,2110,1928,11,378,710]],
	"seal":[[30,418,236,14,379,709],[474,892,707,14,379,709],[902,1256,1112,14,379,709],[1324,1672,1519,16,379,709],[1767,2142,1950,15,379,709]],
	"rifle":[[22,380,217,16,374,703],[434,857,655,15,374,703],[865,1292,1080,14,374,703],[1300,1735,1511,14,374,703],[1782,2128,1950,16,374,703]],
	"run":[[24,401,220,15,378,712],[416,847,657,15,378,712],[848,1316,1100,12,378,701],[1317,1748,1550,17,374,671],[1775,2151,1955,15,378,712]],
	"crouch":[[6,414,239,31,458,696],[421,858,648,30,458,696],[859,1284,1080,26,458,696],[1309,1729,1510,26,458,696],[1762,2165,1951,31,458,696]]
}

func _init():
	art = load("res://art/volt/dragon.res")
	panels = PANELS
	tips = {"rifle":[Vector2(366,309),Vector2(844,301),Vector2(1280,299),Vector2(1722,301),Vector2(1950,300)]}
	alternate = "_eternal"
	reference = [66,910,628,9,693,1272]
	cloth = Color("382c34")
	flash_color = Color("bafa19")

func pose() -> String:
	if c.dash_extension<.2 and c.shot<=0 and (c.cast_time>.025 or c.special>.025):
		return "seal"
	return super.pose()

func hem(key: String) -> float:
	if key=="run": return 44. if c.dash_extension>.15 else 76.
	return 105.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,19.,cloth*shadow)
	c._segment(knee,ankle,12.,Color("231e28")*shadow)
	c.draw_set_transform(knee,knee.angle_to_point(ankle)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-12,-3,24,27),Rect2(138,583,76,70),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-13,-12,40,22),Rect2(1032,638,159,72),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _tail(center: Vector2,speed: float):
	var start := center+Vector2(0,10)
	var green := Color("0086b2")
	var glow := Color("51ffed")
	var ink := Color("120e18")
	var wave := time*(3.+speed*2.)
	var last := start
	var heading := 0.
	# Curl the end upward at rest and unfurl from the root during acceleration.
	for i in 8:
		var t := (i+1.)/8.
		var a := t*PI*.73
		var x := lerpf(87.*sin(a*.77),99.*t,speed)
		var y := lerpf(28.*sin(a*1.42),-22.*t,speed)+t*7.*sin(wave-a*2.)
		var pt := start+Vector2(-c.side*x,y)
		var length := last.distance_to(pt)
		heading = last.angle_to_point(pt)
		var w := 10.-i*.72
		c.draw_set_transform(last,heading)
		var plate := PackedVector2Array([Vector2(-3,-w),Vector2(length+3,-w*.68),Vector2(length,0),Vector2(length+3,w*.72),Vector2(-3,w),Vector2(0,0),Vector2(-3,-w)])
		c.draw_colored_polygon(plate,green)
		c.draw_colored_polygon(PackedVector2Array([plate[0],plate[1],plate[2],plate[5]]),green.darkened(.45))
		c.draw_line(Vector2.ZERO,Vector2(length,0),glow,2.,true)
		c.draw_polyline(plate,ink,1.7,true)
		last = pt
	c.draw_set_transform(last,heading)
	var tip := PackedVector2Array([Vector2(-3,-7),Vector2(9,-6),Vector2(23,2),Vector2(7,3),Vector2(-3,7),Vector2.ZERO,Vector2(-3,-7)])
	c.draw_colored_polygon(tip,glow)
	c.draw_polyline(tip,ink,2.,true)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	var speed := clampf(maxf(c.stride,c.dash_extension),0.,1.)
	# The supplied portrait already has its own coiled tail.
	if key!="reference" and view()<3: _tail(center,speed)
	super.paint()
	if view()>=3: _tail(center,speed)
