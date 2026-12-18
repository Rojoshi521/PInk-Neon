extends RefCounted
const Surfaces = preload("res://scripts/map/surface_sprites.gd")
const Grind = preload("res://scripts/map/grind_rail.gd")
const Utilities = preload("res://scripts/map/street_utilities.gd")
## Pavement art uses the same 2:1 floor projection as the collision grid.
const INK := Color("10132a")
const COLORS := {"water":"27c8ff","oil":"bd8bff","ice":"b1faff","steam":"aacada",
	"shock":"ffca32","gravity":"c560ff","belt":"ffd344","slime":"a4fb41",
	"heat":"ff573d","glass":"cee5ff","vent":"7bfaff","rail":"ff48ac","hole":"ff9843",
	"clinic":"66ffeb","garden":"60ff91","flux":"f694ff"}
const RIM := [Vector2(-150,0),Vector2(0,-75),Vector2(150,0),Vector2(0,75),Vector2(-150,0)]


static func floor_tile(c: Node2D, t: Dictionary, p: Vector2, time: float, warn: bool, spent := false):
	var k: String = t.kind
	if k=="hole" or k=="vent":
		var age: float = time-t.get("activated_at",-10.)
		if k=="hole":
			Utilities.manhole(c,p,time,age)
		else:
			Utilities.vent(c,p,time,age)
		return
	if Surfaces.INDEX.has(k):
		Surfaces.draw(c,t,p,time,warn,spent)
		return
	var tint := Color(COLORS[k])
	c.draw_set_transform(p)
	c.draw_colored_polygon(RIM.slice(0,4),Color(INK,.82))
	c.draw_colored_polygon(RIM.slice(0,4),Color(tint,.16))
	c.draw_polyline(RIM,Color(tint,.36),2,true)
	for i in 4:
		var a: Vector2 = RIM[i]
		var b: Vector2 = RIM[i+1]
		c.draw_line(a.lerp(b,.13),a.lerp(b,.32),tint,3,true)
	c.draw_set_transform(p,0,Vector2(1,.5))
	match k:
		"glass":
			for i in 4:
				var a: Vector2 = RIM[i]*Vector2(.85,1.7)
				var b: Vector2 = RIM[i+1]*Vector2(.85,1.7)
				c.draw_colored_polygon([a,b,Vector2(17,-21)],Color(tint,.11+i*.085))
				c.draw_line(a,Vector2(17,-21),Color.WHITE,2,true)
			var edge := Vector2(t.axis.x-t.axis.y,t.axis.x+t.axis.y)*68
			c.draw_line(-edge,edge,INK,14,true)
			c.draw_line(-edge,edge,Color.WHITE,6,true)
		"steam":
			c.draw_circle(Vector2.ZERO,88,INK)
			c.draw_circle(Vector2.ZERO,87,tint,false,5,true)
			for i in range(-4,5):
				var half := sqrt(74.*74.-i*i*225.)
				c.draw_line(Vector2(-half,i*15),Vector2(half,i*15),Color(tint,.55),6,true)
		"rail":
			# The field draws whole lanes after the paving. The guide and
			# placement thumbnails only have individual tiles.
			c.draw_set_transform(Vector2.ZERO)
			var half := Vector2(t.axis.x-t.axis.y,(t.axis.x+t.axis.y)*.5)*77.
			Grind.beam(c,p-half,p+half,time,false,true)
	c.draw_set_transform(Vector2.ZERO)


static func plume(c: Node2D, t: Dictionary, p: Vector2, time: float):
	if t.charge>time:
		for i in 3:
			var a := p+Vector2(-62+i*60,10)
			var pts := PackedVector2Array([a])
			for j in range(1,6):
				pts.append(a+Vector2(sin(floor(time*21.)*7+i*5+j*4)*18,-j*17))
			c.draw_polyline(pts,Color("37dfff55"),11,true)
			c.draw_polyline(pts,Color("ceffff"),3,true)
			c.draw_line(pts[3],pts[3]+Vector2(16,-9),Color("83ecff"),2,true)
		return
	if t.kind=="steam":
		for i in 22:
			var f := fmod(time*.62+i*.391,1.)
			var at := p+Vector2(sin(i*7.3+f)*67+sin(f*6)*16,cos(i*13.)*20-f*205)
			c.draw_circle(at,23+f*42,Color(.78,.93,1.,.2*(1.-f)))
		return
	var napalm: bool = t.get("reaction")=="napalm"
	# Avoid a repeated silhouette across a connected fire front.
	var phase := fposmod(p.dot(Vector2(.021,.047)),TAU)
	time += phase
	for i in 9:
		var f := fmod(time*1.6+i*.39,1.)
		var a := p+Vector2(sin(i*7.3+phase)*68,cos(i*13.+phase)*23)
		var sway := sin(i*5.+time*11.)*9
		var h := 55.+sin(i+time*9.)*20
		if napalm: h *= .78
		c.draw_circle(a-Vector2(0,17),34,Color("c3fc393a" if napalm else "ff54172e"))
		for layer in 2:
			var scale := 1.-.48*layer
			var flame := PackedVector2Array()
			for v in [Vector2(-16,-6),Vector2(-11,-32),Vector2(-5,-21),
					Vector2(sway,-h),Vector2(13,-29),Vector2(17,-10),Vector2(7,4),Vector2(-8,5)]:
				flame.append(a+v*scale)
			var outer := "ffd221da" if napalm else "ff531ac9"
			var core := "ccff75" if napalm else "ffdb68"
			c.draw_colored_polygon(flame,Color(outer if layer==0 else core))
		c.draw_circle(a+Vector2(sway,-40-f*60),3*(1-f),Color("ffdf86"))
