extends "res://scripts/photographer_sprite.gd"

# Left, right, waist X, hood top, waist Y, sole. West mirrors east.
const PANELS := {
	"idle":[[105,432,268,10,389,712],[545,842,701,10,389,712],[926,1227,1077,10,389,712],[1335,1634,1474,10,389,712],[1738,2053,1896,9,389,712]],
	"run":[[15,406,216,12,390,711],[422,847,630,17,390,711],[848,1306,1060,18,390,711],[1328,1730,1495,22,390,711],[1783,2158,1977,22,390,711]],
	"camera":[[75,394,235,10,389,712],[497,826,665,11,389,712],[896,1223,1058,12,389,712],[1326,1650,1470,11,389,712],[1772,2091,1930,11,389,712]],
	"rifle":[[40,418,201,11,390,713],[470,868,625,12,390,713],[869,1283,1004,13,390,713],[1311,1705,1442,13,390,713],[1755,2148,1890,11,390,713]],
	"crouch":[[6,465,237,6,478,717],[465,904,688,12,478,717],[905,1275,1070,13,478,717],[1276,1704,1475,17,478,717],[1717,2164,1945,7,478,717]]
}

func _init():
	art = load("res://art/photographer/negative.res")
	panels = PANELS
	tips = {"rifle":[Vector2(405,300),Vector2(862,298),Vector2(1270,282),Vector2(1692,281),Vector2(2135,282)]}
	lenses = [Vector2(260,195),Vector2(736,193),Vector2(1204,175),Vector2(1632,174),Vector2(1930,180)]
	alternate = "_blackout"
	reference = [273,821,552,7,685,1270]
	cloth = Color("392733")
	flash_color = Color("cd89ff")

func hem(key: String) -> float:
	return 39. if key=="run" else 65.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	var fabric := Color("806fa2")
	c._segment(socket,knee,15.,fabric*shadow)
	c._segment(knee,ankle,13.,fabric.darkened(.14)*shadow)
	if view()<3:
		c.draw_set_transform(knee,socket.angle_to_point(knee)-PI/2,Vector2(-which,1))
		c.draw_texture_rect_region(tex,Rect2(-8,-5,16,10),Rect2(193,503,46,30),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-14,-18,41,30),Rect2(1003,593,171,120),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _film(origin: Vector2,side: float):
	var strip := PackedVector2Array()
	var phase := time*3.6+side
	var speed := maxf(c.stride,c.dash_extension)
	for j in 21:
		var t := j*.05
		var x := side*(7.+t*48.+7.*sin(t*PI))
		var y := 23.*sin(t*2.5)
		var drag := 38. if side*c.side<0 else 16.
		x += t*6.*cos(phase+5.*t)-speed*t*c.side*drag
		x -= side*13.*smoothstep(.77,1.,t)
		y += 9.*smoothstep(.68,1.,t)
		y += t*(7.*sin(phase+5.*t)-speed*21.)
		strip.append(origin+Vector2(x,y))
	c.draw_polyline(strip,Color("261339"),7.,true)
	c.draw_polyline(strip,Color("ad60eb"),5.,true)
	for j in range(1,20,2):
		var normal := (strip[j+1]-strip[j-1]).normalized().orthogonal()
		for f in [-1.,1.]:
			c.draw_circle(strip[j]+normal*1.8*f,.77,Color("ffedff"))

func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	var live: bool = c.costume!=null
	# The uploaded portrait already contains the two lower strips.
	var lower := live and key!="reference"
	var behind := view()>2 or key in ["rifle","camera","crouch"]
	if lower and behind:
		for f in [-1.,1.]: _film(center,f)
	super.paint()
	if lower and not behind:
		var offset := Vector2([4.,54.,95.][view()],33.)
		if key=="run": offset = Vector2([24.,50.,82.][view()],21.)
		offset.x *= c.side
		var slot := center+(offset*.345).rotated(tilt())
		for f in [-1.,1.]: _film(slot,f)
