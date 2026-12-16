extends RefCounted
const Grind = preload("res://scripts/map/grind_rail.gd")
## Pavement art uses the same 2:1 floor projection as the collision grid.
const INK := Color("10132a")
const COLORS := {"water":"27c8ff","oil":"bd8bff","ice":"b1faff","steam":"aacada",
	"shock":"ffca32","gravity":"c560ff","belt":"ffd344","slime":"a4fb41",
	"heat":"ff573d","glass":"cee5ff","vent":"7bfaff","rail":"ff48ac","hole":"ff9843",
	"clinic":"66ffeb","garden":"60ff91","flux":"f694ff"}
const RIM := [Vector2(-150,0),Vector2(0,-75),Vector2(150,0),Vector2(0,75),Vector2(-150,0)]


static func floor_tile(c: Node2D, t: Dictionary, p: Vector2, time: float, warn: bool):
	var k: String = t.kind
	var tint := Color(COLORS[k])
	var live: bool = t.charge>time or t.burn>time
	var pulse := .5+.5*sin(15*time)
	if k=="shock" and warn:
		tint = Color("ff5936").lerp(Color.WHITE,pulse)
	if k=="heat":
		tint = Color("756777").lerp(Color("ff391b"),t.heat)
	if live:
		tint = Color("ff7723") if k=="oil" else Color("cdffff")
	c.draw_set_transform(p)
	c.draw_colored_polygon(RIM.slice(0,4),Color(INK,.82))
	c.draw_colored_polygon(RIM.slice(0,4),Color(tint,.48 if live or k=="ice" or (k=="shock" and warn) else .16))
	c.draw_polyline(RIM,Color(tint,.36),2,true)
	for i in 4:
		var a: Vector2 = RIM[i]
		var b: Vector2 = RIM[i+1]
		c.draw_line(a.lerp(b,.13),a.lerp(b,.32),tint,3,true)
	c.draw_set_transform(p,0,Vector2(1,.5))
	match k:
		"water","slime","oil":
			for i in 7:
				var point := Vector2(sin(i*8.3)*58,cos(i*2.7)*48)
				var f := fmod(i*.39+time*.47,1.)
				if k=="water":
					c.draw_arc(point,7+f*32,0,TAU,32,Color(tint,1-f),3,true)
				elif k=="oil":
					c.draw_circle(point,39,Color("0a0a1e"))
					c.draw_arc(point,35,i+f,i+f+2,18,Color.from_hsv(fmod(i*.14,1.),.65,.94,.72),4,true)
				else:
					c.draw_circle(point,24+sin(time+i)*8,Color(tint,.26))
					c.draw_circle(point,4+f*10,Color(tint,1-f),false,3,true)
		"ice","glass":
			for i in 4:
				var a: Vector2 = RIM[i]*Vector2(.85,1.7)
				var b: Vector2 = RIM[i+1]*Vector2(.85,1.7)
				c.draw_colored_polygon([a,b,Vector2(17,-21)],Color(tint,.11+i*.085))
				c.draw_line(a,Vector2(17,-21),Color.WHITE,2,true)
			if k=="glass":
				var edge := Vector2(t.axis.x-t.axis.y,t.axis.x+t.axis.y)*68
				c.draw_line(-edge,edge,INK,14,true)
				c.draw_line(-edge,edge,Color.WHITE,6,true)
			else:
				for i in 6:
					var v := Vector2.RIGHT.rotated(i*PI/3.)
					c.draw_line(Vector2.ZERO,v*54,Color.WHITE,5,true)
					for s in [-1,1]:
						c.draw_line(v*30,v*30+v.rotated(s*.8)*17,Color.WHITE,4,true)
		"clinic","garden":
			c.draw_circle(Vector2.ZERO,89,INK)
			c.draw_arc(Vector2.ZERO,83+6*pulse,0,TAU,48,tint,5,true)
			if k=="clinic":
				c.draw_rect(Rect2(-17,-54,34,108),tint)
				c.draw_rect(Rect2(-54,-17,108,34),tint)
			else:
				for i in 6:
					var leaf := Vector2.RIGHT.rotated(i*PI/3.+time*.3)
					c.draw_colored_polygon([leaf*9,leaf*36+leaf.orthogonal()*15,leaf*68,leaf*36-leaf.orthogonal()*15],tint)
				c.draw_circle(Vector2.ZERO,12,Color.WHITE)
		"gravity","flux":
			if k=="flux":
				var radius := fmod(time,2.)*.5
				c.draw_circle(Vector2.ZERO,95*(radius if fmod(time,4.)>=2. else 1-radius)+2,Color.WHITE,false,6,true)
			for i in 4:
				var angle := i*1.57+time*(i+1)
				c.draw_arc(Vector2.ZERO,22+i*21,angle,angle+4.9,48,tint,5,true)
			c.draw_circle(Vector2.ZERO,15,Color.WHITE)
		"steam","vent","hole":
			c.draw_circle(Vector2.ZERO,88,INK)
			c.draw_circle(Vector2.ZERO,87,tint,false,5,true)
			for i in range(-4,5):
				var half := sqrt(74.*74.-i*i*225.)
				c.draw_line(Vector2(-half,i*15),Vector2(half,i*15),Color(tint,.55),6,true)
			if k=="hole":
				c.draw_circle(Vector2.ZERO,56,INK)
				for i in 3:
					c.draw_line(Vector2(-25,i*23-28),Vector2(25,i*23-28),tint,6,true)
			elif k=="vent":
				for i in 3:
					var a := Vector2(0,65-i*45-fmod(time*85,45))
					c.draw_polyline([a+Vector2(-42,19),a-Vector2(0,8),a+Vector2(42,19)],tint,9,true)
		"heat","shock":
			for i in range(-3,4):
				var w := 113-absi(i)*25
				c.draw_rect(Rect2(-w,i*25-9,w*2,18),Color(tint,.28+t.heat*.65))
			if k=="shock":
				c.draw_colored_polygon([Vector2(8,-86),Vector2(-43,5),Vector2(-4,5),Vector2(-17,86),Vector2(48,-14),Vector2(8,-14)],tint)
				if warn:
					c.draw_circle(Vector2.ZERO,95,tint,false,5+pulse*5,true)
		"rail":
			# The field draws whole lanes after the paving. The guide and
			# placement thumbnails only have individual tiles.
			c.draw_set_transform(Vector2.ZERO)
			var half := Vector2(t.axis.x-t.axis.y,(t.axis.x+t.axis.y)*.5)*77.
			Grind.beam(c,p-half,p+half,time,false,true)
		"belt":
			var v := Vector2(t.axis.x-t.axis.y,t.axis.x+t.axis.y).normalized()
			c.draw_set_transform_matrix(Transform2D(v*Vector2(1,.5),v.orthogonal()*Vector2(1,.5),p))
			for side in [-1,1]:
				var y: int = side*64
				c.draw_line(Vector2(-110,y),Vector2(110,y),Color(tint,.3),21,true)
				c.draw_line(Vector2(-110,y),Vector2(110,y),tint,7,true)
			for i in 3:
				var pt := Vector2(-90+70*i+fmod(time*145,70),0)
				c.draw_polyline([pt+Vector2(-25,-40),pt,pt+Vector2(-25,40)],tint,8,true)
	c.draw_set_transform(Vector2.ZERO)


static func plume(c: Node2D, t: Dictionary, p: Vector2, time: float):
	if t.charge>time:
		for i in 3:
			var a := p+Vector2(-62+i*60,10)
			var b := a+Vector2(sin(time*48+i)*32,-49)
			c.draw_polyline([a,b,b+Vector2(-19,8),a-Vector2(0,92)],Color("98faff"),4,true)
		return
	var steam: bool = t.kind=="steam"
	for i in 22:
		var f := fmod(time*(.62 if steam else 1.7)+i*.391,1.)
		var at := p+Vector2(sin(i*7.3+f)*67+sin(f*6)*16,cos(i*13.)*20-f*(205 if steam else 110))
		if steam:
			c.draw_circle(at,23+f*42,Color(.78,.93,1.,.2*(1.-f)))
		else:
			c.draw_circle(at,29*(1.-f),Color(1.,.8-f*.7,.09,.72*(1.-f)))
