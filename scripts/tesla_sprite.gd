extends "res://scripts/hotwire_combo.gd"
const PANELS := {
	"idle":[[54,420,236,63,385,659],[493,854,673,60,385,659],[950,1192,1075,60,385,659],[1339,1651,1494,61,385,659],[1761,2114,1938,61,385,659]],
	"rifle":[[50,414,235,56,385,670],[472,838,666,55,385,672],[881,1245,1055,58,385,668],[1326,1706,1480,55,385,669],[1741,2133,1910,56,385,670]],
	"upper":[[59,406,233,73,388,656],[474,850,650,69,388,657],[887,1242,1053,67,388,657],[1323,1701,1484,67,388,657],[1747,2116,1930,61,388,658]],
	"seal":[[14,411,215,149,473,626],[461,842,636,148,473,626],[889,1237,1030,149,445,627],[1302,1699,1460,147,442,627],[1743,2160,1950,144,446,626]],
	"charge":[[10,393,215,120,417,627],[449,847,650,128,417,626],[877,1280,1073,130,417,626],[1318,1711,1530,126,411,625],[1760,2163,1960,124,394,626]],
	"run":[[66,433,245,60,380,666],[492,864,660,61,377,662],[909,1254,1068,62,378,659],[1335,1707,1498,64,373,662],[1760,2114,1948,62,370,663]],
	"crouch":[[35,426,229,98,444,635],[465,857,635,98,444,635],[881,1279,1055,98,444,636],[1311,1699,1469,98,444,635],[1757,2136,1940,98,444,636]]
}
const PALMS := [[Vector2(115,286),Vector2(348,286)],[Vector2(675,289),Vector2(802,279)],[Vector2(1207,280)],[Vector2(1588,261),Vector2(1651,264)],[Vector2(1795,258),Vector2(2068,258)]]

func _init():
	art = load("res://art/trio/tesla.res")
	panels = PANELS
	tips = {"rifle":[Vector2(150,272),Vector2(680,275),Vector2(1226,277),Vector2(1690,277),Vector2(2114,277)]}
	alternate = "_storm"
	reference = [138,989,576,10,687,1269]
	cloth = Color("282125")
	flash_color = Color("21edff")

func hem(key: String) -> float:
	if key=="run": return 28.
	if key=="charge": return [32.,32.,34.,52.,78.][view()]
	if key=="upper": return 32.
	return 76.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,16.,Color("38252a")*shadow)
	c.draw_set_transform(knee,turn*.4,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-16,-14,32,31),Rect2(149,499,65,54),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-17,-17,45,29),Rect2(1021,565,161,97),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _bolt(canvas: Node2D,a: Vector2,b: Vector2,phase: float,strength := 1.):
	var points := PackedVector2Array([a])
	var normal := (b-a).orthogonal().normalized()*minf(6.,a.distance_to(b)*.14)
	for i in range(1,8):
		var offset := sin(i*45.3+floor(time*16.)*8.7+phase)
		points.append(a.lerp(b,i*.125)+normal*offset)
	points.append(b)
	var tint := Color("a076ff")
	canvas.draw_polyline(points,Color(tint,.24*strength),6.,true)
	canvas.draw_polyline(points,Color(tint,strength),2.6,true)
	canvas.draw_polyline(points,Color("eaffff",strength),1.,true)

func draw_swing(canvas: Node2D,center: Vector2,t: float,angle: float,half: float,radius: float,_swings: int):
	var fade := 1.-smoothstep(.55,1.,t)
	var edge := angle+(-1. if swing%2 else 1.)*half*lerpf(-1.,1.,smoothstep(0.,.8,t))
	canvas.draw_arc(center,radius,angle-half,angle+half,36,Color(flash_color,.36*fade),4.,true)
	for i in range(-1,2):
		var dir := Vector2.from_angle(edge+i*.1)
		_bolt(canvas,center+dir*75.,center+dir*radius*(1.-absf(i)*.14),i*3.,fade)

func paint():
	var key := pose()
	var p := panel(key)
	var center := pivot()
	if key=="crouch": center.y = -42.
	if key=="seal": center.y = -52.
	if key=="seal":
		var rect := Rect2(p[0],p[3]-4,p[1]-p[0],p[5]-p[3]+6)
		var zoom := 176./rect.size.y
		var t: float = clampf((time-last_hit)*4.,0.,1.) if c.shot>0 else 1.-clampf(maxf(c.special/.38,c.cast_time/c.CAST),0.,1.)
		for i in 10:
			var ray := Vector2.from_angle(i*TAU/10.)*Vector2(1,.28)
			_bolt(c,ray*20.,ray*(70.+t*54.),float(i),1.-t)
		c.draw_set_transform(Vector2.ZERO,0.,Vector2(c.side,1)*zoom)
		c.draw_texture_rect_region(texture(key),Rect2(Vector2(p[0]-p[2],-rect.size.y),rect.size),rect)
		c.draw_set_transform(Vector2.ZERO,0.)
		return
	if key=="charge":
		var trail: Vector2 = -c.launch_dir*Vector2(110,55)
		for i in 3:
			var start := center+Vector2(0,-54.+26.*i)
			_bolt(c,start,start+trail,i*4.)
	super.paint()
	if key=="run" and view()>=3:
		var top: int = p[4]+28
		var src := Rect2(p[0],top,106,435-top)
		c.draw_set_transform(center,tilt(),Vector2(c.side,1)*(130./(p[4]-p[3])))
		c.draw_texture_rect_region(texture(key),Rect2(src.position-Vector2(p[2],p[4]),src.size),src)
		c.draw_set_transform(Vector2.ZERO,0.)
	if key=="rifle" or key=="upper":
		var palms: Array = PALMS[view()] if key=="upper" else [tips.rifle[view()]]
		for point in palms:
			var hand: Vector2 = center+((point-Vector2(p[2],p[4]))*Vector2(c.side,1)*(130./(p[4]-p[3]))).rotated(tilt())
			for i in range(-1,2):
				var ray: Vector2 = c.look.rotated(i*.52)
				_bolt(c,hand,hand+ray*(42. if key=="upper" else 22.),float(i))
