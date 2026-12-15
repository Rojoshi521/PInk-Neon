extends "res://scripts/illustrated_rider.gd"
## Hotwire's rifle slot holds the extended gauntlet.
const PANELS := {
	"idle":[[21,432,228,25,371,678],[482,845,664,24,371,678],[935,1186,1081,22,371,678],[1314,1657,1470,23,371,679],[1727,2133,1932,19,371,677]],
	"seal":[[48,441,245,25,406,701],[500,864,674,26,406,702],[930,1258,1074,24,406,701],[1346,1696,1500,24,406,702],[1752,2122,1934,23,406,701]],
	"rifle":[[16,416,231,35,386,684],[466,851,622,36,386,683],[891,1258,1020,33,386,683],[1291,1699,1453,32,386,683],[1722,2156,1888,32,386,683]],
	"run":[[38,419,230,28,375,698],[466,863,655,26,375,695],[889,1276,1060,33,375,694],[1322,1716,1483,32,375,700],[1750,2133,1943,28,360,701]],
	"crouch":[[20,421,211,91,443,646],[455,860,638,90,443,646],[893,1270,1054,90,443,646],[1313,1695,1460,82,443,648],[1739,2151,1945,87,443,646]]
}
# Exhaust mouth and exposed reactor positions in source pixels.
const SOCKETS := {
	"reference":[[270,281,830,305,656,528]],
	"idle":[[100,170,355,170,230,287],[530,170,761,175,711,286],[976,182,0,0,1155,286],[1370,180,1467,188],[1805,171,2059,170]],
	"rifle":[[102,183,350,186,257,302],[501,185,747,189],[923,204,0,0],[1345,212,1450,211,1418,304],[1802,210,1970,210,1892,304]],
	"seal":[[107,195,373,195,250,296],[535,195,782,197,715,295],[966,200,0,0],[1380,204,1488,200],[1820,204,2054,204]],
	"run":[[130,171,378,176,253,305],[560,174,805,190,708,308],[982,186,0,0,1148,307],[1415,194,1518,196],[1854,184,2043,184]],
	"crouch":[[71,253,339,251,230,378],[518,258,784,254,685,378],[945,257,0,0,1120,379],[1381,257,1475,257],[1825,250,2071,252]]
}
var heat := 0

func _init():
	art = load("res://art/trio/meltdown.res")
	panels = PANELS
	tips = {"rifle":[Vector2(80,280),Vector2(828,281),Vector2(1237,280),Vector2(1678,280),Vector2(2135,280)]}
	alternate = "_nova"
	reference = [150,986,590,10,690,1268]
	cloth = Color("b20b1a")
	flash_color = Color("ff9822")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	if key=="run": return 23.
	return 62. if key=="rifle" else 109.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,16.,Color("38252a")*shadow)
	c.draw_set_transform(knee,turn*.4,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-16,-14,32,31),Rect2(126,499,70,58),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-18,-19,48,30),Rect2(1011,579,169,102),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func draw_swing(canvas: Node2D,center: Vector2,t: float,angle: float,half: float,radius: float,swings: int):
	var tint := Color("fff6af")
	var direction := 1. if swings%2 else -1.
	var edge := angle+direction*half*lerpf(-1.,1.,smoothstep(0.,.85,t))
	var fade := 1.-smoothstep(.58,1.,t)
	canvas.draw_arc(center,radius,angle-half,angle+half,36,Color(tint,.44*fade),4.,true)
	for i in 3:
		var reach := radius*(.95-i*.08)
		var start := edge-direction*half*minf(t*2.,.85-i*.15)
		canvas.draw_arc(center,reach,start,edge,20,Color(tint,fade*(.9-.25*i)),8.-i,true)

func _steam(at: Vector2,side: float,h: float):
	for i in 4:
		var t := fposmod(time*(.95+h)+i*.25+side*.13,1.)
		var pos := at+Vector2(side*(13.+13.*h)+sin(t*9.)*2.,-30.-17.*h)*t
		c.draw_circle(pos,2.+t*9.,Color(Color("e1d6cc"),(.52+.32*h)*(1.-t)),true,-1.,true)
		if h>=.5:
			var ember := pos+Vector2(side*(i+2)*t*2.,0)
			c.draw_line(ember,ember+Vector2(side*3,-6)*h,Color(flash_color,1.-t),2.,true)

func paint():
	cloth = Color("df942e")
	var key := pose()
	var p := panel(key)
	var loc: Array = SOCKETS[key][0 if key=="reference" else view()]
	var belt := pivot()
	if key=="crouch": belt.y = -42.
	if key!="run" and c.stride<.1 and c.dash_extension<.02 and c.skid<=0:
		belt.y += sin(time*3.2)*1.2
	var zoom: float = (112. if key=="crouch" else 130.)/(p[4]-p[3])
	var space := Transform2D(tilt(),belt).scaled_local(Vector2(c.side,1)*zoom)
	var h := clampf(heat/10.,0.,1.)
	for i in [0,2]:
		if h>0 and loc[i]!=0:
			_steam(space*Vector2(loc[i]-p[2],loc[i+1]-p[4]),(-1. if i==0 else 1.)*c.side,h)
	super.paint()
	if key=="run":
		# The trailing fist extends below the belt cut used for articulated legs.
		var right: int = [138,568,992,1422,1854][view()]
		var top: int = p[4]+int(hem(key))
		var src := Rect2(p[0],top,right-p[0],441-top)
		c.draw_set_transform(belt,tilt(),Vector2(c.side,1)*zoom)
		c.draw_texture_rect_region(texture(key),Rect2(src.position-Vector2(p[2],p[4]),src.size),src)
		c.draw_set_transform(Vector2.ZERO,0.)
	if loc.size()==6:
		var core := space*Vector2(loc[4]-p[2],loc[5]-p[4])
		var pulse := .5+.5*sin(time*(5.+h*10.))
		for i in 4:
			c.draw_circle(core,5.+i*(2.+h*2.)+pulse*2.,Color(flash_color,.08+.08*h))
		c.draw_circle(core,3.+pulse*2.+h*2.,Color("fff9bd"))
	if key=="rifle":
		var fist: Vector2 = space*(tips.rifle[view()]-Vector2(p[2],p[4]))
		var t: float = 1.-c.shot/c.shot_length
		for i in 7:
			var ray := Vector2.from_angle(i*TAU/7.+c.parity*.3)
			c.draw_line(fist+ray*(7.+t*18.),fist+ray*(16.+t*25.),Color(flash_color,1.-t),2.,true)
