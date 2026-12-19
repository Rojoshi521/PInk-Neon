extends RefCounted
## Local-space artwork shared by the combat pool and the locker's live samples.
const WHITE := Color("fffbef")
const GOLD := Color("ffcc50")
const INK := Color("180f29")
const PINK := Color("ff3e86")
const AQUA := Color("65ffeb")
const ISO := Vector2(1,.5)
const Metro = preload("res://scripts/metro_ui.gd")
const Graphics = preload("res://scripts/graphics.gd")
const SIGNS := {"protagonist":0,"photographer":1,"volt":2,"swarm":3,"hotwire":4,"highscore":5}

static func icon(c,hero: String,p: Vector2,r: float,col: Color,angle := 0.):
	var k := r*.1
	c.draw_set_transform(p,angle,Vector2.ONE*k)
	var white := Color(WHITE,col.a)
	var dark := Color(INK,col.a)
	match SIGNS[hero]:
		0:
			c.draw_rect(Rect2(-8,-11,16,22),white)
			c.draw_rect(Rect2(-8,-11,16,22),dark,false,2.)
			c.draw_colored_polygon([Vector2(0,-7),Vector2(5,0),Vector2(0,7),Vector2(-5,0)],Color(PINK,col.a))
		1:
			c.draw_circle(Vector2.ZERO,11.,dark)
			c.draw_arc(Vector2.ZERO,9.,0.,TAU,16,col,3.)
			for j in 6:
				var v := Vector2.from_angle(j*PI/3)
				c.draw_line(v*9.,v.rotated(.89)*4.,white,1.6)
		2:
			c.draw_colored_polygon([Vector2(0,-14),Vector2(7,-4),Vector2(0,12),Vector2(-7,-4)],col)
			c.draw_line(Vector2(0,-10),Vector2(0,6),white,2.)
		3:
			c.draw_arc(Vector2.ZERO,10.,0,TAU,7,col,3.)
			c.draw_circle(Vector2.ZERO,4.,white)
		4:
			c.draw_colored_polygon([Vector2(1,-13),Vector2(-8,2),Vector2(-1,2),Vector2(-4,13),Vector2(9,-2),Vector2(3,-2),Vector2(7,-13)],col)
			c.draw_line(Vector2(1,-6),Vector2(-1,0),white,2.)
		5:
			c.draw_rect(Rect2(-9,-9,18,18),dark)
			c.draw_rect(Rect2(-7,-7,14,14),col,false,3.)
			c.draw_rect(Rect2(-3,-3,6,6),white)
	c.draw_set_transform(Vector2.ZERO)

static func reticle(c,hero: String,id := -1):
	if id<0: id = Run.mastery.worn(hero,Run.mastery.Slot.POINTER)
	if id==52:
		for i in 4:
			var ray := Vector2.from_angle(i*PI*.5)
			var pin := ray*19.+ray.orthogonal()*6.
			var path := PackedVector2Array([ray*6.,ray*13.,pin])
			c.draw_polyline(path,INK,6.)
			c.draw_polyline(path,Color("4fffea"),2.)
			c.draw_circle(pin,3.,Color("ffde74"))
		c.draw_circle(Vector2.ZERO,2.5,Color.WHITE)
		return
	var ink: Color = Run.CHARACTERS[hero].accent
	for i in 4:
		var v := Vector2.from_angle(i*PI*.5)
		for w in [6.,2.5]:
			var tint := INK if w>3. else ink
			c.draw_line(v*7.,v*16.,tint,w)
			c.draw_arc(Vector2.ZERO,19.,v.angle()+.25,v.angle()+1.32,10,tint,w)
	icon(c,hero,Vector2(0,-27),7.,ink)
	c.draw_circle(Vector2.ZERO,4.,INK)
	c.draw_circle(Vector2.ZERO,2.,WHITE)

static func shot(c,hero: String):
	var col := Color(Run.mastery.GOLD[hero])
	c.draw_line(Vector2(-56,0),Vector2.ZERO,Color(col,.35),10.)
	c.draw_line(Vector2(-44,0),Vector2.ZERO,col,3.)
	icon(c,hero,Vector2.ZERO,11.,col,.28)

static func ring(c,p: Vector2,r: float,col: Color,w := 4.):
	if r<1.: return
	c.draw_set_transform(p,0.,ISO)
	c.draw_arc(Vector2.ZERO,r,0.,TAU,29,col,w)
	c.draw_set_transform(Vector2.ZERO)

static func beam(c,a: Vector2,b: Vector2,col: Color):
	c.draw_line(a,b,Color(col,col.a*.25),12.)
	c.draw_line(a,b,col,5.)
	c.draw_line(a,b,Color(WHITE,col.a),1.6)

static func dragon(c,p: Vector2,v: Vector2,u: float,ink: Color):
	var side := v.orthogonal()
	var last := p
	for j in 14:
		var f := float(j)/13.
		var at := p+v*((u-.5)*180.+f*200.-100.)+side*sin(f*8.-u*6.)*37.
		if j>0:
			c.draw_line(last,at,Color(INK,ink.a),7.+f*17.)
			c.draw_line(last,at,ink,4.+f*13.)
			c.draw_line(last+side*4.,at+side*4.,Color(WHITE,ink.a),2.)
		last = at
	for s in [-1.,1.]:
		c.draw_line(last,last-v*36.+side*s*22.,Color(GOLD,ink.a),5.)
		c.draw_line(last,last+v*21.+side*s*5.,ink,10.)
		c.draw_circle(last+side*s*6.,3.,Color(WHITE,ink.a))

static func paint(c,id: int,hero: String,at: Vector2,dir: Vector2,t: float):
	if t>=1. or id==0 or hero=="": return
	if id==51:
		for i in 8:
			var axis := Vector2.from_angle(i*PI*.25+t*.5)
			var head := at+axis*(28.+112.*sqrt(t))
			c.draw_line(head-axis*36.*(1.-t),head,Color("ff4389" if i%2 else "ffda6d",1.-t),5.)
		c.draw_arc(at,12.+68.*t,0,TAU,24,Color("ffeac2",1.-t),5.)
		return
	var v := dir.normalized() if dir!=Vector2.ZERO else Vector2.RIGHT
	var side := v.orthogonal()
	var u := 1.-(1.-t)*(1.-t)
	var alpha := 1.-smoothstep(.36,1.,t)
	var col := Color(Run.CHARACTERS[hero].accent,alpha)
	var gold := Color(Color(Run.mastery.GOLD[hero]),alpha)
	var white := Color(WHITE,alpha)
	var n := 4+2*Graphics.particles
	var r := 34.+u*129.
	var foot := at+Vector2(0,78.)
	var angle := TAU*t
	match id:
		6: shot_at(c,hero,at+v*u*62.,v)
		9,17:
			for i in (5 if id==9 else 3):
				var a := i*TAU/(5. if id==9 else 3.)+t
				icon(c,hero,at+Vector2.from_angle(a)*r*.55,12.+4.*(1.-t),gold,a)
			if id==17: beam(c,at-v*72.,at+v*72.,gold)
		21,27:
			var win := id==21
			var k := u if win else 1.-u
			ring(c,foot,r,col,6.)
			for j in n:
				var d := Vector2.from_angle(j*TAU/n+angle*.22)
				var base := foot+d*ISO*(36.+k*117.)
				var tip := base-Vector2.DOWN*(68.+(j%3)*46.)*sin(PI*t)
				c.draw_line(base,tip,Color(gold,alpha*.6),4.)
				icon(c,hero,tip,13.,gold,angle+j)
			if win: icon(c,hero,at-Vector2(0,123.+sin(t*PI)*23.),30.,gold)
		_:
			var slot := [12,16,19,22,26].find(id)
			if slot<0: return
			var spell: String = Run.mastery.Augments.BY_RIDER[hero][slot]
			match spell:
				"phase_dash": dragon(c,at,v,u,gold)
				"bullet_storm":
					for j in n:
						var d := Vector2.from_angle(j*TAU/n+t*.6)
						var end := at+d*r
						beam(c,end-d*25.,end,gold)
						icon(c,hero,end+d*14.,16.,gold,d.angle()+t*5.)
				"time_fracture":
					for j in 6:
						var pos := at+Vector2.from_angle(j*PI/3.)*ISO*r
						c.draw_set_transform(pos,sin(j*4.+t)*.4,Vector2.ONE)
						c.draw_rect(Rect2(-27,-34,54,69),Color(gold,alpha*.16))
						c.draw_rect(Rect2(-27,-34,54,69),white,false,3.)
						c.draw_line(Vector2(-26,27),Vector2(25,27),white,10.)
						c.draw_set_transform(Vector2.ZERO)
						icon(c,hero,pos,16.,gold,t)
				"contagion":
					for j in n:
						var pos := at+Vector2.from_angle(j*TAU/n+t)*r+Vector2(0,12.*sin(j+t*24.))
						for s in [-1.,1.]: c.draw_circle(pos+Vector2(8.*s,7.*sin(t*40.)),6.,white)
						icon(c,hero,pos,9.,gold)
				"kinetic_slam":
					ring(c,foot,r*1.35,gold,8.)
					for j in n:
						var d := Vector2.from_angle(j*TAU/n)
						var end := foot+d*ISO*r*1.25
						var mid := foot.lerp(end,.56)+d.orthogonal()*21.
						beam(c,foot,mid,gold)
						beam(c,mid,end,col)
						beam(c,mid,mid+d.rotated(-.53)*46.,gold)
				"ricochet_array":
					for j in 4:
						var d := Vector2.from_angle(j*PI*.5)
						var point := at+d*(50.+u*106.)+d.orthogonal()*sin(t*10.)*36.
						c.draw_circle(point,15.,col)
						c.draw_circle(point-Vector2(3,4),8.,white)
						c.draw_string(Metro.font(),point-Vector2(20,25),str(j+2)+"x",0,-1,21,gold)
				"adrenal_surge","velocity","life_drain","mutation":
					var draw_in := spell=="life_drain"
					for j in n:
						var d := Vector2.from_angle(j*TAU/n+angle*.4)
						var point := at+d*ISO*(178.-r if draw_in else r)-Vector2.DOWN*(u*95.-40.)
						if spell=="velocity": point = at-v*(u*154.)+side*(j*19.-64.)
						if spell=="mutation": point = at+Vector2(sin(j+t*9.)*55.,j*23.-112.)
						beam(c,point,point-(v if spell=="velocity" else d)*32.,col)
						icon(c,hero,point,9.,gold)
				"mirror_field","hardlight_dome","shield_surge","refraction":
					var sides := 4+2*slot
					for j in sides:
						var d := Vector2.from_angle(j*TAU/sides+t*.7)
						var point := at+d*(100.+u*34.)
						beam(c,point,at+d.rotated(TAU/sides)*(100.+u*34.),col)
						if spell=="mirror_field": beam(c,point,point-Vector2.DOWN*62.,gold)
						if spell=="refraction": beam(c,at,point,Color.from_hsv(j/float(sides),.77,1.,alpha))
					if spell=="shield_surge": ring(c,foot,r,gold,7.)
					if spell=="hardlight_dome": c.draw_arc(at,93.,0.,TAU,25,white,2.)
				"neural_hijack","deathmark","execution","rupture":
					var axis := v if spell=="rupture" else v.rotated(.78)
					beam(c,at-axis*r,at+axis*r,col)
					if spell=="execution" or spell=="deathmark": beam(c,at-side*r,at+side*r,gold)
					if spell=="neural_hijack": beam(c,at,at+Vector2(0,-148),gold)
					icon(c,hero,at,44.*(1.-t)+15.,gold,t)
				"blink","afterimage_aug","neural_echo","deja_vu":
					for j in 4:
						var d := v.rotated(j*1.57 if spell=="neural_echo" else .0)
						var pos := at-d*(28.*j+u*55.)
						if spell=="deja_vu": pos = at+Vector2.from_angle(j*1.57-angle)*68.
						c.draw_arc(pos,27.+j*5.,angle,angle+PI*1.7,18,col,3.)
						icon(c,hero,pos,16.,gold,-angle)
				"singularity","blackout","false_reality":
					var size := (1.-t)*84.
					c.draw_circle(at,size,Color(INK,alpha*.83))
					for j in n:
						var d := Vector2.from_angle(j*TAU/n-angle)
						var p := at+d*(size+18.)
						beam(c,p,p+d.orthogonal()*33.,col)
						if spell=="false_reality": icon(c,hero,p,13.,gold)
						if spell=="blackout": c.draw_line(p,p-Vector2.DOWN*r,col,3.)
				"cellular_repair","reboot_aug","chromatic_override","spectral_pulse","repulsion":
					for j in 3:
						var k := fposmod(t+j/3.,1.)
						var ink := Color.from_hsv(k,.85,1.,alpha) if spell=="chromatic_override" else col
						ring(c,foot-Vector2.DOWN*(k*158. if slot==4 else 54.),r*(1.-j*.2),ink)
						if spell=="repulsion" or spell=="spectral_pulse": ring(c,foot,r*k*1.55,gold)
						else: icon(c,hero,foot-Vector2.DOWN*k*193.,15.,gold,angle)

static func shot_at(c,hero: String,p: Vector2,v: Vector2):
	c.draw_line(p-v*52.,p,Color.WHITE,4.)
	icon(c,hero,p,11.,Color(Run.mastery.GOLD[hero]),v.angle())
