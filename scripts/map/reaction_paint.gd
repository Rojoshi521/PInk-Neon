extends RefCounted
## Draw in the existing terrain passes. Particle positions follow the terrain
## clock, so a paused game or a trip into an arena also pauses the animation.
const Metro = preload("res://scripts/metro_ui.gd")
const ISO := Vector2(1,.5)
const INK := Color("100e24")
const TINT := {
	"inferno":"ff692d","napalm":"ffae37","fire":"ff703f","fuel":"54ffe2","detonation":"ff6741",
	"frost":"75dbff","freeze":"bbfaff","steam":"defaff","melt":"67ddff","brittle":"88f3fc","shatter":"d0faff",
	"chemical":"ff559d","contamination":"f390ff","corrosion":"fb5ac4","blight":"bded45","toxic":"b8fa54",
	"neuro":"e8ff66","overload":"ffd252","thermal":"ff9f61","current":"84f4ff","discharge":"eaffff",
	"well":"be71ff","redirect":"ec86ff","push":"ff923e","echo":"ff60ac","bloom":"4bffaa","growth":"5afa86","pulse":"6affed"
}


static func tint(k: String) -> Color:
	return Color(TINT.get(k,"ffe788"))


static func floor_state(c: Node2D,t: Dictionary,pos: Vector2,time: float):
	var k: String = t.reaction
	var color := tint(k)
	c.draw_set_transform(pos)
	var line := PackedVector2Array([Vector2(-138,0),Vector2(0,-69),Vector2(138,0),Vector2(0,69),Vector2(-138,0)])
	c.draw_colored_polygon(line.slice(0,4),Color(color,.18+.05*sin(time*5.)))
	c.draw_polyline(line,Color(INK,.7),8.)
	c.draw_polyline(line,Color(color,.95),4.)
	if k in ["brittle","shatter","overload","thermal"]:
		for i in 6:
			var v := Vector2.from_angle(i*TAU/6.+.16)
			var crack := PackedVector2Array([Vector2.ZERO,v*34*ISO,(v*53+v.orthogonal()*14)*ISO,v*91*ISO])
			c.draw_polyline(crack,INK,7.)
			c.draw_polyline(crack,color,2.)
	elif k=="bloom":
		c.draw_set_transform(pos,0,ISO)
		c.draw_arc(Vector2.ZERO,365.,0,TAU,48,Color(color,.56),4.)
	c.draw_set_transform(Vector2.ZERO)


static func motes(c: Node2D,p: Vector2,kind: String,r: float,time: float,alpha := 1.):
	var color := tint(kind)
	for i in 7:
		var f := fmod(time*.86+i*.39,1.)
		var at := p+Vector2.from_angle(i*2.4+time*.36)*r*ISO*(.38+f*.37)-Vector2(0,f*96.)
		var a := sin(PI*f)*alpha
		if kind in ["bloom","pulse","growth"]:
			c.draw_line(at-Vector2(8,0),at+Vector2(8,0),Color(color,a),5.)
			c.draw_line(at-Vector2(0,8),at+Vector2(0,8),Color(color,a),5.)
		elif kind in ["neuro","current","overload","discharge"]:
			var dx := sin(i+floor(time*12.))*16.
			c.draw_polyline(PackedVector2Array([at,at+Vector2(dx,-18),at+Vector2(-dx,-24),at+Vector2(0,-50)]),Color(color,a),4.)
		elif kind in ["fire","thermal","detonation"]:
			c.draw_circle(at,14.*(1.-f)+3.,Color(color,a*.9))
			c.draw_line(at,at+Vector2(4,-19),Color("fff177",a),5.)
		else:
			c.draw_circle(at,17.+f*23.,Color(color,.21*a))
			c.draw_arc(at,11.+f*15.,3.6,5.6,9,Color(color,.8*a),3.)


static func draw(c: Node2D,rx,view: Rect2,camera: Transform2D):
	var time: float = rx.street.clock
	for t in rx.active.values():
		if t.reaction not in ["blight","corrosion","contamination","neuro","bloom"]: continue
		var at: Vector2 = rx.street.world_center(t.key)-Vector2.DOWN*t.lift
		if view.has_point(camera*at): motes(c,at,t.reaction,115.,time)
	for z in rx.fields:
		var at: Vector2 = z.pos-Vector2.DOWN*z.lift
		if not view.has_point(camera*at) or is_instance_valid(z.source): continue
		var color := tint(z.kind)
		c.draw_set_transform(at,0,ISO)
		c.draw_circle(Vector2.ZERO,z.radius,Color(color,.11))
		for i in 3:
			var a := i*TAU/3.+time*1.7
			c.draw_arc(Vector2.ZERO,z.radius,a,a+1.74,16,Color(color,.72),5.)
			if z.kind=="well":
				c.draw_arc(Vector2.ZERO,z.radius*(1.-fmod(time+i*.33,1.)),a,a+3.,20,Color(color,.65),7.)
		c.draw_set_transform(Vector2.ZERO)
		motes(c,at,z.kind,z.radius,time)
	for fx in rx.flashes:
		if not view.has_point(camera*fx.pos): continue
		var f := clampf((time-fx.start)/.66,0.,1.)
		var color := tint(fx.kind)
		c.draw_set_transform(fx.pos,0,ISO)
		var r: float = fx.radius*(1.-pow(1.-f,3))
		c.draw_arc(Vector2.ZERO,r,0,TAU,32,Color(color,.9*(1.-f)),11.-9.*f)
		c.draw_set_transform(Vector2.ZERO)
		if fx.kind in ["shatter","freeze","brittle"]:
			for i in 10:
				var p: Vector2 = fx.pos+Vector2.from_angle(i*.628)*ISO*r*.77-Vector2(0,95.*sin(f*PI))
				c.draw_colored_polygon(PackedVector2Array([p+Vector2(9,1),p-Vector2(7,0),p+Vector2(sin(i)*15,-26)]),Color(color,1.-f))
		else:
			motes(c,fx.pos,fx.kind,r,time,1.-f)
	if rx.visible_chain: notice(c,rx,time)


static func notice(c: Node2D,rx,time: float):
	var chain: Dictionary = rx.visible_chain
	var tier := mini(chain.count,6)
	var left := clampf((rx.notice_until-time)/1.35,0.,1.)
	var hue := Metro.ROUTE[tier-1] as Color
	var point: Vector2 = chain.at-Vector2(0,chain.lift+153.+(1.-left)*42.)
	var title := "%s  x%d" % [rx.TITLES[tier],chain.count]
	var sub := "+%d%% DMG" % roundi((rx.BONUS[tier]-1.)*100.)
	if chain.has("reward"): sub += "   +%d SCRAP" % chain.reward
	var font := Metro.font()
	var w := maxf(235.,font.get_string_size(title,0,-1,24).x+38.)
	var opacity := minf(1.,left*6.)
	c.draw_set_transform(point.round(),0,Vector2.ONE*(1.+.06*pow(left,10.)))
	c.draw_rect(Rect2(-w*.5,-39,w,70),Color(INK,.91*opacity))
	c.draw_rect(Rect2(-w*.5,-39,6,70),Color(hue,opacity))
	c.draw_rect(Rect2(-w*.5,31,w*left,3),Color(hue,opacity))
	c.draw_string(font,Vector2(-w*.5,-9),title,HORIZONTAL_ALIGNMENT_CENTER,w,24,Color(hue,opacity))
	c.draw_string(font,Vector2(-w*.5,18),sub,HORIZONTAL_ALIGNMENT_CENTER,w,18,Color(Metro.WHITE,opacity))
	c.draw_set_transform(Vector2.ZERO)
