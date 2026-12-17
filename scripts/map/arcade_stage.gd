extends "res://scripts/map/arena_stage.gd"
## The Prize Pit, Channel Zero and The Food Court.
const RED := Color("ff3455")
const SODA := Color("ab193f")
const PRIZES := [GOLD,ICE,PINK,VIOLET,LIME]


func _draw():
	match arena:
		"pinch": _claw()
		"madame_static": _broadcast()
		"sold_out": _diner()


func _toy(at: Vector2, hue: Color, r: float):
	for s in [-1,1]:
		var ear := at+Vector2(.75*s,-.68)*r
		draw_circle(ear,r*.43,INK)
		draw_circle(ear,r*.34,hue)
		draw_circle(ear,r*.18,hue.darkened(.4))
	draw_circle(at,r*1.08,INK)
	draw_circle(at,r,hue.darkened(.29))
	draw_circle(at-Vector2(0,.1*r),r*.89,hue)
	for s in [-1,1]:
		var p := at+Vector2(.47*s,-.14)*r
		draw_circle(p,r*.13,INK)
		draw_circle(p-Vector2.ONE*r*.05,r*.042,Color.WHITE)
	draw_circle(at+Vector2(0,.25)*r,r*.32,CREAM)
	draw_circle(at+Vector2(0,.12)*r,r*.12,INK)


func _claw():
	for s in [-1,1]:
		face(s,344,-186)
		box(0,-276,998,270,31,Color("982251"))
		draw_rect(Rect2(23,-251,952,218),INK)
		for i in 9:
			var p := Vector2(92+i*102,-132+sin(i*3.8+t)*14)
			_toy(p,PRIZES[(i+(2 if s>0 else 0))%5],54 if i%2 else 65)
		for i in 4:
			var a := Vector2(74+235*i,-42)
			draw_line(a,a+Vector2(74,-204),Color(Color.WHITE,.13),31)
			draw_line(a+Vector2(33,0),a+Vector2(107,-204),Color(Color.WHITE,.22),7)
		for i in 16:
			bulb(Vector2(39+i*61,-260),8,CREAM if (i+int(t*6))%4 else GOLD)
	crown(0,-185)
	box(-360,-564,720,543,43,Color("bc234e"))
	draw_rect(Rect2(-324,-457,648,402),Color("351448"))
	tube(Vector2(-331,-480),Vector2(-331,-48),PINK)
	tube(Vector2(331,-480),Vector2(331,-48),PINK)
	badge("PRIZE PIT",Vector2(0,-510),78,CREAM)
	for s in [-1,1]:
		star(Vector2(242*s,-511),39,GOLD)
		bulb(Vector2(309*s,-513),13,ICE)
	for i in 37:
		var p := Vector2(-297+fposmod(i*231.,596.),-85+sin(i*71)*29)
		draw_circle(p,30,INK)
		draw_circle(p,26,PRIZES[i%5])
		draw_circle(p-Vector2(8,9),7,CREAM)
	var x := 155.*sin(t*1.2)
	var y := 87.+68.*cos(t*2.4)
	if action in ["drop","grab","jackpot"]: y = 170.
	box(x-75,-450,150,49,10,STEEL)
	tube(Vector2(x,-409),Vector2(x,-367+y),ICE,12)
	_toy(Vector2(x,-278+y),GOLD,79.)
	for s in [-1,1]:
		var path := PackedVector2Array([Vector2(x,-382+y),Vector2(x+s*111,-321+y),
			Vector2(x+s*101,-241+y),Vector2(x+s*63,-211+y)])
		draw_polyline(path,INK,38,true)
		draw_polyline(path,SILVER,25,true)
		draw_polyline(path,CREAM,6,true)
		draw_circle(path[1],21,INK)
		bulb(path[1],11,ICE)
	draw_circle(Vector2(x,-377+y),39,INK)
	bulb(Vector2(x,-377+y),25,RED)
	# Conveyor lamps chase toward each working chute, never through it.
	for tile in Board.CHUTES:
		if board.disabled.has(tile): continue
		var end := Board.pos(tile)
		flat(Vector2.ZERO,Vector2(end.x,end.y*2).angle())
		for s in [-1,1]:
			for i in 7:
				var p := Vector2(106+i*69,80*s)
				draw_line(p,p+Vector2(32,0),GOLD if int(t*7)%7==i else Color("815043"),7)


func _broadcast():
	var muted := action=="mute"
	var phosphor := SILVER if muted else ICE
	for s in [-1,1]:
		for i in 4:
			face(s,372+i*245,-184)
			var h := 218 if i%2 else 298
			box(0,-h,224,h,29,STEEL)
			draw_rect(Rect2(13,-h+14,198,h-41),INK)
			if i%2:
				for k in 7:
					draw_rect(Rect2(22+k*26,-h+20,26,h-73),[CREAM,GOLD,ICE,LIME,PINK,RED,VIOLET][k].darkened(.29))
				draw_rect(Rect2(18,-125,188,68),INK)
				face(s,372+i*245,-184,224)
				badge("MUTE" if muted else "ON AIR",Vector2(112,-91),36,RED if not muted else SILVER)
				face(s,372+i*245,-184)
			else:
				for j in 19:
					var v := 7.+(1.+sin(j*.85+t*4))*absf(cos(t+j*.1))*46.
					draw_line(Vector2(29+j*9,-158-v),Vector2(29+j*9,-158+v),phosphor if j%4 else VIOLET,5)
			tube(Vector2(18,-15),Vector2(201,-15),VIOLET,5)
	crown(0,-418)
	for s in [-1,1]:
		var tip := Vector2(179*s,-338)
		draw_line(Vector2(0,-173),tip,INK,24)
		draw_line(Vector2(0,-173),tip,SILVER,11)
		bulb(tip,17,PINK)
	box(-354,-224,708,445,47,Color("56456e"))
	box(-330,-201,553,398,8,INK)
	for i in 3:
		var pt := Vector2(278,-137+91*i)
		draw_circle(pt,38,INK)
		draw_circle(pt,29,SILVER)
		draw_line(pt,pt+Vector2.RIGHT.rotated(-i-t*.5)*26,INK,8)
	for i in 7: draw_rect(Rect2(242,105+i*14,72,8),INK)
	# A curved CRT, with rolling sync and an iris following the broadcast.
	for i in 65:
		var y := i*5.5-176.
		var half := 249.-31.*pow(absf(y)/176.,6)
		var value := fposmod(i-t*18,65.)
		draw_line(Vector2(-54-half,y),Vector2(-54+half,y),Color("402668") if value>6 else Color("6d428e"),5)
	var eye := Vector2(-55,0)
	var lid := .07 if muted else .2+.8*minf(1.,absf(cos(t*1.4))*7.)
	for s in [-1,1]:
		var points := PackedVector2Array()
		for i in 45:
			points.append(eye+Vector2((i-22)*9,s*sin(PI*i/44)*114*lid))
		draw_polyline(points,Color(phosphor,.2),29,true)
		draw_polyline(points,phosphor,11,true)
	if lid>.75:
		var focus := eye+Vector2(sin(t*1.6)*72,cos(t*2)*16)
		draw_circle(focus,71,INK)
		ring(focus,68,PINK,12)
		draw_circle(focus,31,phosphor)
		draw_circle(focus-Vector2(29,28),12,Color.WHITE)
	for i in 3:
		var y := -145+fposmod(t*105+i*89,290.)
		draw_rect(Rect2(-290,y,472,5+i*4),Color(phosphor,.21))
	for tile in Board.RELAYS:
		if board.disabled.has(tile): continue
		flat(Board.pos(tile))
		for i in 4:
			var a := i*PI/2+.59
			draw_arc(Vector2.ZERO,119,a,a+.38,9,Color(phosphor,.46),5,true)
	# Low-amplitude signals run out from the switchboard along its four buses.
	for i in 4:
		flat(Vector2.ZERO,PI*.25+i*PI*.5)
		var line := PackedVector2Array()
		for k in 80:
			var amp := 28. if action=="signal" else 12.
			var y := 0. if muted else sin(t*6-k*.51)*amp*sin(k*.23+t)
			line.append(Vector2(k*12,y))
		draw_polyline(line,Color(phosphor,.44),4,true)


func _diner():
	for s in [-1,1]:
		face(s,352,-188)
		box(0,-189,986,182,46,SODA)
		for j in 15:
			var x := j*65+8
			var hue := CREAM if j%2 else RED
			draw_rect(Rect2(x,-182,65,88),hue)
			draw_circle(Vector2(x+32,-93),32,hue.darkened(.08))
			bulb(Vector2(x+33,-28),7,GOLD if (int(t*5)+j)%4 else CREAM)
		face(s,615,-372)
		box(0,-152,423,162,30,Color("a72642"))
		draw_rect(Rect2(13,-141,397,138),INK)
		for i in 6:
			var c: Color = Board.KEY_COLORS[i]
			var x := 30+63*i
			var y := -106+sin(t*3+i)*6
			draw_rect(Rect2(x,y,43,77),c)
			draw_rect(Rect2(x+3,y+5,7,66),Color(CREAM,.56))
			for k in [y-5,y+73]: draw_rect(Rect2(x-2,k,47,9),SILVER)
			star(Vector2(x+22,y+37),16,CREAM)
	crown(0,-352)
	for s in [-1,1]:
		for i in 3:
			var p := Vector2(s*(232+i*49),-175+i*84)
			tube(p,p+Vector2(103*s,-62),GOLD,16)
			bulb(p+Vector2(124*s,-76),13,RED)
	# Oversized faceted soda cup and striped straw.
	draw_polyline([Vector2(50,-188),Vector2(112,-329),Vector2(243,-371)],INK,56,true)
	draw_polyline([Vector2(50,-188),Vector2(112,-329),Vector2(243,-371)],CREAM,37,true)
	for j in 4:
		draw_line(Vector2(51+j*15,-208-j*34),Vector2(89+j*15,-199-j*34),RED,13)
	draw_colored_polygon([Vector2(-205,-187),Vector2(205,-187),Vector2(142,207),Vector2(-142,207)],INK)
	for j in 12:
		var x := (j-6)*32
		var c := SODA.lerp(RED,.53+.43*sin(j*.49))
		draw_colored_polygon([Vector2(x,-181),Vector2(x+32,-181),Vector2((x+32)*.71,190),Vector2(x*.71,190)],c)
	box(-213,-234,426,73,22,CREAM)
	tube(Vector2(-221,-167),Vector2(221,-167),CREAM,12)
	draw_circle(Vector2(0,4),116,INK)
	ring(Vector2(0,4),111,GOLD,10)
	badge("POP!",Vector2.ZERO,70,CREAM)
	for i in 19:
		var age := fposmod(t*.48+i*.62,1.)
		var p := Vector2((213+sin(i*4.1)*65)*(-1 if i%2 else 1),-148-age*222)
		draw_circle(p,5+i%6*2,Color(GOLD,1.-age),false,3,true)
	# Checkerboard service lanes and illuminated drain surrounds.
	for s in [-1,1]:
		for i in 16:
			var p := Grid.project(s*3.98,i*.5-3.75)
			flat(p,PI*.25)
			for j in 2:
				draw_rect(Rect2((j-.5)*43-21,-54,42,108),Color(CREAM if (i+j)%2 else RED,.28))
	for tile in Board.DRAINS:
		flat(Board.pos(tile),PI*.25)
		for i in 4:
			var a := Vector2(92,92).rotated(i*PI/2)
			draw_polyline([a*Vector2(.46,1),a,a*Vector2(1,.46)],GOLD,7,true)
