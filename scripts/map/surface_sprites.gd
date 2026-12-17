extends RefCounted
## Atlas art is drawn from above. Project both the sprite and its moving parts
## through the same pair of floor axes so belts stay aligned across tiles.
const ATLAS = preload("res://art/terrain/surfaces.svg")
const INDEX := {"water":0,"oil":1,"ice":2,"shock":3,"gravity":4,"belt":5,
	"slime":6,"heat":7,"flux":8,"clinic":9,"garden":10}
const TILE := Rect2(-112,-112,224,224)
const CYAN := Color("acffff")
const PINK := Color("ff90fa")
const MINT := Color("78ffbd")
const HOT := Color("ff531d")
const Z := Vector2.ZERO


static func draw(c: Node2D, t: Dictionary, p: Vector2, time: float, warn: bool, spent: bool):
	var k: String = t.kind
	var id: int = INDEX[k]
	var source := Rect2((id%4)*448,(id/4)*448,448,448)
	var scale := 154./218.
	var plane := Transform2D(Vector2(scale,scale*.5),Vector2(-scale,scale*.5),p)
	if k=="belt":
		plane = plane*Transform2D(Vector2(t.axis).angle(),Z)
	c.draw_set_transform_matrix(plane)
	var tint := Color("627580") if spent else Color.WHITE
	c.draw_texture_rect_region(ATLAS,TILE,source,tint)
	var key: Vector2i = t.get("key",Vector2i.ZERO)
	var local := time+posmod(key.x*17+key.y*31,43)*.13
	var live: bool = t.charge>time
	match k:
		"belt":
			# Wrap the second atlas strip at the tile boundary.
			var dx := fmod(time*144.,216.)
			var src := Vector2(3*448+8,2*448+88)
			c.draw_texture_rect_region(ATLAS,Rect2(-108+dx,-68,216-dx,136),Rect2(src,Vector2(432-dx*2,272)))
			if dx>0.:
				c.draw_texture_rect_region(ATLAS,Rect2(-108,-68,dx,136),Rect2(src+Vector2(432-dx*2,0),Vector2(dx*2,272)))
		"water":
			if warn and t.get("wired",false):
				var pulse := .5+.5*sin(time*16.)
				c.draw_rect(Rect2(-93,-93,186,186),Color(HOT,.22+.23*pulse))
				c.draw_circle(Z,70+pulse*13,HOT.lerp(Color.WHITE,pulse),false,6,true)
			for i in 5:
				var f := fposmod(local*.66+i*.39,1.)
				var at := Vector2(sin(i*8.3)*55,cos(i*2.7)*50)
				c.draw_arc(at,5+f*38,0,TAU,24,Color(CYAN,(1-f)*.95),3,true)
				c.draw_arc(at,3+f*29,1.,3.,12,Color(Color.WHITE,1-f),2,true)
		"oil":
			for i in 4:
				var a := i*1.57+local*.65
				var r := 46.+sin(local*1.6+i*2.)*14
				var color := Color.from_hsv(fposmod(local*.15+i*.25,1.),.63,1.,.8)
				c.draw_arc(Z,r,a,a+1.1,15,color,5,true)
				c.draw_arc(Z,r+6,a,a+.55,8,Color(color,.5),2,true)
			if t.burn>time:
				c.draw_circle(Z,76,Color(HOT,.46+.15*sin(time*18)))
		"slime":
			for i in 7:
				var f := fposmod(local*.59+i*.33,1.)
				var at := Vector2(sin(i*4.7)*59,cos(i*2.1)*52)
				var r := 3.+f*13
				if f<.82:
					c.draw_circle(at,r,Color("83ce25"),true,-1,true)
					c.draw_arc(at,r,0,TAU,16,Color("d7ff4e"),2,true)
					c.draw_circle(at-Vector2.ONE*r*.37,r*.28,Color.WHITE)
				else:
					for j in 5:
						c.draw_circle(at+Vector2.from_angle(j*TAU/5.)*r*(f-.6)*5.,(1-f)*23.,Color("eeff93"))
		"shock":
			var pulse := .5+.5*sin(time*16)
			var color := CYAN if live else (HOT.lerp(Color.WHITE,pulse) if warn else Color("ffcf48"))
			if warn or live:
				c.draw_rect(Rect2(-93,-93,186,186),Color(color,.22+.23*pulse))
				c.draw_circle(Z,70+pulse*13,color,false,6,true)
			for i in 4:
				var a := i*PI*.5+time*(5. if warn else 1.5)
				c.draw_arc(Z,65,a,a+.48,10,color,5,true)
		"gravity","flux":
			_field(c,time,k=="flux")
		"heat":
			var heat: float = t.heat
			var pulse := .5+.5*sin(time*8)
			for i in range(-3,4):
				var w := 62. if absi(i)==3 else 80.
				for sign_x in [-1,1]:
					var a := Vector2(w*sign_x,i*24)
					var b := Vector2((53 if absi(i)<2 else 28 if absi(i)==2 else 0)*sign_x,i*24)
					c.draw_line(a,b,Color(HOT,.1+heat*.7),15,true)
					c.draw_line(a,a.lerp(b,heat),Color("ffdf79"),4,true)
			c.draw_circle(Z,48,Color(HOT,.12+pulse*.14+heat*.38))
			if heat>=1.:
				c.draw_circle(Z,51,Color("fff29a"),false,4+pulse*4,true)
		"clinic","garden":
			if not spent:
				for i in 4:
					var a := time*1.5+i*PI*.5
					c.draw_arc(Z,82,a,a+1.1,16,MINT if k=="garden" else CYAN,5,true)
				c.draw_circle(Z,36+sin(time*4)*12,Color(MINT,.26))
	if live:
		for i in 3:
			var pts := PackedVector2Array()
			for j in 8:
				pts.append(Vector2(j*22-77,(i-1)*46+sin(j*71+i+floor(time*19))*14))
			c.draw_polyline(pts,Color("45ddff88"),10,true)
			c.draw_polyline(pts,Color.WHITE,3,true)
	c.draw_set_transform(Z)
	if k=="ice" or k=="garden" or (k=="clinic" and not spent) or (k=="heat" and t.heat>.1):
		_motes(c,k,p,local,t.heat)


static func _field(c: Node2D, time: float, flux: bool):
	# Flux draws inward for two seconds, then repels for two seconds.
	var outward := flux and fmod(time,4.)>=2.
	var color := (CYAN if outward else PINK) if flux else Color("cc83ff")
	for i in 6:
		var f := fmod(time*(1. if flux else 1.4)+i*.5,1.)
		var r := 25.+(f if outward else 1.-f)*48.
		var a := i*TAU/6.+(0. if flux else time*1.8)
		if flux:
			var v := Vector2.from_angle(a+PI/6.)
			var tip := v*r
			var tail := tip+v*(-13 if outward else 13)
			c.draw_polyline([tail+v.orthogonal()*9,tip,tail-v.orthogonal()*9],color,5,true)
		else:
			c.draw_arc(Z,r,a-.8,a,12,Color(color,.72),4,true)
			c.draw_circle(Vector2.from_angle(a)*r,4,Color.WHITE)
	if flux:
		var f := fmod(time,1.)
		c.draw_circle(Z,12+64*(f if outward else 1.-f),Color(color,.7),false,3,true)


static func _motes(c: Node2D, k: String, p: Vector2, time: float, heat: float):
	for i in 6:
		var f := fmod(time*(1.4 if k=="heat" else .56)+i*.39,1.)
		var at := p+Vector2(sin(i*5.3)*75,cos(i*7.1)*21)
		var size := sin(f*PI)
		if k=="ice":
			var r := 14*pow(size,7.)
			if r<.8:
				continue
			c.draw_colored_polygon([at+Vector2.UP*r,at+Vector2(2,0),at+Vector2.DOWN*r,at-Vector2(2,0)],Color(Color.WHITE,size))
			c.draw_line(at-Vector2(r*.7,0),at+Vector2(r*.7,0),Color.WHITE,2,true)
		else:
			at += Vector2(sin(f*6+i)*10,-f*52)
			if k=="clinic":
				c.draw_line(at-Vector2(6,0),at+Vector2(6,0),Color(CYAN,size),4,true)
				c.draw_line(at-Vector2(0,6),at+Vector2(0,6),Color(CYAN,size),4,true)
			else:
				var color := Color("ffbc48",heat) if k=="heat" else Color("dcff91")
				c.draw_circle(at,9*size,Color(color,color.a*.23))
				c.draw_circle(at,4*size,color)
