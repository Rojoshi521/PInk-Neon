extends RefCounted
## Eight poses per object, at the same 2:1 projection as CellGrid.
## tools/pack_mutations.gd renders the animation atlas from these primitives.
const NAMES := ["pipe","crate","freezer","fuel","vent","nest","coil","wash","gas","generator","magnet","turret","atm","chest","courier","pixel","clock","moon","ghost","core","vault","drone","train","car"]
const INK := Color("130f27")
const STEEL := Color("403c63")
const EDGE := Color("8d86af")
const CYAN := Color("64faff")
const ROSE := Color("ff4099")
const WHITE := Color("fffae8")
const LIME := Color("bbff4d")
const SUN := Color("ffc244")
const ICE := Color("baf6ff")
const ISO := Vector2(1,.5)
const SIZE := Vector2(240,256)
const ORIGIN := Vector2(120,192)
var c: Node2D


func poly(points: Array,color: Color,stroke := 4.):
	var shape := PackedVector2Array(points)
	c.draw_colored_polygon(shape,color)
	if stroke:
		shape.append(shape[0])
		c.draw_polyline(shape,INK,stroke,true)


func line(a: Vector2,b: Vector2,color: Color,w := 5.):
	c.draw_line(a,b,color,w,true)


func tube(a: Vector2,b: Vector2,color: Color,w := 5.):
	line(a,b,INK,w+6.)
	line(a,b,color,w)
	line(a+Vector2.UP*w*.25,b+Vector2.UP*w*.25,color.lightened(.53),w*.17)


func circle(p: Vector2,r: float,color: Color,edge := 4.):
	c.draw_circle(p,r+edge,INK,true,-1,true)
	c.draw_circle(p,r,color,true,-1,true)


func ring(p: Vector2,r: float,color: Color,w: float,ratio := .5,phase := 0.,span := TAU):
	var pts := PackedVector2Array()
	for i in 37: pts.append(p+Vector2.from_angle(phase+span*i/36.)*Vector2(1,ratio)*r)
	c.draw_polyline(pts,color,w,true)


func glow(p: Vector2,r: float,color: Color):
	for i in range(1,5): c.draw_circle(p,r*i*.42,Color(color,.105))


func box(p: Vector2,w: float,h: float,col: Color):
	var a := p+Vector2.LEFT*w
	var b := p+Vector2.DOWN*w*.5
	var d := p+Vector2.RIGHT*w
	var v := Vector2.UP*h
	poly([a,b,b+v,a+v],col.darkened(.25))
	poly([b,d,d+v,b+v],col.darkened(.53))
	poly([a+v,p+v+Vector2.UP*w*.5,d+v,b+v],col)
	line(a+v+Vector2(3,2),b+v,col.lightened(.35),2.5)
	line(b+v,b+Vector2(0,-4),col.lightened(.12),2.)


func tank(p: Vector2,r: float,h: float,col: Color):
	var top := p-Vector2(0,h)
	c.draw_rect(Rect2(top-Vector2(r+3,0),Vector2(2*r+6,h)),INK)
	c.draw_rect(Rect2(top-Vector2(r,0),Vector2(r*2,h)),col.darkened(.37))
	c.draw_rect(Rect2(top-Vector2(r*.68,0),Vector2(r*.41,h)),col)
	for f in [0.,.85,1.]:
		ring(p-Vector2(0,h*f),r,INK,9.,.38,0.,PI)
		ring(p-Vector2(0,h*f),r,EDGE,3.,.38,0.,PI)
	var pts := PackedVector2Array()
	for i in 24: pts.append(top+Vector2.from_angle(i*TAU/24.)*Vector2(1,.38)*r)
	c.draw_colored_polygon(pts,col.lightened(.17))
	ring(top,r,INK,4.,.38)
	ring(top,r*.72,INK,5.,.38)


func spark(p: Vector2,r: float,col: Color):
	for v in [Vector2.RIGHT,Vector2.DOWN]:
		line(p-v*r,p+v*r,col,3.)
	c.draw_circle(p,r*.45,WHITE)


func volt(p: Vector2,color: Color):
	poly([p+Vector2(-19,4),p+Vector2(9,-27),p+Vector2(4,-6),p+Vector2(19,-5),p+Vector2(-9,27),p+Vector2(-4,6)],color,2.5)


func draw(canvas: Node2D,id: String,frame: int):
	c = canvas
	var t := frame*TAU/8.
	var f := frame/8.
	var wave := sin(t)
	var v := Vector2(0,-76+wave*5)
	var p := Vector2.ZERO
	var blue := Color("4faaff")
	if id not in ["ghost","moon","core","pixel","train","courier","drone","car"]:
		box(Vector2(0,4),82,12,STEEL)
		ring(Vector2(0,-10),60,Color(CYAN,.4),3.)
	match id:
		"pipe","gas":
			var col := CYAN if id=="pipe" else LIME
			tank(p,41,94,STEEL)
			tube(Vector2(0,-87),Vector2(-50,-64),EDGE,34.)
			circle(Vector2(-50,-64),19,INK)
			ring(Vector2(-50,-64),16,col,4.,1.)
			circle(Vector2(27,-112),22,EDGE)
			circle(Vector2(27,-112),16,INK)
			line(Vector2(27,-112),Vector2(27,-112)+Vector2.from_angle(t*.5-PI)*15.,SUN,4.)
			if id=="pipe":
				for j in 4:
					var a := Vector2(-51+j*3,-66)
					line(a,a+Vector2(-24+j*4,64),[CYAN,blue,ICE,blue][j],5.)
					c.draw_circle(Vector2(-75+j*6,-2+7*sin(t+j)),5.,ICE)
			else:
				for j in 7:
					var a := fmod(f+.31*j,1.)
					var b := Vector2(-48-27*a+sin(j*17)*15,-61-86*a)
					c.draw_circle(b,14.+a*23.,Color(col,.72*(1.-a)))
					ring(b,12.+a*13.,Color(WHITE,1.-a),2.,1.,3.4,1.8)
		"crate","chest","vault":
			var col := EDGE if id=="crate" else SUN
			box(p,68,68,col)
			for i in [-1,1]:
				var d := Vector2(i,-.5)
				tube(Vector2(0,24),d*56+Vector2(0,-59),STEEL,9.)
				tube(d*56+Vector2(0,25),Vector2(0,-59),STEEL,9.)
				line(Vector2(0,-45),d*63+Vector2(0,-45),col,6.)
			if id=="vault":
				for side in [-1,1]: tank(Vector2(61*side,-15),13,88,EDGE)
				circle(Vector2(0,-32),35,EDGE)
				circle(Vector2(0,-32),22,STEEL)
				for i in 5:
					var d := Vector2.from_angle(i*TAU/5+t)
					tube(Vector2(0,-32),Vector2(0,-32)+d*26,SUN,5.)
			else:
				box(Vector2(0,-66),63,9,col.lightened(.28))
				if id=="chest": spark(Vector2(-21,-87),12+wave*7,SUN)
				else: line(Vector2(-53,-38),Vector2(-16,-20),Color(ROSE,.62+wave*.35),5.)
		"freezer","car","train":
			var col := ICE if id=="freezer" else (Color("64ffd7") if id=="train" else Color("ba70ff"))
			var at := Vector2(0,-28 if id=="freezer" else -55+9*wave)
			for i in [-1,1]:
				circle(at+Vector2(i*51,24),14,STEEL)
			box(at,91,42,col.darkened(.28))
			box(at+Vector2(0,-42),61,34,col)
			for i in [-1,1]:
				var a := Vector2(55*i,-27)
				line(at+Vector2(0,-21),at+a+Vector2(0,-21),INK,21.)
				line(at+Vector2(0,-25),at+a+Vector2(0,-25),blue,6.)
				line(at+Vector2(i*44,2),at+Vector2(i*77,-14),WHITE,8.)
			if id=="freezer":
				for j in 6:
					var q := at+Vector2(-70+j*26,-62+sin(j)*11)
					poly([q-Vector2(9,0),q+Vector2(0,26+j%3*10),q+Vector2(9,0)],ICE,2.)
				spark(at+Vector2(-30,-88),10+wave*6,WHITE)
			if id=="train": tube(at+Vector2(-25,-105),at+Vector2(25,-105),col,7.)
		"fuel","vent":
			if id=="fuel":
				tank(p,43,83,Color("e54849"))
				for j in 4:
					line(Vector2(-36+j*18,-42),Vector2(-24+j*18,-25),INK,11.)
				volt(Vector2(0,-35),SUN)
			else: box(Vector2(0,-8),60,11,INK)
			for i in 6:
				var a := Vector2(-33+i*13,-86 if id=="fuel" else -20)
				var h := 28.+23.*sin(t+i*1.5)+i%3*10.
				if id=="vent": h += 30.
				poly([a-Vector2(14,0),a+Vector2(-8,-h*.5),a+Vector2(wave*14,-h),a+Vector2(14,0)],Color("ff5522"),0.)
				poly([a-Vector2(7,0),a+Vector2(4,-h*.55),a+Vector2(8,0)],SUN,0.)
			glow(Vector2(0,-94),55,Color("ff6f24"))
		"nest":
			for j in 9:
				var a := Vector2.from_angle(j*TAU/9.+.05*wave)*ISO
				tube(a*37.,a*(79.+sin(j+t)*14.),Color("5f9246"),12.)
			for j in 4:
				var a := Vector2(cos(j*2.3)*35,-56+j*13)
				circle(a,25.+sin(t+j)*4,Color("579945"))
				circle(a-Vector2(3,4),17,LIME,2.)
				c.draw_circle(a-Vector2(6,10),6,WHITE)
			var mid := Vector2(0,-92+wave*4)
			circle(mid,36,Color("e03486"))
			circle(mid,25,LIME,3.)
			line(mid+Vector2.UP*14,mid+Vector2.DOWN*14,INK,10.)
		"coil","generator","wash","atm":
			var col := {"coil":SUN,"generator":ROSE,"wash":LIME,"atm":SUN}[id] as Color
			box(p,58,93,STEEL)
			for side in [-1,1]:
				var a := Vector2(48*side,-10)
				tube(a,a+Vector2(0,-87),EDGE,10.)
				line(a+Vector2(0,-32),a+Vector2(0,-74),col,4.)
			c.draw_rect(Rect2(-32,-88,64,68),INK)
			c.draw_rect(Rect2(-29,-85,58,62),Color(col,.22+.12*wave))
			if id=="coil":
				for x in [-24,24]:
					tank(Vector2(x,-101),13,40,EDGE)
				var path := PackedVector2Array([Vector2(-24,-141),Vector2(-12,-158+wave*13),Vector2(6,-135),Vector2(24,-141)])
				c.draw_polyline(path,SUN,7.)
				c.draw_polyline(path,WHITE,3.)
			if id=="wash":
				for axis in [Vector2.RIGHT,Vector2.DOWN]: line(Vector2(0,-54)-axis*19,Vector2(0,-54)+axis*19,col,10.)
				ring(Vector2(0,-f*134),64,Color(CYAN,1.-f),4.)
			elif id=="atm":
				circle(Vector2(0,-56),18,SUN)
				line(Vector2(0,-65),Vector2(0,-47),INK,5.)
				spark(Vector2(19,-76),8+wave*5,WHITE)
				tube(Vector2(-22,-22),Vector2(22,-22),EDGE,6.)
			else: volt(Vector2(0,-53),col)
			glow(Vector2(0,-54),35+wave*6,col)
		"magnet","core","clock","moon","pixel":
			var col := {"magnet":Color("d489ff"),"core":ROSE,"clock":ICE,"moon":Color("ff314f"),"pixel":CYAN}[id] as Color
			if id=="magnet": tank(p,29,34,STEEL)
			if id=="pixel":
				for i in 4:
					box(Vector2(sin(t+i*2)*16,-25-i*27),52,17,[ROSE,CYAN,STEEL,WHITE][i])
				for i in 8: c.draw_rect(Rect2(sin(t+i*7)*77,-40-i*13,21,6),CYAN if i%2 else ROSE)
				return
			glow(v,74,col)
			circle(v,51,col)
			circle(v,43,INK if id!="moon" else Color("9f153d"),2.)
			if id=="moon":
				c.draw_circle(v+Vector2(13,-8),39,Color("fe4560"))
				for i in 5: c.draw_circle(v+Vector2.from_angle(i*1.33)*27.,5.+i,Color("ae1b414b"))
				line(v+Vector2(-67,13),v+Vector2(68,13),Color("ff947f"),3.)
			elif id=="clock":
				for i in 12:
					var hand := Vector2.from_angle(i*PI/6.)
					line(v+hand*34,v+hand*40,col,4.)
				tube(v,v+Vector2.from_angle(-t)*32,WHITE,4.)
				tube(v,v+Vector2(-11,-17),ROSE,4.)
			else:
				ring(v,73,col,7.,.48,t,4.)
				ring(v,90,WHITE,4.,.32,-t,3.7)
				ring(v,42,WHITE,3.,1.)
				for i in 6:
					box(v+Vector2.from_angle(t+i*TAU/6.)*Vector2(91,69),9,8,EDGE)
		"turret","drone","courier":
			if id=="turret":
				tank(p,52,36,STEEL)
				tank(Vector2(0,-37),26,36,EDGE)
				var tip := v+Vector2(69*cos(t),28*sin(t))
				tube(v,tip,STEEL,22.)
				circle(v,30,Color("af375a"))
				circle(tip,12,INK)
				circle(tip,7,Color("ff5353"),1.)
				glow(tip,21,ROSE)
			else:
				var col := SUN if id=="courier" else CYAN
				for side in [-1,1]:
					var hub := v+Vector2(side*62,-3)
					tube(v,hub,EDGE,12.)
					ring(hub,26,col,6.)
					line(hub+Vector2(-28,13)*wave,hub+Vector2(28,-13)*wave,WHITE,3.)
				box(v,38,26,col)
				circle(v+Vector2(0,-3),14,INK)
				circle(v+Vector2(0,-3),9,ROSE,1.)
				box(v+Vector2(0,45),27,25,SUN)
		"ghost":
			var col := Color("7dffda")
			glow(v,59,col)
			for j in 4: c.draw_circle(v+Vector2(-33+j*22,37+sin(t+j)*6),15,col)
			c.draw_rect(Rect2(v-Vector2(43,0),Vector2(86,39)),col)
			c.draw_circle(v,43,col)
			circle(v,33,INK,0.)
			for i in [-1,1]: line(v+Vector2(12*i,-6),v+Vector2(12*i,8),WHITE,6.)
			ring(v+Vector2(0,-59),29,WHITE,4.)
			for i in 3: spark(v+Vector2(63*cos(t+i*2),44*sin(t+i*2)),6.,CYAN)
