extends RefCounted
const Art = preload("res://scripts/map/street_life_art.gd")
const INK := Art.INK
const EDGE := Art.EDGE
const ICE := Art.ICE
const GOLD := Art.GOLD
const PINK := Art.PINK


static func tracks(c: Node2D, width: float):
	Art.wall(c,Vector2(0,-172),.5)
	c.draw_rect(Rect2(0,-18,width,74),Color("141127"))
	for i in 2:
		c.draw_rect(Rect2(0,-16+i*16,width,6),Color("494664"))
	for i in 14:
		var x := i*width/14.
		c.draw_line(Vector2(x,8),Vector2(x+width/14.,52),Color("29253b"),7)
		c.draw_rect(Rect2(x,13,23,4),Color("996197"))


# A common world coordinate keeps passing carriages in sync at seams.
static func train_offset(t: float, grid: Vector2i, width: float) -> float:
	return fposmod(t*940.+grid.y*3741.-grid.x*width,13760.)


static func train(c: Node2D, distance: float, width: float):
	for car in 5:
		var offset := distance-car*403.
		if offset<0 or offset>width+400:
			continue
		var left := offset-394.
		_strip(c,left,-136,394,127,width,Color("374163"))
		_strip(c,left,-130,394,8,width,Color("7985a4"))
		_strip(c,left,-106,394,57,width,INK)
		_strip(c,left,-46,394,9,width,PINK)
		_strip(c,left,-27,394,14,width,Color("212135"))
		for j in 7:
			var x := left+11+j*54
			_strip(c,x,-98,44,42,width,Color("86cddd") if j%3 else Color("ffbe91"))
			_strip(c,x+5,-94,5,34,width,Color("eefafa75"))
			if (car+j)%3==1:
				_strip(c,x+19,-80,15,24,width,Color("473856"))
		for j in [1,5]:
			var x: float = left+j*54
			_strip(c,x,-115,58,90,width,Color("576282"))
			for k in 2:
				_strip(c,x+6+k*26,-100,19,38,width,Color("26223f"))
		if car==0:
			_strip(c,offset-20,-64,18,19,width,Art.WHITE)
			_strip(c,offset-18,-61,133,12,width,Color("ffeccc45"))


static func tunnels(c: Node2D, width: float, portals: Array):
	for i in 2:
		if not portals[i]:
			continue
		var x := width if i else 0.
		var dir := -1 if i else 1
		for j in 8:
			c.draw_rect(Rect2(x+dir*9*j-5,-143,10,149),Color(INK,.91-j*.11))
		var start := x-69. if i else x-22.
		Art.panel(c,Rect2(start,-186,91,246),Color("1b1d36"),INK,5)
		Art.panel(c,Rect2(start+8,-175,75,58),Color("393352"))
		c.draw_string(Art.Metro.font(),Vector2(start+10,-136),"M",HORIZONTAL_ALIGNMENT_CENTER,71,28,ICE)
		for j in 6:
			c.draw_rect(Rect2(start+13,-101+j*11,64,6),INK)
		Art.tube(c,Vector2(x+dir*64,-108),Vector2(x+dir*64,-18),Color("c36dba"))
		c.draw_rect(Rect2(start+11,7,67,33),INK)
		for j in 4:
			c.draw_line(Vector2(start+13+j*15,34),Vector2(start+25+j*15,12),Color("ca9556"),6,true)
	c.draw_set_transform(Vector2.ZERO)


static func _strip(c: Node2D,x: float,y: float,w: float,h: float,limit: float,color: Color):
	var a := maxf(0,x)
	var b := minf(limit,x+w)
	if a<b:
		c.draw_rect(Rect2(a,y,b-a,h),color)


static func courier(c: Node2D, p: Vector2, t: float, scale: float):
	c.draw_set_transform(p,0,Vector2.ONE*scale)
	for side in [-1,1]:
		var v := Vector2(51*side,-11)
		c.draw_line(Vector2.ZERO,v,INK,12)
		c.draw_line(Vector2.ZERO,v,EDGE,5)
		c.draw_line(v-Vector2(23,0),v+Vector2(23,0),Color(ICE,.23),8,true)
		var blade := Vector2.from_angle(t*32)*Vector2(25,4)
		c.draw_line(v-blade,v+blade,ICE,3,true)
		c.draw_circle(v,5,Art.WHITE)
		c.draw_line(Vector2(14*side,9),Vector2(14*side,25),EDGE,3)
	Art.panel(c,Rect2(-22,19,44,29),Color("ca793b"))
	c.draw_rect(Rect2(-5,21,9,24),GOLD)
	c.draw_rect(Rect2(8,26,10,7),INK)
	Art.panel(c,Rect2(-31,-16,62,32),Color("5d6490"))
	Art.panel(c,Rect2(-20,-9,41,17),INK)
	Art.tube(c,Vector2(-13,-1),Vector2(10,-1),ICE if sin(t*7)>-.72 else PINK)
	c.draw_set_transform(Vector2.ZERO)


static func rat(c: Node2D, p: Vector2, phase: float, dir: int):
	c.draw_set_transform(p,0,Vector2(dir,1))
	c.draw_line(Vector2(-20,1),Vector2(23,1),Color("090c19aa"),10,true)
	var y := sin(phase*18)*3
	c.draw_polyline([Vector2(-12,-9),Vector2(-29,-8+y),Vector2(-38,-12-y),Vector2(-53,-10+y)],Color("b7788e"),3,true)
	for i in [-1,1]:
		c.draw_line(Vector2(i*11,-7),Vector2(i*12+i*y*2,0),Color("a97377"),4)
	c.draw_line(Vector2(-10,y-11),Vector2(9,-10),INK,24,true)
	c.draw_line(Vector2(-10,y-12),Vector2(9,-11),Color("786078"),17,true)
	c.draw_colored_polygon([Vector2(5,-22),Vector2(26,-9),Vector2(8,-4)],Color("937582"))
	c.draw_circle(Vector2(7,-21),6,INK)
	c.draw_circle(Vector2(7,-21),4,Color("da8f93"))
	c.draw_circle(Vector2(17,-14),2,Art.WHITE)
	c.draw_set_transform(Vector2.ZERO)


static func pigeon(c: Node2D, p: Vector2, t: float, flight: float):
	c.draw_set_transform(p,0,Vector2.ONE)
	var beat := sin(t*19)*flight
	for i in [-1,1]:
		c.draw_line(Vector2(i*5,-12),Vector2(i*6+4,0),GOLD,3)
	c.draw_colored_polygon([Vector2(-6,-10),Vector2(-33,-18),Vector2(-29,-26),Vector2(8,-22)],EDGE)
	c.draw_circle(Vector2(2,-19),15,INK)
	c.draw_circle(Vector2(2,-19),12,Color("9794bc"))
	c.draw_line(Vector2(9,-23),Vector2(16,-38),Color("437894"),13,true)
	c.draw_circle(Vector2(16,-38),10,INK)
	c.draw_circle(Vector2(18,-39),5,PINK)
	c.draw_colored_polygon([Vector2(25,-39),Vector2(35,-35),Vector2(25,-33)],GOLD)
	var tip := Vector2(-19-19*flight,-21+32*beat)
	c.draw_line(Vector2(1,-18),tip,INK,14,true)
	c.draw_line(Vector2(1,-18),tip,EDGE,9,true)
	c.draw_line(Vector2(1,-18),tip,ICE,2,true)
	c.draw_set_transform(Vector2.ZERO)


static func mist(c: Node2D, p: Vector2, t: float):
	for i in 10:
		var life := fposmod(t*.48+i*.37,1.)
		var at := p+Vector2(sin(i*9+life*4)*19+life*life*47,cos(i*3)*10-life*145)
		c.draw_circle(at,11+life*28,Color(.78,.89,1.,.135*(1.-life)))


static func scorch(c: Node2D, p: Vector2, radius: float, debris: bool):
	c.draw_set_transform(p,0,Vector2(1,.5))
	var poly := PackedVector2Array()
	for i in 24:
		var v := Vector2.from_angle(i*TAU/24.)
		var r := radius*(.78+sin(i*11+p.x)*.2)
		poly.append(v*r)
		c.draw_line(v*r*.53,v*r*1.46,Color("08071389"),4,true)
	c.draw_colored_polygon(poly,Color("0b071eae"))
	for i in 16:
		var v := Vector2.from_angle(i*2.4)
		var center := v*(.38+i*.047)*radius
		var color := Color("575577") if debris else Color("96524787")
		var sz := 12. if debris else 4.
		c.draw_colored_polygon([center-v*sz,center+v*sz,center+v.orthogonal()*sz*.63],color)
	c.draw_set_transform(Vector2.ZERO)


static func graffiti(c: Node2D, p: Vector2, title: String, index: int):
	var tint: Color = [PINK,ICE,GOLD,Art.VIOLET][index%4]
	c.draw_set_transform_matrix(Transform2D(Vector2(.94,-.34),Vector2(.45,.65),p))
	for i in 36:
		var a := Vector2(sin(i*74.)*133,cos(i*5.8)*54)
		c.draw_circle(a,1+i%4,Color(tint,.6))
	for i in 7:
		c.draw_line(Vector2(-117+i*6,-26+i*10),Vector2(112-i*3,-35+i*10),Color("140d21de"),16,true)
	var font := ThemeDB.fallback_font
	var size := mini(36,floori(220.*36./font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x))
	c.draw_string_outline(font,Vector2(-126,11),title,HORIZONTAL_ALIGNMENT_CENTER,252,size,6,INK)
	c.draw_string(font,Vector2(-126,11),title,HORIZONTAL_ALIGNMENT_CENTER,252,size,Art.WHITE)
	c.draw_polyline([Vector2(-30,-40),Vector2(-41,-69),Vector2(-11,-53),Vector2(1,-78),Vector2(19,-52),Vector2(42,-68),Vector2(29,-39),Vector2(-30,-40)],tint,5,true)
	c.draw_line(Vector2(-127,28),Vector2(121,-24),tint,5,true)
	c.draw_line(Vector2(-122,40),Vector2(95,23),tint,5,true)
	for i in 7:
		var a := Vector2(27*i-96,38-i*2)
		c.draw_line(a,a+Vector2.DOWN*(6+(i*13)%28),tint,3,true)
	c.draw_set_transform(Vector2.ZERO)
