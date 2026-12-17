extends "res://scripts/map/arcade_floor.gd"
const KEYS := [Vector2i(1,2),Vector2i(3,2),Vector2i(5,2),Vector2i(7,2),Vector2i(2,5),Vector2i(6,5)]
const KEY_COLORS := [Color("ff4264"),Color("ff9834"),Color("44adff"),Color("bc6aff"),Color("50ff99"),Color("ff67c1")]
const BINS := [Vector2i(1,1),Vector2i(4,1),Vector2i(7,1),Vector2i(1,4),Vector2i(7,4),Vector2i(1,7),Vector2i(4,7),Vector2i(7,6)]
const VALVES := [Vector2i(2,4),Vector2i(6,4)]
const DRAINS := [Vector2i(1,2),Vector2i(7,2),Vector2i(1,6),Vector2i(7,6)]
const LIME := Color("aee532")
const WHITE := Color("fff4de")
var lit := -1

static func deck(t: Vector2i) -> bool:
	return (t.x in [2,6] and t.y in range(1,8)) or (t.y in [1,3,5,7] and t.x in range(2,7))

func _draw() -> void:
	var hue: Color = {"rummage":LIME,"sold_out":GOLD,"crescendo":PURPLE,"toxolotl":CYAN}[arena]
	for x in 9:
		for y in 9:
			var t := Vector2i(x,y)
			var p := pos(t)
			var dark := Color("23243a")
			if arena=="rummage": dark = Color("383337")
			if arena=="toxolotl": dark = Color("102632")
			if (x+y)%2: dark = dark.lightened(.06)
			if arena=="crescendo":
				dark = Color("181022") if x in [1,2,4,5,6] and y%5<3 else Color("cec4b9")
			draw_colored_polygon(diamond(p,.993),dark)
			draw_polyline(diamond(p,.99),Color(DARK,.8),3,true)
			match arena:
				"crescendo":
					# Ivory bevel and ebony lip along the playable keys.
					var edge := diamond(p,.94)
					draw_polyline([edge[1],edge[2],edge[3]],Color(DARK,.48),10,true)
					draw_polyline([edge[3],edge[0],edge[1]],Color(WHITE,.28),5,true)
					var id := KEYS.find(t)
					if id>=0:
						var c: Color = KEY_COLORS[id]
						if id==lit: draw_colored_polygon(diamond(p,.98),c)
						draw_colored_polygon(diamond(p,.56),DARK)
						draw_polyline(diamond(p,.58),c if not disabled.has(t) else STEEL_GREY,6,true)
						draw_string(ThemeDB.fallback_font,p-Vector2(54,-13),["!","»","+","Ⅱ","○","♥"][id],HORIZONTAL_ALIGNMENT_CENTER,108,38,c)
					else:
						draw_line(p+Vector2(-115,0),p-Vector2(0,58),Color(GOLD,.54),3,true)
						if y in [0,8]:
							draw_polyline(diamond(p,.16),Color(GOLD,.72),5,true)
				"rummage":
					if t in BINS: _bin(p)
					else:
						for k in 5:
							var d := p+Vector2(69*sin(x*63+y*k),29*cos(y*8+k))
							draw_circle(d,6+k*2,Color("28212d"))
							draw_line(d,d+Vector2(14,-4),Color("858043"),5)
						if (x+2*y)%5==0:
							draw_colored_polygon(diamond(p,.37),Color("616728"))
							draw_polyline(diamond(p,.36),Color("97a039"),4)
				"sold_out":
					if x in [2,6]: draw_dashed_line(p+Vector2(-77,38),p+Vector2(77,-38),GOLD,9,26)
					if t in DRAINS:
						draw_colored_polygon(diamond(p,.73),DARK)
						draw_polyline(diamond(p,.73),STEEL_GREY,6)
						for j in range(-4,5):
							var a := p+Vector2(10*j,5*j)
							draw_line(a-Vector2(44,-22),a+Vector2(44,-22),STEEL_GREY,6)
					elif y==4:
						draw_polyline([p+Vector2(-29,4),p+Vector2(0,-11),p+Vector2(29,4)],GOLD,7)
				"toxolotl":
					if not deck(t):
						draw_colored_polygon(diamond(p,.84),Color("0c4048"))
						draw_polyline(diamond(p,.86),Color(CYAN,.21),3)
						for j in 3:
							var at := p+Vector2(0,j*15-15)
							draw_arc(at,34+j*12,.38,1.48,12,Color(CYAN,.21),3,true)
	if arena in ["sold_out","rummage"]:
		_floor_badge(hue)
	if arena=="toxolotl":
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
		for r in [312,294,269,242]:
			draw_circle(Vector2.ZERO,r,[DARK,STEEL_GREY,Color("34412f"),Color("799e29")][[312,294,269,242].find(r)])
		for i in 32:
			var pt := Vector2.RIGHT.rotated(i*2.37)*(74+i*5)
			draw_circle(pt,9+i%4*3,LIME,false,4)
		draw_set_transform(Vector2.ZERO)
	for scale_factor in [8.78,8.93]: draw_polyline(diamond(Vector2.ZERO,scale_factor),hue,6,true)
	for s in [-1,1]:
		for i in 9:
			var base := Vector2(s*(i+.5)*Grid.W,(i-8.5)*Grid.H)
			draw_set_transform_matrix(Transform2D(Vector2(1,s*.5),Vector2.DOWN,base))
			draw_rect(Rect2(-75,-105,150,102),DARK)
			draw_rect(Rect2(-72,-102,144,96),hue,false,4)
			if i%3==1:
				var title: String = {"rummage":"SCRAP","toxolotl":"BIO","sold_out":"SODA","crescendo":"IVORY"}[arena]
				draw_string(ThemeDB.fallback_font,Vector2(-72,-42),title,HORIZONTAL_ALIGNMENT_CENTER,144,29,hue)
			else:
				match arena:
					"rummage":
						for k in 3:
							var at := Vector2(-39+k*39,-31-k%2*14)
							draw_circle(at,31,Color("412f4b"))
							draw_line(at,at+Vector2(0,-41),STEEL_GREY,6)
							draw_line(at-Vector2(10,32),at+Vector2(12,-32),LIME,6)
					"crescendo":
						for k in 7:
							draw_rect(Rect2(-62+18*k,-88,16,68),WHITE)
							if k in [0,1,3,4,5]: draw_rect(Rect2(-51+18*k,-88,10,39),DARK)
					"sold_out":
						for k in 5:
							draw_rect(Rect2(-59+k*25,-79,20,48),KEY_COLORS[k])
							draw_line(Vector2(-59+k*25,-51),Vector2(-40+k*25,-61),WHITE,5)
					"toxolotl":
						for k in 4: draw_line(Vector2(-61+30*k,-21),Vector2(-39+30*k,-84),LIME,16)
	draw_set_transform(Vector2.ZERO)

const STEEL_GREY := Color("898497")


func _floor_badge(hue: Color) -> void:
	# Worn paint under the encounter markers, projected in the floor plane.
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
	var ink := Color(hue,.47)
	draw_circle(Vector2.ZERO,262,Color(DARK,.54))
	draw_circle(Vector2.ZERO,239,ink,false,6,true)
	for i in 24:
		draw_arc(Vector2.ZERO,265,i*PI/12,i*PI/12+.205,6,ink,17,true)
	if arena=="sold_out":
		draw_polyline([Vector2(21,-83),Vector2(52,-155),Vector2(113,-155)],ink,16,true)
		draw_colored_polygon([Vector2(-94,-60),Vector2(94,-60),Vector2(65,143),Vector2(-65,143)],Color(RED,.54))
		draw_line(Vector2(-110,-74),Vector2(110,-74),ink,22,true)
		for i in 3:
			var p := Vector2(i*45-45,44)
			draw_line(p+Vector2(16,-50),p-Vector2(16,-50),ink,21,true)
	else:
		for i in 3:
			var angle := i*TAU/3
			draw_arc(Vector2.ZERO,130,angle,angle+1.45,18,ink,39,true)
			var tip := Vector2.RIGHT.rotated(angle+1.45)
			draw_colored_polygon([tip*63,tip*194,tip*130-tip.orthogonal()*74],ink)
	draw_set_transform(Vector2.ZERO)


func _bin(p: Vector2) -> void:
	draw_set_transform(p)
	draw_colored_polygon([Vector2(-51,-61),Vector2(51,-61),Vector2(40,18),Vector2(-40,18)],Color("605d69"))
	for i in range(-2,3): draw_line(Vector2(19*i,-55),Vector2(15*i,13),DARK,7)
	draw_set_transform(p-Vector2(0,64),0,Vector2(1,.44))
	draw_circle(Vector2.ZERO,56,STEEL_GREY)
	draw_circle(Vector2.ZERO,47,DARK)
	draw_arc(Vector2.ZERO,51,0,PI,18,LIME,7,true)
	draw_set_transform(p)
	for k in 4:
		draw_circle(Vector2(29-k*22,-86-k%2*9),4,LIME)
		draw_line(Vector2(-39+23*k,-45),Vector2(-39+23*k,-26+k*4),LIME,5)
	draw_set_transform(Vector2.ZERO)
