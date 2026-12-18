extends Node2D
## World-space warnings are driven by the same marks and timings as the hits.
const Art = preload("res://scripts/streets/props.gd")
const PINK := Color("ff348f")
const GOLD := Color("ffbc37")
const CYAN := Color("4af4ff")
const HOT := Color("ff6730")
const INK := Color("22132e")
const MINT := Color("61ff97")
const ZERO := Vector2.ZERO
const FLAT := Vector2(1,.625)
@onready var a = get_parent()


func ring(p: Vector2, radius: float, c: Color, progress:=1.):
	draw_set_transform(p,0.,FLAT)
	draw_circle(ZERO,radius,Color(c,.12))
	draw_arc(ZERO,radius,0.,TAU,40,Color(c,.8),2.)
	draw_arc(ZERO,radius,-PI/2.,-PI/2.+TAU*clampf(progress,0.,1.),40,c,5.)
	draw_set_transform(ZERO)


func line(start: Vector2, end: Vector2, c: Color, width: float):
	draw_line(start,end,Color(c,.25),width*2.4,true)
	draw_line(start,end,c,width,true)


func blast(p: Vector2, radius: float, u: float):
	if u<0. or u>1.: return
	ring(p,radius*sqrt(u),HOT)
	for i in 8:
		var v := Vector2.from_angle(TAU*i/8.)*radius*FLAT
		draw_line(p+v*u,p+v*(u+.27),Color(GOLD,1.-u),7.)


func _draw():
	if a.dead: return
	var m = a.moves
	var pos: Vector2 = a.global_position
	var foot: Vector2 = a.origin-pos
	var mark: Vector2 = a.mark-pos
	var stop: Vector2 = m.end-pos
	var clock: float = a.sprite.clock
	var active: bool = a.action=="active"
	var t: float = a.elapsed if active else 0.
	var charge: float = 1. if active else a.elapsed/a.windup
	var chest := Vector2.UP*88.
	if a.vulnerable>0:
		ring(ZERO,70.,GOLD,a.vulnerable/1.5)
	if a.kind=="skater" and a.terrain_kind=="rail" and a.velocity.length()>10.:
		for i in 4:
			var trail: Vector2 = -a.velocity.normalized()*fmod(clock*255.+21.*i,77.)
			draw_line(trail,trail+Vector2(10*a.sprite.mirror,6.*sin(clock*23.+i)),GOLD,3.)
	if a.kind=="bouncer" and m.block_flash>0.:
		line(chest+a.aim*55.-Vector2(0,54),chest+a.aim*55.+Vector2(0,49),CYAN,10.)
	if a.kind=="marionettist":
		for doll in m.dolls:
			if not is_instance_valid(doll): continue
			var left: bool = (doll.index==0)==(a.sprite.mirror>0.)
			var hand: Vector2 = (a.sprite.palm if left else a.sprite.other)*Vector2(a.sprite.mirror,1.)
			for x in [-12,12]:
				draw_line(hand+Vector2(x,0),doll.position+Vector2(x,a.height-doll.lift-22),PINK,2.,true)
	if a.kind=="conductor": instruments(clock)
	if a.kind=="tax_collector":
		if a.bonus_scrap>0:
			Art.paint(self,Art.ARMOR,Vector2(-45.*a.sprite.mirror,-122.),53.+a.bonus_scrap*2.,0.,a.sprite.mirror<0)
	if a.kind=="anglerfish" and a.sprite.tint.a<.5:
		var bait := Vector2(a.sprite.side*58.,-93.-a.sprite.ground)
		draw_rect(Rect2(bait-Vector2(18,13),Vector2(36,26)),INK)
		draw_rect(Rect2(bait-Vector2(16,11),Vector2(32,22)),Color("fff1cf"))
		line(bait-Vector2(8,0),bait+Vector2(8,0),MINT,5.)
		line(bait-Vector2(0,8),bait+Vector2(0,8),MINT,5.)
	if a.action=="": return
	if not active:
		var tip: Vector2 = Vector2.UP*(a.nameplate_height-17.)
		draw_line(tip-Vector2(29,0),tip+Vector2(29,0),INK,7.)
		draw_line(tip-Vector2(29,0),tip+Vector2(58*charge-29,0),GOLD,5.)
		if a.kind in ["bouncer","kangaroo","anglerfish","skater","armadillo","spider","chameleon","butcher"]:
			draw_dashed_line(ZERO,stop,PINK,4.,13.)
			ring(stop,54.,PINK,charge)
	match a.kind:
		"bouncer","skater","armadillo","kangaroo","anglerfish","spider":
			if active:
				line(foot.limit_length(76.),ZERO,CYAN if a.kind=="skater" else GOLD,5.)
				if a.kind=="spider" and t<.4:
					ring(mark,79.,Color.WHITE,t/.4)
				if m.landed:
					draw_arc(chest,54.,a.aim.angle()-.9,a.aim.angle()+.9,15,GOLD,5.)
		"courier":
			if t<.94:
				ring(mark,109.,HOT,t/.94)
				if active:
					var k := clampf(t/.57,0.,1.)
					var box := (foot+chest).lerp(mark,k)+Vector2.UP*(135.*sin(PI*k)+13.)
					Art.paint(self,Art.PACKAGE,box,54.,k*TAU)
			else: blast(mark,109.,(t-.94)/.31)
		"graffiti_artist":
			line(foot,stop,PINK,4. if t<.82 else 10.)
			for i in 12:
				var p := foot.lerp(stop,i/11.)+Vector2(0,10.*sin(i*4.))
				draw_circle(p,10.+(i%3)*4.,PINK)
				if t>=.82: flame(p,clock+i)
		"butcher","chameleon":
			if active and t<.45:
				var p := chest.lerp(stop+chest,minf(1.,sin(PI*t/minf(.45,a.duration))*1.5))
				if a.kind=="chameleon":
					line(chest,p,PINK,9.)
					draw_circle(p,12.,PINK)
				else:
					draw_dashed_line(chest,p,Color.WHITE,7.,10.)
					Art.paint(self,Art.HOOK,p,46.,a.aim.angle())
			elif active:
				draw_arc(chest,117.,a.aim.angle()-1.3,a.aim.angle()+1.3,24,HOT,10.)
		"welder":
			var points := PackedVector2Array([foot])
			for i in 17: points.append(foot+a.aim.rotated(-.78+.0975*i)*258.)
			draw_colored_polygon(points,Color(HOT,.15 if t<.92 else .38))
			if active and t<.92:
				var nozzle: Vector2 = (a.sprite.palm+Vector2(18,-37).rotated(a.sprite.angle))*Vector2(a.sprite.mirror,1.)
				line(nozzle,foot+m.sweep*260.,CYAN,12.)
				flame(foot+m.sweep*260.,clock)
			if t>=.92:
				for i in 8: flame(foot+a.aim.rotated(-.72+.2*i)*(146.+(i%2)*82.),clock+i)
		"magician":
			for i in 3:
				var p: Vector2 = m.cup_pos(i,t)-pos
				if t>=1.5:
					if m.cup==i: blast(p,97.,(t-1.5)/.33)
					continue
				var reveal: bool = i==m.cup and (t<.2 or t>1.12)
				if reveal:
					ring(p,97.,HOT)
					Art.paint(self,Art.BOMB,p+Vector2.UP*10.,33.)
					p.y -= 34.
				Art.paint(self,Art.CUP,p+Vector2.UP*24.,56.)
		"jellyfish":
			ring(foot,266.,CYAN,charge)
			if active:
				var radius := fmod(t,.52)*620.
				if radius<266.: ring(foot,radius,Color.WHITE)
				for i in 6:
					var v := Vector2.from_angle(i*TAU/6.)*FLAT
					var bend := v*96.+v.orthogonal()*27.*sin(clock*32.)
					draw_polyline(PackedVector2Array([chest,bend,bend+Vector2(12,-34),v*266.]),CYAN,3.)
		"conductor":
			if active: ring(ZERO,78.+fmod(t,.42)*162.,GOLD)
		"tax_collector":
			if m.from_scrap!=Vector2.INF and t<.55:
				var cog: Vector2 = (m.from_scrap-pos).lerp(chest,t/.55)
				draw_arc(cog,14.,0.,TAU,6,MINT,8.)
		"locksmith","undertaker":
			var point: Vector2 = a.aim*78.+chest
			if is_instance_valid(m.servant): point = m.servant.global_position-pos+chest
			draw_set_transform(point,0.,Vector2(.7,1.))
			draw_circle(ZERO,94.*charge,Color(CYAN,.14))
			draw_arc(ZERO,94.*charge,clock*4.,clock*4.+5.6,28,CYAN,6.)
			draw_set_transform(ZERO)
		"traffic_controller":
			for i in 3:
				var l: Vector2 = mark+m.side*m.LANES[i]
				var road: Vector2 = a.aim*400.
				if t>.76+i*.22: continue
				draw_line(l-road,l+road,Color(GOLD,.12),72.)
				draw_dashed_line(l-road,l+road,GOLD,3.,26.)
				if active and t>=i*.22:
					var car: Vector2 = m.car(i,t)-pos
					var axis: Vector2 = a.aim*signf(a.aim.x) if absf(a.aim.x)>.05 else a.aim
					Art.paint(self,Art.CAR,car+Vector2.UP*20.,151.,axis.angle()*.57,a.aim.x<0)
		"marionettist":
			if m.has_doll(0) and t<.5: ring(mark,98.,PINK,charge)


func flame(p: Vector2, clock: float):
	Art.paint(self,Art.FLAME,p-Vector2(0,24),58.+12.*sin(clock*18.),.15*cos(clock*17.))


func instruments(clock: float):
	var pulse := sin(clock*7.48)
	Art.paint(self,Art.HORN,Vector2(-105.,-97.+pulse*9.),83.,.16*pulse)
	Art.paint(self,Art.VIOLIN,Vector2(104.,-97.-pulse*9.),72.,-.2*pulse)
