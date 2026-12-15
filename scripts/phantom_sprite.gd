extends "res://scripts/illustrated_rider.gd"
## Panel edges, waist anchor, crown, belt and sole in the source strips.
const PANELS := {
	"idle":[[109,400,261,83,419,641],[523,817,689,83,419,641],[948,1203,1083,83,419,641],[1362,1628,1502,83,419,641],[1773,2058,1916,81,419,641]],
	"pistol":[[103,386,251,101,415,627],[495,841,647,101,415,627],[920,1256,1054,101,415,627],[1330,1700,1467,101,415,627],[1794,2070,1930,101,415,627]],
	"rifle":[[113,416,260,107,417,620],[523,846,667,107,417,620],[944,1276,1067,107,417,620],[1377,1681,1505,107,417,620],[1795,2063,1934,107,417,620]],
	"run":[[76,393,251,100,414,630],[464,811,650,100,405,630],[862,1232,1071,100,392,630],[1303,1672,1519,100,390,630],[1773,2082,1936,100,388,630]],
	"crouch":[[96,429,264,178,503,643],[496,819,671,178,503,643],[925,1212,1042,178,503,643],[1336,1658,1476,178,483,643],[1759,2076,1914,178,483,643]]
}
const TIPS := {
	"pistol":[Vector2(229,303),Vector2(820,303),Vector2(1239,303),Vector2(1680,303),Vector2(1930,305)],
	"rifle":[Vector2(400,350),Vector2(829,343),Vector2(1258,339),Vector2(1669,341),Vector2(1934,340)]
}
const CYAN := Color("61f5ff")
const PINK := Color("ff087e")

func _init():
	art = load("res://art/protagonist/phantom.res")
	panels = PANELS
	tips = TIPS
	alternate = "_specter"
	reference = [149,899,579,9,792,1276]
	cloth = Color("201e25")
	flash_color = CYAN

func hem(key: String) -> float:
	if key=="run": return 20. if view() in [2,3] else 14.
	return 24.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,14.,Color("172230")*shadow)
	c._segment(knee,ankle,11.,Color("211d25")*shadow)
	c.draw_set_transform(ankle,turn,Vector2(signf(dir) if absf(dir)>.35 else float(which),1))
	c.draw_texture_rect_region(tex,Rect2(-12,-18,33,29),Rect2(1046,568,98,74),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
	c.draw_set_transform(knee,turn*.35)
	c.draw_texture_rect_region(tex,Rect2(-11,-10,22,20),Rect2(207,499,36,33),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

# Pin the illustrated coat to the belt. Rotate around each seam independently.
const TAIL := [Vector2(1052,378),Vector2(1114,392),Vector2(1087,421),
	Vector2(1054,451),Vector2(1011,473),Vector2(951,499),Vector2(912,534),
	Vector2(869,531),Vector2(873,445),Vector2(985,418),Vector2(1025,402)]
func _tails(front: bool):
	var drive: float = lerpf(c.travel.x,c.launch_dir.x,c.dash_extension)
	var speed: float = maxf(c.stride,c.dash_extension)
	var tex := texture("run")
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	for pt in TAIL:
		vertices.append(pt-Vector2(1084,390))
		uv.append(pt/tex.get_size())
	for f in [-1.,1.]:
		var near: bool = view()>=3 or (view() in [1,2] and f==-c.side)
		if near!=front: continue
		var drift: float = sin(time*7.+f)*.1
		var spin: float = f*(.48+drift)+drive*speed*.72
		var length: float = .23+.07*speed
		var at: Vector2 = c.hip+Vector2(f*10,-4)
		c.draw_set_transform(at,c.pitch+spin,Vector2(-f*length,length))
		c.draw_polygon(vertices,PackedColorArray([Color.WHITE]),uv,tex)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var moving: bool = c.stride>=.1 or c.dash_extension>=.02 or c.skid>0 or pose()=="run"
	var trail: float = maxf(c.dash_extension,c.special/.38)
	if trail>.04:
		var key := pose()
		var p := panel(key)
		var size := Vector2(p[1]-p[0],p[5]-p[3])
		var tex := texture(key)
		var motion: Vector2 = c.launch_dir if c.dash_extension>.02 else c.look
		for i in range(2,0,-1):
			var delta := -motion*trail*i*33.
			c.draw_set_transform(delta,c.pitch*.3,Vector2(c.side,1.)*(198./size.y))
			c.draw_texture_rect_region(tex,Rect2(Vector2(p[0]-p[2],-size.y),size),Rect2(Vector2(p[0],p[3]),size),Color(CYAN,.55*trail/i))
		c.draw_set_transform(Vector2.ZERO,0.)
	if moving: _tails(false)
	super.paint()
	if moving: _tails(true)
