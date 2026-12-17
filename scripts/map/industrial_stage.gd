extends "res://scripts/map/arena_stage.gd"
## Breaker Yard, The Rotten Mile and The Spillway.
const EMBER := Color("ff5d21")
const RUST := Color("974331")
const WATER := Color("13887f")


func _draw():
	match arena:
		"rampage": _forge()
		"rummage": _salvage()
		"toxolotl": _spillway()


func _stripes(x: float, y: float, count: int, hue: Color):
	for i in count:
		var a := Vector2(x+i*38,y)
		draw_colored_polygon([a,a+Vector2(21,0),a+Vector2(36,33),a+Vector2(15,33)],hue)


func _forge():
	# Plungers take turns. Both hit bottom on the boss's slam.
	for s in [-1,1]:
		for j in 2:
			face(s,625+j*467,-187)
			var phase := fposmod(t*.48+j*.5,.999)
			var reach := pow(sin(PI*phase),6)
			if action=="slam": reach = 1.
			box(0,-261,225,256,37,Color("4b2a36"))
			draw_rect(Rect2(16,-231,193,219),INK)
			for k in 6:
				draw_rect(Rect2(25,-47-k*29,175,17),EMBER.darkened(.23+k*.1))
			box(54,-395,114,241+reach*132,23,Color("606577"))
			draw_rect(Rect2(73,-360,20,204+reach*132),SILVER)
			box(-13,-386,251,94,47,RUST)
			tube(Vector2(5,-346),Vector2(219,-346),GOLD)
			box(11,-179+reach*132,205,42,17,STEEL)
			_stripes(19,-174+reach*132,5,GOLD)
			tube(Vector2(9,-10),Vector2(217,-10),EMBER,11)
		face(s,0,-190)
		box(0,-361,433,352,33,Color("582632"))
		for j in 5:
			draw_rect(Rect2(j*80+11,-326,67,295),INK)
			draw_rect(Rect2(j*80+17,-320,55,282),Color("a9341b"))
			for k in 10:
				var heat := .5+.45*sin(k*.6+j+t*5)
				draw_rect(Rect2(j*80+17,-316+k*28,55,24),EMBER.lerp(GOLD,heat))
	# Suspended drop hammer, die and hot billet.
	var stroke := pow(maxf(0.,sin(t*3.)),4)
	if action=="slam" or action=="overdrive": stroke = 1.
	crown(0,-185)
	box(-209,-38,418,75,30,STEEL)
	box(-154,-76,308,44,14,EMBER)
	tube(Vector2(-144,-63),Vector2(144,-63),GOLD,15)
	for s in [-1,1]:
		box(173*s-32,-432,64,406,12,STEEL)
		tube(Vector2(173*s,-411),Vector2(173*s,-64),EMBER)
	box(-80,-518,160,236+203*stroke,27,SILVER)
	draw_rect(Rect2(-60,-453,28,167+203*stroke),CREAM)
	box(-146,-323+203*stroke,292,52,23,STEEL)
	_stripes(-131,-313+203*stroke,7,GOLD)
	box(-230,-494,460,137,38,Color("ad332a"))
	badge("BREAKER",Vector2(0,-427),65,CREAM)
	for i in 28:
		var age := fposmod(t*1.3+i*.618,1.)
		var pos := Vector2((90+age*(i%5+1)*48)*(-1 if i%2 else 1),-80-age*(635-i*10)+age*age*458)
		draw_line(pos,pos+Vector2(4,-14),GOLD.lerp(EMBER,age),4,true)
	flat()
	for i in 8:
		var dir := Vector2.RIGHT.rotated(i*PI/4)
		var edge := dir.orthogonal()
		for j in 5:
			var p := dir*266+edge*(j-2)*40
			draw_line(p-edge*16,p+edge*16,Color(EMBER,.22+.38*stroke),11,true)
		for j in 3:
			var p := dir*(383+j*22)
			draw_line(p-edge*16,p+edge*16,Color(GOLD,.32),5)


func _salvage():
	# A gantry carries a crushed cab between the two sorting towers.
	for s in [-1,1]:
		face(s,806,-184)
		box(0,-268,406,265,47,Color("3b423a"))
		for i in 3:
			var p := Vector2(78+122*i,-148)
			draw_circle(p,57,INK)
			for k in 6:
				draw_arc(p,39,k*PI/3+t*s,k*PI/3+t*s+.6,6,Color("77775e"),24,true)
			draw_circle(p,14,SILVER)
		_stripes(18,-55,10,LIME)
		crown(364*s,-15)
		for x in [-49,49]:
			box(x-12,-565,24,525,11,RUST)
		for i in 5:
			var a := Vector2(-49 if i%2 else 49,-60-i*100)
			draw_line(a,a+Vector2(-a.x*2,-100),INK,32)
			draw_line(a,a+Vector2(-a.x*2,-100),RUST,19)
		bulb(Vector2(0,-671),13,LIME)
	crown(0,-596)
	box(-468,-62,936,88,24,Color("a86a29"))
	_stripes(-454,-43,24,INK)
	var travel := sin(t*.87)*196.
	var drop := 106.+55.*cos(t*1.74)
	if action=="magnet": drop = 55.
	crown(travel,-596)
	box(-96,-74,192,114,25,STEEL)
	for i in [-1,1]:
		draw_line(Vector2(i*53,42),Vector2(i*53,drop+62),INK,13)
		draw_line(Vector2(i*53,42),Vector2(i*53,drop+62),SILVER,4)
	for i in 5: bulb(Vector2(i*31-62,-16),7,LIME if (i+int(t*5))%5 else CREAM)
	crown(travel,-535+drop)
	box(-118,0,236,58,14,Color("726143"))
	tube(Vector2(-111,49),Vector2(111,49),LIME,9)
	for s in [-1,1]:
		for j in 3:
			draw_arc(Vector2(84*s,53),52+j*19,.04 if s>0 else 1.96,1.18 if s>0 else 3.1,12,Color(LIME,.35+.22*sin(t*6+j)),4,true)
	crown(travel,-458+drop,sin(t*.87)*.09)
	var cab := PackedVector2Array([Vector2(-180,70),Vector2(-135,58),Vector2(-73,0),Vector2(72,0),
		Vector2(117,53),Vector2(182,72),Vector2(173,138),Vector2(-173,138),Vector2(-180,70)])
	draw_colored_polygon(cab,Color("b05248"))
	draw_polyline(cab,INK,12,true)
	draw_line(Vector2(-159,88),Vector2(161,88),Color("e88e5e"),10)
	for s in [-1,1]:
		draw_colored_polygon([Vector2(s*8,12),Vector2(s*62,12),Vector2(s*93,54),Vector2(s*8,54)],INK)
		draw_line(Vector2(s*32,14),Vector2(s*54,50),STEEL,10)
		draw_circle(Vector2(s*107,130),43,INK)
		draw_circle(Vector2(s*107,130),24,SILVER)
		draw_circle(Vector2(s*107,130),14,STEEL)
		bulb(Vector2(s*167,100),8,GOLD)
	# Stencilled rings under the eight travel bins.
	for tile in Board.BINS:
		flat(Board.pos(tile))
		for i in 8:
			var a := i*TAU/8
			draw_arc(Vector2.ZERO,84,a,a+.47,9,Color(LIME,.48),8,true)


func _spillway():
	# Slag runs down the walls into perforated return channels.
	for s in [-1,1]:
		face(s,365,-185)
		for y in [-185,-115]:
			box(0,y,977,55,11,Color("2b5a64"))
			tube(Vector2(0,y+22),Vector2(978,y+22),LIME,4)
		for x in [467,902,1249]:
			face(s,x,-182)
			draw_circle(Vector2(0,-255),117,INK)
			draw_circle(Vector2(0,-255),102,STEEL)
			draw_circle(Vector2(0,-255),83,INK)
			draw_arc(Vector2(0,-255),96,PI,TAU,40,ICE,6,true)
			for i in 8:
				draw_circle(Vector2(0,-255)+Vector2.RIGHT.rotated(i*PI/4)*94,6,SILVER)
			for i in 10:
				var pt := Vector2(-70+i*14,-253-sin(PI*i/10)*36)
				draw_rect(Rect2(pt,Vector2(15,-pt.y)),WATER.lerp(LIME,.4+.29*cos(t*2+i)))
				var ripple := Vector2(pt.x+7,-245+fposmod(t*191+sin(71*i)*95,177.))
				draw_line(ripple,ripple+Vector2(0,36),LIME,4)
			box(-104,-32,208,29,5,STEEL)
			for i in 7: bulb(Vector2(-86+29*i,-35),6+sin(t*5+i)*3,LIME)
	# A life support cylinder with a floating, developing axolotl.
	crown(0,-431)
	draw_rect(Rect2(-213,-223,426,462),INK)
	for x in 25:
		draw_rect(Rect2(-200+16*x,-218,16,443),Color("123a4a").lerp(WATER,.56*sin(x*.131)))
	for i in 25:
		var p := Vector2(sin(i*49.7+t)*179,219-fposmod(i*137+t*(27+i*3),432))
		draw_circle(p,4+i%12,Color(LIME,.5),false,3,true)
	for y in [-235,189]:
		box(-235,y,470,62,25,STEEL)
		tube(Vector2(-211,y+32),Vector2(211,y+32),LIME,10)
	for s in [-1,1]:
		tube(Vector2(199*s,-173),Vector2(199*s,187),ICE,7)
		draw_line(Vector2(165*s,-171),Vector2(165*s,182),Color(ICE,.21),15)
	crown(0,-434+sin(t*2)*22,sin(t)*.12)
	draw_arc(Vector2(33,43),66,-.16,3.8,28,Color("f0619e"),36,true)
	for s in [-1,1]:
		for i in 3:
			var a := Vector2(s*84,-39+i*30)
			var tip := a+Vector2(s*(55-i*3),(i-1)*51)
			draw_line(a,tip,Color("e8408f"),24,true)
			bulb(tip,9,PINK)
	draw_circle(Vector2.ZERO,85,Color("ff81b2"))
	draw_circle(Vector2(0,-13),74,Color("ffc2ce"))
	for s in [-1,1]:
		draw_circle(Vector2(46*s,-6),15,INK)
		draw_circle(Vector2(46*s-4,-10),5,Color.WHITE)
	draw_arc(Vector2.ZERO,23,.61,PI-.61,16,INK,6,true)
	# Bubbles stop at the catwalks and stay below the actual acid warnings.
	for i in 58:
		var p := Vector2(fposmod(i*2.71,9.)-.5,fposmod(i*8.27,9.)-.5)
		if Board.deck(Vector2i(p.round())): continue
		flat(Grid.project(p.x-4,p.y-4))
		var f := fposmod(t*.42+i*.37,1.)
		draw_circle(Vector2.ZERO,12+f*45,Color(ICE,(1.-f)*.47),false,4,true)
