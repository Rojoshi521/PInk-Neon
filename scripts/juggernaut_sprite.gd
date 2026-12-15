extends "res://scripts/hotwire_combo.gd"
const PANELS := {
	"idle":[[25,446,236,69,370,630],[485,868,675,68,370,630],[962,1190,1080,69,370,632],[1311,1656,1480,69,370,630],[1722,2138,1930,69,370,630]],
	"rifle":[[30,406,212,95,395,638],[476,806,618,93,395,638],[897,1254,1020,93,395,638],[1295,1691,1455,93,395,638],[1711,2145,1890,95,395,638]],
	"upper":[[14,431,222,57,375,664],[460,865,666,57,375,663],[916,1241,1052,57,375,664],[1269,1680,1450,57,375,664],[1715,2140,1906,57,375,664]],
	"seal":[[9,433,226,146,432,589],[453,864,630,146,432,589],[887,1268,1024,144,410,589],[1292,1697,1445,145,411,588],[1727,2164,1946,144,410,588]],
	"charge":[[12,433,226,84,415,659],[462,870,633,84,415,660],[933,1255,1042,82,400,662],[1292,1692,1492,83,400,661],[1737,2149,1950,84,395,661]],
	"run":[[20,424,230,81,393,656],[448,861,636,80,382,652],[865,1270,1055,81,381,643],[1310,1719,1487,80,370,659],[1741,2139,1948,80,370,651]],
	"crouch":[[13,408,200,136,441,625],[461,842,605,135,437,626],[873,1258,1010,134,437,627],[1285,1682,1460,136,437,627],[1738,2163,1937,133,440,627]]
}

func _init():
	art = load("res://art/trio/juggernaut.res")
	panels = PANELS
	tips = {"rifle":[Vector2(132,284),Vector2(780,284),Vector2(1236,284),Vector2(1672,284),Vector2(2123,284)]}
	alternate = "_colossus"
	reference = [73,1046,568,7,682,1271]
	cloth = Color("292329")
	flash_color = Color("ffca21")

func hem(key: String) -> float:
	if key=="run": return 20.
	if key=="upper": return 71.
	return 76.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,16.,Color("38252a")*shadow)
	c.draw_set_transform(knee,turn*.4,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-16,-14,32,31),Rect2(144,465,67,56),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-20,-21,53,33),Rect2(1005,525,175,110),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func draw_swing(canvas: Node2D,center: Vector2,t: float,angle: float,half: float,radius: float,_swings: int):
	var tint := Color("36ffbd")
	var sign_dir := -1. if swing%2 else 1.
	var edge := angle+sign_dir*half*lerpf(-1.,1.,smoothstep(0.,.8,t))
	var fade := 1.-smoothstep(.55,1.,t)
	canvas.draw_arc(center,radius,angle-half,angle+half,32,Color(tint,.4*fade),4.,true)
	for i in 3:
		var reach := radius*(.94-i*.08)
		canvas.draw_arc(center,reach,edge-sign_dir*half*t,edge,18,Color(tint,fade*(.9-.25*i)),9.-i*2.,true)

func _impact(tint: Color):
	var t: float = clampf((time-last_hit)*4.,0.,1.) if c.shot>0 else 1.-clampf(maxf(c.special/.38,c.cast_time/c.CAST),0.,1.)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2(1,.27))
	c.draw_arc(Vector2.ZERO,65.+62.*t,0,TAU,48,Color(tint,1.-t),5.,true)
	for i in 9:
		var axis := Vector2.from_angle(i*TAU/9.)
		var joint := axis*(57.+t*30.)
		c.draw_polyline(PackedVector2Array([axis*27.,joint,joint+axis.orthogonal()*9.,axis*(79.+t*47.)]),Color(tint,.85*(1.-t)),3.,true)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var key := pose()
	var p := panel(key)
	var tint := Color("36ffbd")
	if key=="seal":
		# Keep both fists planted even when a moving swing finishes the combo.
		_impact(tint)
		var rect := Rect2(p[0],p[3]-4,p[1]-p[0],p[5]-p[3]+6)
		var zoom := 171./rect.size.y
		c.draw_set_transform(Vector2.ZERO,0.,Vector2(c.side,1)*zoom)
		c.draw_texture_rect_region(texture(key),Rect2(Vector2(p[0]-p[2],-rect.size.y),rect.size),rect)
		c.draw_set_transform(Vector2.ZERO,0.)
		return
	if key=="charge":
		for i in 4:
			var at: Vector2 = pivot()+Vector2(-c.side*(34.+i*7.),-65.+i*22.)
			c.draw_line(at,at-Vector2(c.side*(40.+sin(time*25.+i)*11.),0),Color(tint,.65),3.,true)
	super.paint()
	if key=="run":
		var right: int = [205,646,1092,1428,1859][view()]
		var top: int = p[4]+int(hem(key))
		var src := Rect2(p[0],top,right-p[0],449-top)
		c.draw_set_transform(pivot(),tilt(),Vector2(c.side,1)*(130./(p[4]-p[3])))
		c.draw_texture_rect_region(texture(key),Rect2(src.position-Vector2(p[2],p[4]),src.size),src)
		c.draw_set_transform(Vector2.ZERO,0.)
	if key=="rifle" or key=="upper":
		var fist := mount(true)
		if key=="upper":
			var tip: Vector2 = [Vector2(352,144),Vector2(790,143),Vector2(1173,143),Vector2(1608,140),Vector2(2074,140)][view()]
			fist = pivot()+((tip-Vector2(p[2],p[4]))*Vector2(c.side,1)*(130./(p[4]-p[3]))).rotated(tilt())
		var t: float = 1.-c.shot/c.shot_length
		for i in 6:
			var ray := Vector2.from_angle(i*TAU/6.+c.parity*.38)
			c.draw_line(fist+ray*(12.+t*10.),fist+ray*(23.+t*17.),Color(tint,1.-t),3.,true)
