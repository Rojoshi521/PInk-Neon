extends "res://scripts/illustrated_rider.gd"
## Swarm uses the rifle slot for the open-palm stinger launch.
const PANELS := {
	"idle":[[49,418,235,9,386,709],[495,850,695,9,386,709],[930,1250,1110,11,386,708],[1333,1660,1500,9,386,709],[1760,2120,1940,9,386,709]],
	"seal":[[57,412,234,11,393,711],[500,817,684,11,393,711],[910,1244,1074,10,393,711],[1330,1656,1480,11,393,712],[1780,2110,1944,11,393,711]],
	"rifle":[[16,408,200,7,389,694],[430,847,602,8,389,694],[860,1256,1010,8,389,694],[1268,1713,1437,7,389,694],[1724,2166,1890,7,389,694]],
	"run":[[1,400,220,14,410,711],[402,824,634,13,410,711],[868,1322,1080,13,412,711],[1346,1774,1520,18,400,711],[1812,2171,2002,16,390,711]],
	"crouch":[[7,420,224,29,457,672],[421,862,650,29,457,672],[866,1293,1080,28,457,673],[1295,1738,1490,29,457,672],[1748,2160,1960,28,457,678]]
}
const FLASK := [Vector2(231,314),Vector2(715,316),Vector2(1162,312),Vector2(1602,312)]

func _init():
	art = load("res://art/trio/plague.res")
	panels = PANELS
	tips = {"rifle":[Vector2(345,265),Vector2(781,265),Vector2(1210,266),Vector2(1666,266),Vector2(2118,272)]}
	alternate = "_death"
	reference = [177,886,606,10,681,1270]
	cloth = Color("252036")
	flash_color = Color("bcff13")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	return 44. if key=="run" else 71.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,18.,cloth*shadow)
	c._segment(knee,ankle,14.,Color("211b27")*shadow)
	c.draw_set_transform(socket,socket.angle_to_point(knee)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-13,4,24,26),Rect2(139,438,70,80),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-15,-16,42,27),Rect2(1024,603,182,107),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func draw_bee(canvas: Node2D,pos: Vector2,size: float,dir: float,phase: float):
	var tex := texture("bee")
	canvas.draw_set_transform(pos,.09*sin(phase),Vector2(-1 if dir<0 else 1,1)*size/231.)
	var flap := 23.*(1.+sin(phase*4.))
	canvas.draw_texture_rect_region(tex,Rect2(-115,-106+flap,231,73-flap),Rect2(0,0,231,73))
	canvas.draw_texture_rect_region(tex,Rect2(-115,-33,231,123),Rect2(0,73,231,123))
	canvas.draw_set_transform(Vector2.ZERO,0.)

func _coat(center: Vector2):
	for side in [-1.,1.]:
		var sway := 7.*sin(time*9.+side)
		var wind: float = -c.look.x*side*26.
		c.draw_set_transform(center,tilt(),Vector2(side,1))
		var tail := PackedVector2Array([Vector2(0,3),Vector2(28,4),Vector2(48+wind,36+sway),Vector2(38+wind,33+sway),Vector2(42+wind,59+sway),Vector2(27+wind,49+sway),Vector2(15+wind,66+sway)])
		c.draw_colored_polygon(tail,Color("31174a"))
		var fold := tail[1].lerp(tail[6],.58)+Vector2(-3,0)
		c.draw_colored_polygon(PackedVector2Array([tail[1],tail[2],fold]),Color("60258b"))
		c.draw_colored_polygon(PackedVector2Array([fold,tail[5],tail[6]]),Color("48efae"))
		tail.append(tail[0])
		c.draw_polyline(tail,Color("080513"),3.,true)
		c.draw_line(fold,tail[5],Color("090520"),2.,true)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var center := pivot()
	var key := pose()
	if key=="crouch": center.y = -42.
	if key=="run" or c.stride>=.1 or c.dash_extension>=.02 or c.skid>0: _coat(center)
	super.paint()
	if key=="seal" and view()<4:
		var p := panel(key)
		var local: Vector2 = (FLASK[view()]-Vector2(p[2],p[4]))*Vector2(c.side,1.)*(130./(p[4]-p[3]))
		var flask := center+local.rotated(tilt())
		var tint := Color("46ffba")
		c.draw_circle(flask,15.+sin(time*13.),Color(tint,.16))
		for i in 5:
			var t := fmod(time*1.6+i*.2,1.)
			c.draw_circle(flask+Vector2(sin(i*4.+t*3.)*8.,-9.-t*22.),2.-t,Color(tint,1.-t))
