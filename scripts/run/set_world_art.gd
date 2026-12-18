extends RefCounted
const Art = preload("res://scripts/run/set_art.gd")
const City = preload("res://scripts/map/mutation_art.gd")
const ISO := Vector2(1.,.5)
const ICE := Color("5fe6ff")
const PINK := Color("ff4899")
const MINT := Color("56ffaf")
const RED := Color("ff3449")
const SUN := Color("ffbd44")


static func paint(s):
	var pos: Vector2 = s.p.global_position-Vector2.DOWN*s.p.height
	var t: float = s.time
	for f in s.fields: paint_field(s,f,pos,t)
	for n in s.weak:
		if not is_instance_valid(n) or n.dead: continue
		var at: Vector2 = s.weak_point(n)
		s.draw_circle(at,13.,RED)
		s.draw_arc(at,26.+4.*sin(t*6.),0.,TAU,18,RED,5.)
		s.draw_circle(at,6.,Color.WHITE)
	for n in s.bleeding:
		if is_instance_valid(n) and not n.dead:
			var at: Vector2 = n.global_position-Vector2.DOWN*(n.height+160.)
			s.draw_line(at,at+Vector2(-7.,18.),RED,6.)
			s.draw_circle(at+Vector2(-7.,18.),7.,RED)
	for i in s.plates.size():
		if s.plates[i]<=0.: continue
		var start: float = i*TAU/3.-.99
		for j in 5:
			City.ring(s,pos-Vector2.DOWN*(45.+j*18.),178.,Color(ICE,.26),18.,start,1.98)
		City.ring(s,pos-Vector2.DOWN*124.,178.,ICE,5.,start,1.98)
	if s.supersonic:
		var dir: Vector2 = s.p.velocity.normalized()
		for i in 6:
			var a: Vector2 = pos-dir.orthogonal()*(i-2.5)*32.-Vector2.DOWN*90.
			s.draw_line(a,a-dir*(84.+46.*sin(t*26.+i)),Color(SUN,.66),6.)
	if s.full(20):
		City.pose(s,"drone",pos+Vector2(92,-141+sin(t*3.)*12.),t,.74,ICE)
	if s.full(30) or (s.signature=="protagonist" and s.p.weapon()!="") or s.ready_rail:
		var dir: Vector2 = (s.p.aim_point()-pos+Vector2.DOWN*90.).normalized()
		var base: Vector2 = pos-Vector2.DOWN*(155. if s.full(30) else 93.)+dir.orthogonal()*48.
		var gun := SUN if s.ready_rail else ICE
		s.draw_line(base,base+Vector2(0,26.),gun,16.)
		s.draw_line(base-dir*9.,base+dir*57.,gun,20.)
		s.draw_line(base-dir*7.,base+dir*61.,Color.WHITE,6.)
		s.draw_line(base+dir*38.,base+dir*38.+dir.orthogonal()*12.,gun,8.)
		if s.full(30):
			for i in 3:
				s.draw_circle(base+dir*(8.+10*i),5.,SUN if s.gun_charge>i*16. else PINK)
	if s.blades>t:
		for i in 8:
			var v := Vector2.from_angle(t*3.+i*TAU/8.)
			var a: Vector2 = pos+v*ISO*235.-Vector2.DOWN*78.
			s.draw_line(a,a+v.orthogonal()*62.,ICE,13.)
			s.draw_line(a,a+v.orthogonal()*70.,Color.WHITE,4.)
	if s.signature=="swarm":
		bee(s,pos+Vector2(90.,-158.+sin(t*6.)*8.),t,1.3)
	elif s.signature=="highscore":
		var wing: Vector2 = s.wing-Vector2.DOWN*s.p.height
		ghost(s,s.p.sprite,wing,Color("84ffff"),.58)
		s.draw_rect(Rect2(wing+Vector2(-12,-142),Vector2(24,9)),MINT)
	elif s.signature=="hotwire" and s.p.trio.heat>=10:
		City.ring(s,pos,274.,Color(SUN,.55),8.)
		for i in 8:
			var v := Vector2.from_angle(t+i*PI*.25)
			var a: Vector2 = pos+v*ISO*260.
			s.draw_polyline(PackedVector2Array([a,a+Vector2(20,-44),a-Vector2(9,24),a+Vector2(11,-95)]),SUN,5.)


static func ghost(s,sprite,at: Vector2,tint: Color,scale: float):
	if not is_instance_valid(sprite) or not sprite.sprite_frames: return
	var image: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	if image:
		var size: Vector2 = image.get_size()*sprite.scale*scale
		s.draw_texture_rect(image,Rect2(at-Vector2(size.x*.5,size.y*.91),size),false,tint)


static func bee(s,p: Vector2,t: float,size: float):
	for i in [-1.,1.]:
		s.draw_line(p,p+Vector2(i*24.,sin(t*32.)*14.-12.)*size,Color(ICE,.72),12.*size)
	s.draw_circle(p,14.*size,SUN)
	s.draw_line(p-Vector2(0,12)*size,p+Vector2(0,12)*size,PINK,7.*size)


static func paint_field(s,f: Dictionary,pos: Vector2,t: float):
	var a: Vector2 = f.pos-Vector2.DOWN*f.h
	var b: Vector2 = f.b-Vector2.DOWN*f.h
	var tint: Color = Run.ChipDB.ink(f.hue) if f.hue else Art.colors(f.num)[0]
	var age: float = t-f.born
	var progress := clampf(age/(f.until-f.born),0.,1.)
	if f.has("wave"):
		City.ring(s,a,f.r*sqrt(progress),Color(tint,1.-progress),8.)
		return
	match f.num:
		5,11:
			ghost(s,s.p.sprite,a,Color(tint,.66),1.)
			City.ring(s,a,96.,tint,4.,t*2.,4.8)
		6,23,24:
			City.ring(s,a,55.,tint,4.)
			a.y -= 65.+sin(t*5.)*9.
			Art.emblem(s,a,f.num,39.,t)
			if f.num!=6: s.draw_circle(a+Vector2(26,23),10.,[ICE,MINT,SUN,PINK][f.value])
		9,19:
			if f.num==9:
				City.ring(s,a,f.r*.93,Color(MINT,.35),14.)
				City.ring(s,a,f.r*.69,Color(MINT,.14),f.r*.48)
				for j in 4:
					var phase := fmod(t*.8+j*.25,1.)
					var cross := a+Vector2.from_angle(j*PI*.5+t*.23)*ISO*124.-Vector2.DOWN*phase*95.
					var col := Color(MINT,(1.-phase)*.92)
					s.draw_line(cross-Vector2(11,0),cross+Vector2(11,0),col,7.)
					s.draw_line(cross-Vector2(0,11),cross+Vector2(0,11),col,7.)
			City.ring(s,a,f.r,tint,6.,t,TAU*minf(1.,(1.-progress)*2.))
			for i in 12:
				var v := Vector2.from_angle(i*TAU/12.)
				var foot: Vector2 = a+v*ISO*f.r*.9
				if f.num==9:
					var flower := foot+Vector2(sin(t*3.+i)*5.,-39.-9.*sin(t+i))
					s.draw_line(foot,flower,MINT,4.)
					for k in [-1.,1.]:
						var leaf := foot+Vector2(17.*k,-19.)
						s.draw_colored_polygon(PackedVector2Array([foot,leaf,foot+Vector2(2.*k,-16.)]),MINT)
					for k in 5:
						var petal := flower+Vector2.from_angle(k*TAU/5.+.28*sin(t+i))*9.
						s.draw_circle(petal,6.,PINK if i%3 else Color("ffd0fa"))
					s.draw_circle(flower,5.,SUN)
				else: s.draw_line(foot,foot+v*ISO*36.,ICE,5.)
			if f.num==19:
				s.draw_line(a,a+Vector2.from_angle(t)*ISO*170.,tint,7.)
				s.draw_line(a,a+Vector2.from_angle(t*4.)*ISO*280.,ICE,5.)
				City.ring(s,a-Vector2.DOWN*80.,f.r,Color(tint,.4),9.)
		13,26,28:
			if f.num==28:
				if not is_instance_valid(f.target): return
				a = pos
				b = f.target.global_position-Vector2.DOWN*f.target.height
			elif f.num==26:
				s.draw_line(a-Vector2.DOWN*46.,b-Vector2.DOWN*46.,Color(tint,.23),92.)
				for j in 5: s.draw_line(a-Vector2.DOWN*j*24.,b-Vector2.DOWN*j*24.,tint,3.)
			a.y -= 90.
			b.y -= 90.
			s.draw_line(a,b,Color(tint,.4),15.)
			s.draw_line(a,b,tint,5.)
			s.draw_circle(b.lerp(a,fmod(t*1.7,1.)),9.,Color.WHITE)
		14:
			if f.has("worker"): bee(s,a-Vector2.DOWN*80.,t,.85)
			elif f.has("photo") and is_instance_valid(f.target):
				ghost(s,f.target.get("sprite"),a,Color(ICE,.74),.78)
				s.draw_rect(Rect2(a-Vector2(65,168),Vector2(130,172)),tint,false,6.)
		16,18,32:
			if f.num==16 and age<.35: a = b.lerp(a,age/.35)-Vector2.DOWN*126.*sin(age/.35*PI)
			City.ring(s,a,47.,tint,6.)
			Art.emblem(s,a-Vector2.DOWN*25.,f.num,29.,t)
			s.draw_circle(a-Vector2.DOWN*57.,6.+sin(age*24.)*3.,RED)
		30:
			if is_instance_valid(f.target): a = f.target.global_position-Vector2.DOWN*f.target.height
			var arc := pos.lerp(a,progress)-Vector2.DOWN*(158.*(1.-progress)+190.*sin(progress*PI))
			s.draw_circle(arc,22.,SUN)
			s.draw_circle(arc,12.,Color.WHITE)
			City.ring(s,a,105.,RED,4.)
		34:
			City.pose(s,"turret",a,t,1.,tint)
			City.ring(s,a,78.,tint,5.,t,TAU*(1.-progress))
