extends "res://scripts/illustrated_rider.gd"
## Left edge, right edge, waist X, crown, waist Y and sole. Mirror west at runtime.
const PANELS := {
	"idle":[[62,419,239,12,390,711],[504,869,698,14,390,711],[902,1235,1100,13,390,711],[1332,1667,1520,13,390,711],[1759,2107,1931,12,390,711]],
	"rifle":[[45,379,215,11,402,716],[469,861,650,12,402,716],[863,1299,1060,12,402,716],[1306,1737,1494,11,402,716],[1785,2114,1945,12,402,716]],
	"seal":[[40,414,221,11,401,718],[488,867,672,14,401,718],[910,1247,1107,13,401,718],[1345,1681,1543,16,401,718],[1747,2107,1955,11,401,718]],
	"run":[[37,410,212,19,405,710],[439,843,630,17,401,710],[844,1306,1080,17,400,710],[1324,1739,1535,17,395,710],[1777,2159,1975,20,377,710]],
	"crouch":[[6,441,217,18,492,709],[443,906,648,25,492,709],[907,1332,1090,25,492,709],[1333,1732,1520,27,492,709],[1733,2139,1945,21,492,709]]
}

func _init():
	art = load("res://art/volt/shogun.res")
	panels = PANELS
	tips = {"rifle":[Vector2(321,315),Vector2(848,294),Vector2(1286,295),Vector2(1724,296),Vector2(1945,295)]}
	alternate = "_crimson"
	reference = [25,958,619,11,706,1270]
	cloth = Color("292327")
	flash_color = Color("ffbf42")

func pose() -> String:
	if c.dash_extension<.2 and c.shot<=0 and (c.cast_time>.025 or c.special>.025):
		return "seal"
	return super.pose()

func hem(key: String) -> float:
	return 91. if key=="run" else 123.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,19.,cloth*shadow)
	c._segment(knee,ankle,12.,Color("231e20")*shadow)
	c.draw_set_transform(knee,knee.angle_to_point(ankle)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-12,-3,24,28),Rect2(128,586,71,73),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-13,-12,40,22),Rect2(1030,644,145,68),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _cape(anchor: Vector2,key: String):
	var speed := clampf(maxf(c.stride,c.dash_extension),0.,1.)
	var fabric := Color("ad1231")
	var fall := 67. if key=="crouch" else 94.
	var wind := time*(3.4+speed*3.)
	# Each fold shares its edge with the next one. The torn hem flutters freely.
	var ends := [1.,.79,.84,.70,.94,1.06,.88,.94,.78,.96,1.]
	var previous := PackedVector2Array()
	for row in 11:
		var edge := PackedVector2Array()
		for j in 11:
			var u := j*.2-1.
			var t := row*.1*float(ends[j])
			var wave := t*sin(wind-t*5.+u)
			var x := (18.+t*(27.-speed*21.))*u-t*(46.+speed*36.)+wave*5.
			var y := fall*t*(1.-speed*.55)+wave*7.+speed*u*t*29.
			edge.append(anchor+Vector2(x*c.side,y))
		if row>0:
			for j in 10:
				var quad := PackedVector2Array([previous[j],edge[j],edge[j+1],previous[j+1]])
				c.draw_colored_polygon(quad,fabric.darkened([.02,.02,.39,.39,.12,.12,.5,.5,.24,.24][j]))
			for j in [0,10]:
				c.draw_line(previous[j],edge[j],Color("130e17"),2.7,true)
		previous = edge
	c.draw_polyline(previous,Color("130e17"),2.7,true)

func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	# The portrait already has its own cape. The rear views wear it over the back.
	var rear := view()>=3
	var anchor := center+Vector2(0,-42.).rotated(tilt())
	if not rear and key!="reference": _cape(anchor,key)
	super.paint()
	if rear: _cape(anchor,key)
