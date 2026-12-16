extends RefCounted
## Local coordinates in the plane of a sign or wall. Floors and rotors
## are foreshortened separately to keep their rotation circular in world space.
const INK := Color("0b0c20")
const EDGE := Color("67799b")
const PINK := Color("ff52ab")
const GOLD := Color("ffbf55")
const ICE := Color("6af4ed")
const VIOLET := Color("b79bff")
const WHITE := Color("fff2f8")
const Metro = preload("res://scripts/metro_ui.gd")


static func wall(c: Node2D, at: Vector2, slope: float):
	c.draw_set_transform_matrix(Transform2D(Vector2(1,slope),Vector2.DOWN,at))


static func panel(c: Node2D, box: Rect2, fill: Color, border := INK, width := 3.):
	c.draw_rect(box,fill)
	c.draw_rect(box,border,false,width)


static func tube(c: Node2D, a: Vector2, b: Vector2, col: Color, size := 3.):
	c.draw_line(a,b,Color(col,.10),size+13,true)
	c.draw_line(a,b,Color(col,.25),size+5,true)
	c.draw_line(a,b,col,size,true)


static func fan(c: Node2D, center: Vector2, t: float):
	c.draw_set_transform(center,0,Vector2(1,.5))
	c.draw_circle(Vector2.ZERO,46,INK)
	c.draw_circle(Vector2.ZERO,42,EDGE,false,3,true)
	for i in 5:
		var v := Vector2.from_angle(t*3.5+i*TAU/5)
		var h := v.orthogonal()
		c.draw_colored_polygon([v*6,v*32-h*15,v*36+h*3,v*8+h*6],Color("6288a1"))
		c.draw_line(v*32-h*14,v*36+h*2,ICE,2,true)
	c.draw_circle(Vector2.ZERO,11,INK)
	c.draw_circle(Vector2.ZERO,6,ICE)
	c.draw_set_transform(Vector2.ZERO)


static func spectator(c: Node2D, x: float, y: float, t: float, look: float, hood: Color):
	var p := Vector2(x,y+sin(t*3)*2)
	var head := p+Vector2(look*6,-27)
	c.draw_circle(p,22,INK)
	c.draw_circle(p,18,hood)
	c.draw_circle(head,21,INK)
	c.draw_circle(head,18,hood.lightened(.12))
	c.draw_circle(head+Vector2(look*4,3),14,INK)
	for i in [-1,1]:
		var eye := head+Vector2(look*8+i*5,3)
		c.draw_line(eye,eye+Vector2(0,4),GOLD,3,true)
		var hand := p+Vector2(i*21,3)
		c.draw_line(hand,p,INK,12,true)
		c.draw_circle(hand,6,Color("ffac89"))


static func kiosk(c: Node2D, t: float, tint: Color, watching: bool, look: float, broken: bool, dark: bool):
	# Side wall, roof, then the glazed counter and an inset drink dispenser.
	wall(c,Vector2(108,54),-.5)
	panel(c,Rect2(0,-166,78,166),Color("202641"))
	for i in 6:
		c.draw_line(Vector2(13,-54+i*6),Vector2(64,-54+i*6),INK,3)
	panel(c,Rect2(12,-138,49,62),Color("363455"))
	for i in 3:
		c.draw_rect(Rect2(20,-131+i*16,33,9),tint if not dark and i==int(t*3)%3 else INK)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_colored_polygon([Vector2(-108,-220),Vector2(-30,-259),Vector2(186,-151),Vector2(108,-112)],Color("424662"))
	c.draw_polyline([Vector2(-108,-220),Vector2(-30,-259),Vector2(186,-151),Vector2(108,-112)],EDGE,4,true)
	fan(c,Vector2(39,-186),t)
	wall(c,Vector2.ZERO,.5)
	panel(c,Rect2(-108,-166,216,166),Color("252846"))
	panel(c,Rect2(-99,-129,126,86),Color("131025" if dark or broken else "864663"),INK,6)
	if watching and not broken and not dark:
		spectator(c,-65,-70,t,look,Color("9d417b"))
		spectator(c,-15,-71,t+3.,look,Color("355db9"))
	if broken:
		for side in [-1,1]:
			var y := -125. if side==-1 else -47.
			for i in 7:
				var a := Vector2(-96+i*17,y)
				c.draw_colored_polygon([a,a+Vector2(6,-side*(10+i*11%19)),a+Vector2(15,0)],Color("8ccfe0ab"))
		c.draw_polyline([Vector2(-95,-75),Vector2(-72,-89),Vector2(-62,-81),Vector2(-52,-94)],ICE,2,true)
	else:
		c.draw_colored_polygon([Vector2(-87,-126),Vector2(-65,-126),Vector2(-88,-46),Vector2(-97,-46)],Color("deefff25"))
		c.draw_line(Vector2(-39,-127),Vector2(-39,-44),INK,7)
	panel(c,Rect2(-105,-49,136,12),EDGE)
	for i in 3:
		c.draw_rect(Rect2(-96,-29+i*7,105,3),INK)
	panel(c,Rect2(33,-137,66,131),Color("613766"))
	panel(c,Rect2(39,-130,54,79),INK,EDGE,2)
	for row in 3:
		for col in 4:
			var x := 43+col*12
			var y := -122+row*23
			var lit: bool = not dark and (row+int(t*2))%3==0
			var color: Color = [PINK,ICE,GOLD,VIOLET][(row+col)%4]
			c.draw_rect(Rect2(x,y,8,14),color if lit else color.darkened(.53))
			c.draw_rect(Rect2(x,y+4,8,4),WHITE if lit else EDGE)
	c.draw_rect(Rect2(42,-36,34,18),INK)
	c.draw_circle(Vector2(87,-32),5,ICE if not dark and sin(t*5)>0 else INK)
	panel(c,Rect2(-113,-167,226,31),INK,EDGE,2)
	if not dark:
		tube(c,Vector2(-108,-139),Vector2(105,-139),tint)
		c.draw_string(Metro.font(),Vector2(-107,-144),"NITE    /    24H",HORIZONTAL_ALIGNMENT_CENTER,214,15,tint)
	c.draw_set_transform(Vector2.ZERO)


static func ad(c: Node2D, t: float, variation: int, broken: bool, dark: bool):
	wall(c,Vector2.ZERO,-.5)
	for side in [-1,1]:
		var x: int = side*72
		panel(c,Rect2(x-8,-78,16,78),EDGE)
		c.draw_rect(Rect2(x-16,-8,32,9),INK)
	panel(c,Rect2(-125,-176,250,122),Color("34314b"),INK,6)
	panel(c,Rect2(-117,-168,234,106),INK,EDGE,2)
	if broken:
		for i in 6:
			c.draw_rect(Rect2(-108+i*39,-158,22,81),Color("191f38"))
		c.draw_polyline([Vector2(-91,-168),Vector2(5,-120),Vector2(-41,-104),Vector2(25,-58)],EDGE,4,true)
		c.draw_polyline([Vector2(5,-120),Vector2(36,-113),Vector2(62,-154)],EDGE,2,true)
		c.draw_line(Vector2(39,-55),Vector2(42,-14),INK,5,true)
		if fmod(t,4.)<.12:
			c.draw_circle(Vector2(42,-13),5,GOLD)
	elif not dark:
		var k := (variation+int(t/4))%3
		var hue: Color = [PINK,ICE,GOLD][k]
		var text: String = ["SODA","METRO","NOVA"][k]
		var caption: String = ["AFTER DARK","EXPRESS  07","STEREO"][k]
		c.draw_rect(Rect2(-115,-166,230,102),Color(hue,.11))
		for i in 13:
			c.draw_rect(Rect2(-114,-165+i*8,228,2),Color(hue,.11))
		for i in 3:
			var x := -102+i*14
			c.draw_polyline([Vector2(x,-136),Vector2(x+13,-116),Vector2(x,-96)],hue if i==int(t*5)%3 else hue.darkened(.56),6,true)
		c.draw_string(Metro.font(),Vector2(-41,-111),text,HORIZONTAL_ALIGNMENT_CENTER,147,25,WHITE)
		c.draw_string(Metro.font(),Vector2(-43,-84),caption,HORIZONTAL_ALIGNMENT_CENTER,148,12,hue)
		var scan := -161+fmod(t*68,91.)
		c.draw_rect(Rect2(-113,scan,226,5),Color(WHITE,.13))
		tube(c,Vector2(-116,-169),Vector2(116,-169),hue)
		tube(c,Vector2(-116,-61),Vector2(116,-61),hue)
	c.draw_set_transform(Vector2.ZERO)


static func signal_post(c: Node2D, t: float, dark: bool):
	c.draw_line(Vector2.ZERO,Vector2(0,-203),INK,14)
	c.draw_line(Vector2(-2,0),Vector2(-2,-203),EDGE,4)
	panel(c,Rect2(-25,-235,50,116),Color("23283d"))
	var phase := fmod(t,14.)
	var live := 0 if phase<6 else (2 if phase<12 else 1)
	for i in 3:
		var hue: Color = [Color("ff476e"),GOLD,ICE][i]
		var p := Vector2(0,-212+35*i)
		c.draw_circle(p,16,INK)
		c.draw_circle(p,12,hue.darkened(.78))
		if not dark and i==live:
			c.draw_circle(p,25,Color(hue,.13))
			c.draw_circle(p,12,hue)
			c.draw_circle(p-Vector2(3,3),5,WHITE)
