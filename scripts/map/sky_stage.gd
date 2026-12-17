extends "res://scripts/map/arena_stage.gd"
## Afterimage, The Ivory Hall, Spectrum Heliport and District 00.
const WINE := Color("661845")
const BRASS := Color("995237")


func _draw():
	match arena:
		"prism": _disco()
		"crescendo": _organ()
		"rgb01": _roof()
		"zero": _blueprint()


func _disco():
	var beat := pow(.5+.5*cos(t*PI*4),4)
	if action=="bass": beat = 1.
	for s in [-1,1]:
		var hue := ICE if s<0 else PINK
		for i in 4:
			var x := 402+i*240
			face(s,x,-190)
			var h := 371 if i%2==0 else 263
			box(0,-h,202,h,35,Color("2c2354"))
			for y in [-102,87-h]:
				var p := Vector2(101,y)
				var r := 83. if y==-102 else 54.
				if h<300 and y!=-102: continue
				draw_circle(p,r+7,INK)
				ring(p,r,hue,5)
				draw_circle(p,r*.82,STEEL)
				draw_circle(p,r*.63,INK)
				draw_circle(p,r*(.32+.13*beat),hue)
				draw_arc(p,r*.51,1.,2.7,17,Color.WHITE,5,true)
			# Searchlights stay above the crowd, off the damage plane.
			crown(s*(x+100),(x+100)*.5-h-190)
			var end := Vector2(-s*(155+222*sin(t*1.6+i)), -215.)
			draw_polygon([Vector2(-12,0),Vector2(12,0),end+Vector2(79,0),end-Vector2(79,0)],
				[Color(hue,.6),Color(hue,.6),Color(hue,0),Color(hue,0)])
			bulb(Vector2.ZERO,16,hue)
	crown(0,-400)
	for i in 3:
		var w := 243.+i*98
		var tri := PackedVector2Array([Vector2(-w,-177),Vector2(w,-177),Vector2(0,183+i*69),Vector2(-w,-177)])
		draw_polyline(tri,INK,35,true)
		draw_polyline(tri,ICE if i==1 else PINK,14,true)
	draw_line(Vector2(0,-327),Vector2.ZERO,STEEL,18)
	draw_circle(Vector2.ZERO,228,INK)
	ring(Vector2.ZERO,223,VIOLET,8)
	# Latitude strips shorten near the poles. Longitude moves continuously.
	for row in range(-6,6):
		var a := row*PI/12
		var b := a+PI/12
		for col in 13:
			var u := -PI*.5+(col-1+fposmod(t*1.8,1.))*PI/12
			var v := minf(PI*.5,u+PI/12-.014)
			u = maxf(-PI*.5,u)
			if sin(v)-sin(u)<.001: continue
			var corners := PackedVector2Array()
			# Leave a small cap at each pole so all four vertices are distinct.
			for ab in [Vector2(a+.009,u),Vector2(a+.009,v),Vector2(b-.009,v),Vector2(b-.009,u)]:
				corners.append(Vector2(cos(ab.x)*sin(ab.y),sin(ab.x))*214.)
			var tone := ICE.lerp(PINK,.5+.5*sin(u+1.8*a))
			var reflection := pow(maxf(0.,cos(4*u+sin(5*a)+t)),5)
			draw_colored_polygon(corners,tone.darkened(.72-.5*absf(sin(u*2.-a))).lerp(CREAM,reflection*.94))
	for i in 7:
		var a := t*.53+i*TAU/7
		star(Vector2(cos(a),sin(a))*203,24+21*sin(t*5+i),Color.WHITE)
	flat()
	for i in 24:
		var a := i*TAU/24+t*.23
		var c := PINK if i%2 else ICE
		draw_arc(Vector2.ZERO,214+beat*38,a,a+.12,8,Color(c,.49),10,true)


func _organ():
	var lit: int = board.lit
	var hue: Color = Board.KEY_COLORS[lit] if lit>=0 else VIOLET
	for s in [-1,1]:
		face(s,0,-182)
		# Fluted velvet, gold cords and a bank of playable organ pipes.
		for i in 35:
			var x := i*39
			var height := 284+int(156*absf(cos(i*.19)))
			draw_rect(Rect2(x,-height,40,height),WINE.darkened(.34+.3*sin(i*1.9)))
			draw_rect(Rect2(x,-height,9,height),Color(PINK,.22))
			draw_circle(Vector2(x+19,-height),21,BRASS)
		for j in 12:
			var x := 304+j*85
			var h := 510.-j*22.+sin(j*.82)*78
			var color: Color = Board.KEY_COLORS[j/2]
			var enabled := j/2==lit
			box(x,-h,65,h-13,12,BRASS)
			draw_rect(Rect2(x+8,-h+4,33,h-23),GOLD.darkened(.21))
			draw_rect(Rect2(x+17,-h+4,10,h-23),CREAM)
			draw_rect(Rect2(x+2,-h+28,61,33),INK)
			draw_rect(Rect2(x+7,-h+34,51,20),color if enabled else WINE)
			box(x-3,-h-14,71,21,9,CREAM)
			if enabled: tube(Vector2(x+31,-h+74),Vector2(x+31,-37),color,21)
		for i in 3:
			draw_arc(Vector2(442+i*357,-267),199,.51,PI-.51,36,GOLD,5,true)
		box(0,-44,1344,44,19,BRASS)
		tube(Vector2(0,-15),Vector2(1330,-15),hue)
	crown(0,-411)
	draw_circle(Vector2.ZERO,260,INK)
	for r in [254,228,91]: ring(Vector2.ZERO,r,GOLD,9)
	for i in 12:
		var a := i*TAU/12
		var d := Vector2.RIGHT.rotated(a)
		var c: Color = Board.KEY_COLORS[i/2]
		var petal := PackedVector2Array([d*90,d*151+d.orthogonal()*38,d*225,d*151-d.orthogonal()*38,d*90])
		draw_colored_polygon(petal,c if lit==i/2 else c.darkened(.44+.21*sin(t*3+i)))
		draw_polyline(petal,GOLD,4,true)
		bulb(d*242,9,c)
	# A pair of gold quavers in the rose window.
	draw_polyline([Vector2(-35,32),Vector2(-35,-38),Vector2(42,-56),Vector2(42,20)],CREAM,13,true)
	draw_circle(Vector2(-48,33),19,CREAM)
	draw_circle(Vector2(28,20),19,CREAM)
	for i in 6:
		var tile: Vector2i = Board.KEYS[i]
		if board.disabled.has(tile): continue
		flat(Board.pos(tile),PI/4)
		var col: Color = Board.KEY_COLORS[i]
		for k in 4:
			var corner := Vector2(88,88).rotated(k*PI*.5)
			draw_polyline([corner*Vector2(.47,1),corner,corner*Vector2(1,.47)],col,7,true)


func _roof():
	# The spectral sun is cut into horizontal interference bands.
	crown(0,-387)
	for r in [348,313,285]: draw_circle(Vector2.ZERO,r,Color(PINK,.066))
	for i in 48:
		var y := (i-24)*11.
		var half := sqrt(maxf(0.,264.*264.-y*y))
		draw_rect(Rect2(-half,y,half*2,11.-maxf(0.,(i-19)*.23)),GOLD.lerp(PINK,i/47.))
	for s in [-1,1]:
		for j in 14:
			var x := j*93.+31
			var h := 164.+fposmod(j*173.+s*44.,214.)
			if j<3: h = 165.+j*27.
			face(s,x,-181)
			box(0,-h,99,h,25,Color("1e1c42"))
			for k in 6:
				draw_rect(Rect2(8,-32-k*26,73,10),Color(ICE if (k+j)%3 else PINK,.22))
		face(s,921,-180)
		box(-47,-370,95,370,29,STEEL)
		box(-118,-427,236,95,33,INK)
		for i in 5:
			draw_rect(Rect2(i*44-107,-415,38,65),ICE.darkened(.17*i))
		crown(s*921,460-617)
		draw_line(Vector2.ZERO,Vector2(0,-130),SILVER,8)
		bulb(Vector2(0,-130),14,Color("ff464a") if int(t*2)%2 else Color("87364c"))
		for i in 5:
			var a := t*1.9+i*TAU/5
			var tip := Vector2(133*cos(a),33*sin(a))-Vector2(0,72)
			tube(Vector2(0,-72),tip,Board.KEY_COLORS[i],5)
	# A winged patrol drone crosses the sun, banking on its return leg.
	crown(sin(t*.55)*594,-487+cos(t*1.1)*44,.13*sin(t*1.1))
	for s in [-1,1]:
		draw_line(Vector2.ZERO,Vector2(139*s,-12),INK,27,true)
		draw_line(Vector2(105*s,-15),Vector2(105*s,-55),INK,16)
		draw_line(Vector2(105*s,-55),Vector2(105*s+87*cos(t*17),-55),INK,10)
		draw_line(Vector2(105*s,-55),Vector2(105*s-87*cos(t*17),-55),INK,10)
		bulb(Vector2(s*133,-9),7,ICE if s<0 else PINK)
	draw_colored_polygon([Vector2(-66,-21),Vector2(0,-52),Vector2(66,-21),Vector2(39,32),Vector2(-39,32)],INK)
	tube(Vector2(-35,-8),Vector2(35,-8),ICE,8)
	flat()
	var sweep := t*(1.1+intensity*.8)
	for i in 14:
		var a := sweep-i*.036
		draw_colored_polygon([Vector2.ZERO,Vector2.RIGHT.rotated(a)*285,Vector2.RIGHT.rotated(a-.036)*285],Color(ICE,.19-i*.013))


func _cube(at: Vector2, r: float, hue: Color):
	var a := Vector2(r,r*.5)
	var b := Vector2(-r,r*.5)
	var c := Vector2(0,-r)
	for face_points in [[at,at+a,at+a+b,at+b,at],[at,at+b,at+b+c,at+c,at],[at,at+c,at+a+c,at+a,at]]:
		draw_colored_polygon(face_points,INK)
		draw_polyline(face_points,hue,maxf(2.,r*.04),true)
	draw_colored_polygon([at+c,at+b+c,at,at+a+c],Color(hue,.46))


func _blueprint():
	var split := 1. if action=="rebuild" else intensity
	crown(0,-427)
	for i in 3:
		var r := 201+43*i
		for j in 8:
			var a := j*TAU/8+t*.14*(1 if i%2 else -1)
			draw_arc(Vector2.ZERO,r,a,a+.65,19,Color(CREAM,.68),3,true)
	for s in [-1,1]:
		for i in 10:
			var x: float = s*(404+i*96)
			var y := absf(x)*.5-413+sin(t*2+i)*55
			for j in 3:
				_cube(Vector2(x,y+85*j),39,Color("c9cdef"))
	# Exploded axonometric drawing. Perspective and orbit match the tile axes.
	for y in [1,0,-1]:
		for x in [-1,0,1]:
			for z in [-1,0,1]:
				var at := Vector2((x-z)*56,(x+z)*28+y*62)*(1.25+.5*split+.09*sin(t*2.))
				_cube(at,53,ICE if y==0 and x==z else Color.WHITE)
	flat()
	for i in 8:
		var a := i*PI/4+t*.14
		draw_arc(Vector2.ZERO,366,a,a+.65,24,Color(Color.WHITE,.37),4,true)
		draw_arc(Vector2.ZERO,385,-a,-a+.4,18,Color(ICE,.32),3,true)
