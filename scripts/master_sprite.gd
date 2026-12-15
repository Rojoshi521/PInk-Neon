extends "res://scripts/illustrated_rider.gd"

const GOLD := Color("ffda40")
const PINK := Color("ff1bb0")
const BLUE := Color("38dcff")

func _init():
	art = load("res://art/trio/master.res")
	panels = {
		"idle":[[21,420,225,50,407,684],[447,874,671,49,407,684],[883,1278,1091,49,407,684],[1307,1700,1510,46,407,684],[1752,2156,1951,49,407,684]],
		"seal":[[15,407,222,30,402,676],[451,854,669,33,402,676],[882,1251,1080,33,402,676],[1310,1692,1510,35,402,676],[1744,2150,1948,33,402,676]],
		"rifle":[[11,418,232,59,410,679],[443,847,673,59,410,679],[877,1270,1090,59,410,679],[1301,1703,1510,59,410,679],[1747,2160,1951,59,410,679]],
		"run":[[24,415,236,43,372,690],[437,821,662,43,372,690],[866,1270,1099,44,372,690],[1307,1721,1530,46,372,690],[1770,2147,1950,41,372,690]],
		"crouch":[[12,442,240,101,489,653],[450,863,670,104,489,653],[878,1294,1094,98,489,653],[1326,1730,1510,93,489,653],[1785,2166,1960,97,489,653]]
	}
	tips = {"rifle":[Vector2(284,386),Vector2(765,383),Vector2(1214,383),Vector2(1656,380),Vector2(1951,215)]}
	alternate = "_boss"
	reference = [100,1000,581,130,764,1265]
	cloth = Color("302038")
	flash_color = Color("ff72bf")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	return 49. if key=="run" else 35.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,_which: int,shadow: Color):
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,17.,Color("26182f")*shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(_which)
	c.draw_set_transform(socket.lerp(knee,.55),turn*.35,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-10,-12,21,32),Rect2(138,446,61,94),shadow)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-17,-18,45,30),Rect2(1026,579,153,105),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _star(at: Vector2,size: float,color: Color):
	var points := PackedVector2Array()
	for j in 10:
		points.append(at+Vector2.UP.rotated(j*PI/5.)*size*(1. if j%2==0 else .48))
	c.draw_colored_polygon(points,color)

func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	if c.stride>.1 or c.dash_extension>.1:
		for f in [-1.,1.]:
			var at := center+Vector2(41*f,16)
			c.draw_set_transform(at,c.pitch+f*.08*sin(time*6),Vector2(f,1))
			c.draw_texture_rect_region(texture("run"),Rect2(-17,-13,45,52),Rect2(300,360,106,168))
		c.draw_set_transform(Vector2.ZERO,0.)
	super.paint()
	if key=="rifle":
		var t: float = 1.-c.shot/c.shot_length
		var origin := mount(true)
		if view()!=4: c.draw_circle(origin,9.,Color(Color.WHITE,1.-t))
		for j in 5:
			var dir: Vector2 = c.look.rotated((j-2)*.33)
			_star(origin+dir*(10+t*49),7.-4*t,BLUE if j%2 else GOLD)
	if key=="seal":
		for j in 9:
			_star(center+Vector2.RIGHT.rotated(j*TAU/9+time*2)*89.,6.,GOLD if j%2 else BLUE)
