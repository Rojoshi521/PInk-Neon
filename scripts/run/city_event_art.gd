extends RefCounted
const ISO := Vector2(1,.5)
const INK := Color("10102a")
const PINK := Color("ff47af")
const CYAN := Color("56f2ff")
const GOLD := Color("ffd14e")
const Mint := Color("86ffad")
const Art = preload("res://scripts/map/city_art.gd")


static func sky(e,c: Control):
	var view := c.get_viewport_rect().size
	var hue: Color = e.EVENTS[e.active][2]
	var t: float = e.time
	if e.active=="train":
		var nearest := INF
		var goal: Node2D
		for crate in e.get_tree().get_nodes_in_group("train_cargo"):
			if crate.is_queued_for_deletion(): continue
			var distance: float = ((crate.global_position-e.actor.global_position)/ISO).length()
			if distance < nearest:
				nearest = distance
				goal = crate
		if goal: _guide(c,e,goal,view)
	if e.active in ["storm","rain"]:
		c.draw_rect(Rect2(Vector2.ZERO,view),Color(hue,.035+e.flash*.38))
		for i in 152:
			var at := Vector2(fposmod(i*317.-t*165,view.x),fposmod(i*233.+t*(720+i%4*130),view.y))
			var color := PINK if e.active=="rain" and i%2 else hue
			c.draw_line(at,at+Vector2(-5,16+i%18),Color(color,.38),2)
	if e.active=="gridlock" and is_instance_valid(e.vehicle) and not e.vehicle.dead:
		var dog = e.vehicle
		var bar := Rect2(view.x*.5-210,106,420,6)
		c.draw_rect(bar.grow(2),INK)
		bar.size.x *= dog.health/dog.max_health
		c.draw_rect(bar,dog.SIGNAL[clampi(dog.phase-1,0,2)])
	for side in [0.,view.x-5.]:
		c.draw_rect(Rect2(side,0,5,view.y),Color(hue,.45+.15*sin(t*3)))


static func _guide(c: Control,e,crate,view: Vector2):
	var target: Vector2 = crate.get_global_transform_with_canvas() * Vector2(0,-crate.lift-105.)
	var dir := (target-view*.5).normalized()
	var pos := (target-Vector2(0,62)).clamp(Vector2(145,174),view-Vector2(145,185))
	var offset: float = crate.lift-e.actor.height
	var hint := "ABOVE" if offset>=48 else ("BELOW" if offset<=-48 else "15 SCRAP")
	var arrow := pos.direction_to(target) if pos.distance_to(target)>10. else dir
	var tip := pos+arrow*(maxf(0.,absf(arrow.x)*88.)+38.+sin(e.time*5.)*4.)
	c.draw_rect(Rect2(pos-Vector2(111,18),Vector2(222,36)),INK)
	c.draw_rect(Rect2(pos-Vector2(111,18),Vector2(222,36)),GOLD,false,2.)
	c.draw_string(ThemeDB.fallback_font,pos+Vector2(-108,6),"CARGO   /   "+hint,HORIZONTAL_ALIGNMENT_CENTER,216,18,GOLD)
	c.draw_colored_polygon([tip+arrow*13.,tip-arrow*6.+arrow.orthogonal()*11.,tip-arrow*6.-arrow.orthogonal()*11.],GOLD)


static func _ellipse(c: CanvasItem,p: Vector2,r: float,col: Color,ratio := .5):
	c.draw_set_transform(p,0,Vector2(1,ratio))
	c.draw_circle(Vector2.ZERO,r,col,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)


static func floor_fx(e,c: Node2D):
	if e.active=="" or e.director.districts.active!="": return
	var t: float = e.time
	var center: Vector2 = c.to_local(e.point-Vector2(0,e.lift))
	match e.active:
		"rain":
			for i in e.puddles.size():
				var v: Array = e.puddles[i]
				var pos := c.to_local(v[0]-Vector2(0,v[1]))
				var tint := CYAN if i%2 else PINK
				c.draw_set_transform(pos,0,ISO)
				c.draw_circle(Vector2.ZERO,125,Color(tint,.17))
				for j in 12:
					var a := Vector2(cos(j*9.)*61,sin(j*2.4)*64)
					var f := fmod(t*1.8+j*.38+i*.31,1.)
					c.draw_arc(a,f*32+2,0,TAU,24,Color(tint,1-f),3,true)
					c.draw_line(a,a+Vector2(19+sin(t*7+j)*13,-4),Color(tint,.6),5)
		"train","flood":
			var v: Vector2 = e.axis
			c.draw_set_transform_matrix(Transform2D(v*ISO,v.orthogonal()*ISO,center))
			if e.active=="train":
				for i in range(-18,19):
					c.draw_line(Vector2(i*80,-115),Vector2(i*80,115),Color("63528899"),20)
				for y in [-90,90]:
					var a := Vector2(-1450,y)
					c.draw_line(a,Vector2(1450,y),INK,18)
					c.draw_line(a,Vector2(1450,y),GOLD,7)
			else:
				for j in 7:
					var p := Vector2(-550,j*245-735)
					c.draw_polyline([p+Vector2(-110,-66),p,p+Vector2(-110,66)],CYAN,13,true)
				if e.countdown<0:
					var x: float = -1450-e.countdown*1850.
					for j in 10:
						c.draw_rect(Rect2(x-310+j*31,-1250,31,2500),Color(.09,.56,.92,.08+j*.075))
					for i in 52:
						var p := Vector2(x-38+sin(t*12+i*.9)*26,i*48-1220)
						c.draw_circle(p,39+10*sin(i*71.+t),Color("a4ffff99"))
						c.draw_line(p,p-Vector2(55+i%4*35,0),Color("daffffaa"),7)
						c.draw_circle(p+Vector2(sin(i*26.+t*9)*54,26),6,Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)


static func world(e):
	var at: Vector2 = e.to_local(e.point-Vector2(0,e.lift))
	var t: float = e.time
	var hue: Color = e.EVENTS[e.active][2]
	match e.active:
		"storm":
			if e.countdown>e.WARNING and e.flash<=0: return
			e.draw_set_transform(at,0,ISO)
			e.draw_circle(Vector2.ZERO,e.RADIUS,Color(hue,.19))
			e.draw_arc(Vector2.ZERO,e.RADIUS,0,TAU,64,hue,6,true)
			if e.flash<=0:
				e.draw_arc(Vector2.ZERO,e.RADIUS*(1.-e.countdown/e.WARNING),0,TAU,64,Color.WHITE,4,true)
			else:
				e.draw_set_transform(at)
				var bolt := PackedVector2Array([Vector2(80,-1800),Vector2(-45,-540),Vector2(55,-565),Vector2(-40,-210),Vector2(35,-245),Vector2.ZERO])
				e.draw_polyline(bolt,Color(hue,e.flash*2.),42,true)
				e.draw_polyline(bolt,Color.WHITE,11,true)
		"supply","market":
			_cargo(e,at,t,hue)
		"ufo":
			var p := at+Vector2(0,-360+sin(t*4)*12)
			_ellipse(e,at,165,Color(Mint,.24))
			if e.countdown<2:
				e.draw_colored_polygon([p-Vector2(35,0),p+Vector2(35,0),at+Vector2(165,0),at-Vector2(165,0)],Color(Mint,.25))
				for i in 16:
					var f := fmod(i*.31+t,1.)
					e.draw_circle(at.lerp(p,f)+Vector2(sin(i*6.7)*(140-110*f),0),4,Mint)
			_ellipse(e,p-Vector2(0,36),71,INK,.89)
			_ellipse(e,p-Vector2(0,36),63,Color("17bfa7"),.89)
			_ellipse(e,p-Vector2(24,53),22,Color("adfff3"),.67)
			_ellipse(e,p,146,INK,.35)
			_ellipse(e,p,134,Color("8464c8"),.29)
			_ellipse(e,p,114,INK,.2)
			for i in 11:
				var a := t*2+i*TAU/11.
				_ellipse(e,p+Vector2(cos(a)*115,sin(a)*28),9,Mint,.8)
		"train":
			if e.countdown<0:
				var axis: Vector2 = e.axis*ISO
				for i in range(2,-1,-1):
					var p: Vector2 = at+axis*(-1450.-e.countdown*1850.-i*350.)
					_car(e,p,axis,i)
	e.draw_set_transform(Vector2.ZERO)


static func _car(c,p: Vector2,v: Vector2,i: int):
	if v.y<0:
		p -= v*334.
		v = -v
	var side := Vector2(-v.y*2,v.x*.5)
	var a := p+side*88
	var b := p-side*88
	var h := Vector2(0,146)
	var end := a-v*334
	c.draw_colored_polygon([a,b,b-h,a-h],Color("35284b"))
	c.draw_colored_polygon([a,end,end-h,a-h],Color("473956"))
	c.draw_colored_polygon([a-h,b-h,b-h-v*334,end-h],Color("726785"))
	c.draw_polyline([a,end,end-h,b-h-v*334,b-h,b,a,a-h,b-h],INK,7,true)
	c.draw_line(a-h-side*31,end-h-side*31,Color("aba7ca"),5)
	for j in 2:
		var panel := a-h-side*46-v*(45+169*j)
		c.draw_colored_polygon([panel,panel-v*86,panel-v*86-side*85,panel-side*85],INK)
		for k in 5:
			var slat := panel-v*(10+k*16)
			c.draw_line(slat-side*8,slat-side*75,Color("645475"),5)
	c.draw_line(a-h,end-h,PINK,9)
	c.draw_line(a-Vector2(0,24),end-Vector2(0,24),CYAN,8)
	c.draw_line(a-Vector2(0,12),end-Vector2(0,12),INK,8)
	for j in 5:
		var start := a-h*.79-v*(16+j*64)
		if j==2:
			c.draw_line(start+Vector2(0,-14),start+h*.69,INK,6)
			c.draw_line(start-v*49+Vector2(0,-14),start-v*49+h*.69,INK,6)
		var window := PackedVector2Array([start,start-v*49,start-v*49+h*.39,start+h*.39,start])
		c.draw_colored_polygon(window,Color("ffcf93") if (i+j)%3 else Color("ed778c"))
		c.draw_polyline(window,INK,5,true)
		c.draw_line(start-v*15,start-v*38+h*.36,Color("fff2ec8a"),6)
	var wind := a-side*18-h*.78
	c.draw_colored_polygon([wind,wind-side*140,wind-side*140+h*.36,wind+h*.36],INK)
	c.draw_line(wind-h*.1,wind-h*.1-side*140,GOLD,6)
	c.draw_line(wind-side*70,wind-side*70+h*.36,Color("786797"),6)
	for f in [.18,.82]:
		var lamp := a.lerp(b,f)-h*.24
		c.draw_circle(lamp,22,Color("ffe8b138"))
		c.draw_circle(lamp,11,Color.WHITE if i==0 else PINK)


static func _cargo(c,p: Vector2,t: float,hue: Color):
	_ellipse(c,p,154,Color(hue,.21))
	var market: bool = c.active=="market"
	if not market and t<2.4:
		var drone := p+Vector2((t-.6)*800,-435-sin(t*4)*10)
		c.draw_line(drone-Vector2(140,0),drone+Vector2(140,0),INK,25)
		for s in [-1,1]:
			_ellipse(c,drone+Vector2(130*s,-10),66,Color(CYAN,.65),.19)
		c.draw_rect(Rect2(drone-Vector2(72,36),Vector2(144,72)),INK)
		c.draw_line(drone-Vector2(55,0),drone+Vector2(55,0),hue,10)
	var pos := p-Vector2(0,520*(1.-pow(clampf(t/1.2,0.,1.),2)))
	for i in 14:
		var f := fmod(t*.7+i*.31,1.)
		c.draw_circle(p+Vector2(88+sin(i*4+t)*26,-f*340),17+f*30,Color(hue,(1.-f)*.32))
	if market:
		c.draw_texture_rect(Art.texture("special/fence.svg"),Rect2(pos-Vector2(125,237),Vector2(250,301)),false)
	else:
		var a := pos+Vector2(0,40)
		var h := Vector2(0,110)
		for side in [-1,1]:
			var b := a+Vector2(side*101,-50)
			c.draw_colored_polygon([a,b,b-h,a-h],Color("163250" if side==1 else "24213e"))
			c.draw_polyline([a,b,b-h,a-h,a],hue,4,true)
			for f in [.18,.82]:
				c.draw_line(a.lerp(b,f),a.lerp(b,f)-h,GOLD,7)
			var mid := a.lerp(b,.5)-h*.5
			c.draw_line(mid-Vector2(0,22),mid+Vector2(0,22),hue,11)
			c.draw_line(mid-Vector2(19,-9*side),mid+Vector2(19,-9*side),hue,11)
		c.draw_colored_polygon([a-h,a-h+Vector2(101,-50),a-h+Vector2(0,-100),a-h+Vector2(-101,-50)],Color("428396"))
	if c.landed:
		var tip := p+Vector2(0,(-245 if market else -202)+6*sin(t*5))
		c.draw_polyline([tip+Vector2(-24,-20),tip,tip+Vector2(24,-20)],hue,9,true)
