extends RefCounted
## All sparks, splinters and rings share the rider's world canvas. Vectors are
## in screen pixels except for ground rings, which use the city's 2:1 grid.
const WHITE := Color("fff7ed")
const INK := Color("180d26")
const PINK := Color("ff3c9e")
const CYAN := Color("53eaff")
const LIME := Color("beff37")
const SUN := Color("ffb23e")
const ISO := Vector2(1.,.5)
const RAINBOW := [PINK,CYAN,LIME,SUN,Color("b272ff"),Color("ff4840")]
const Metro = preload("res://scripts/metro_ui.gd")
static var sprays: Array[PackedVector2Array] = []


static func prepare():
	if sprays: return
	# Ordinary gunfire is the busiest effect. Draw a whole spray as one
	# transformed set of segments, without rebuilding any points mid-fight.
	for quality in 3:
		var points := PackedVector2Array()
		var count := 3+2*quality
		for i in count:
			var v := Vector2.from_angle(TAU*i/count)
			points.append(v*(.18+.27*absf(sin(i*2.3))))
			points.append(v*(.66+.34*absf(cos(i*4.1))))
		sprays.append(points)


static func fall(t: float,n,style: String,dir: Vector2,tier: int,base: Vector2,rotation: float,tint: Color):
	if not is_instance_valid(n) or not n.dead: return
	var side := -1. if dir.x<0. else 1.
	var h := smoothstep(0.,1.,t)
	var arc := sin(t*PI)
	var drop := Vector2.ZERO
	var stretch := Vector2.ONE
	var turn := 0.
	var fade := smoothstep(.58,1.,t)
	var dye := 0.
	if n.impact_material=="boss":
		# The rig still owns its authored defeat clip.
		dye = .56*arc
		match n.impact_id:
			"rampage": drop = dir*212.*(1.-pow(1.-t,3.)); turn = side*h*.82
			"madame_static": drop.x = sin(t*94.)*arc*22.; stretch.x += sin(t*63.)*.13
			"rummage": stretch += Vector2(.26*arc,-h*.64)
			"prism": turn = sin(t*23.)*.21; stretch.x *= 1.-.84*h
			"rgb01": drop.y = -arc*76.; stretch *= 1.-h*.85
			"crescendo": drop.y = -absf(sin(t*PI*3.))*(1.-t)*87.
			"pinch": turn = side*1.14*h; drop.x = -side*96.*arc
			"sold_out": turn = .35*sin(t*21.)*arc; stretch.y -= .48*h
			"toxolotl": stretch += Vector2(.35*h,-.83*h)
			"gridlock": drop.x = 95.*side*arc; drop.y = -arc*39.; turn = -.24*side*arc
			"architect": drop.y = -t*118.; stretch.y *= 1.-h*.9
	else:
		var travel := 1.-pow(1.-t,2.)
		match style:
			"blast","melee":
				drop = dir*184.*travel-Vector2.DOWN*arc*130.
				turn = 4.5*side*h
			"dash":
				drop = dir*253.*travel
				turn = side*1.46*smoothstep(0.,.51,t)
			"crash":
				drop = -dir*arc*47.
				stretch = Vector2(1.+.22*arc,1.-.69*h)
				turn = -side*h*.51
			"shock":
				drop.x = sin(81.*t)*13.*arc
				turn = .09*cos(79.*t)
				dye = .6+.34*sin(37.*t)
			"ice":
				dye = .92
				fade = smoothstep(.26,.43,t)
				stretch *= 1.+arc*.07
			"fire":
				dye = h
				drop.y = -52.*h
				stretch.x -= h*.65
				fade = smoothstep(.15,.85,t)
			"poison":
				dye = arc
				stretch = Vector2(1.+.48*h,1.-.96*h)
			"gravity":
				stretch *= 1.-.98*h
				drop.y = -n.nameplate_height*.42*h
				turn = side*h*TAU
			"laser":
				drop = dir.orthogonal()*t*60.
				turn = side*.72*h
				fade = smoothstep(.13,.42,t)
			"crit","vapor":
				dye = .83
				fade = smoothstep(.06,.32,t)
				stretch *= 1.+.22*t
			_:
				drop = dir*76.*travel
				turn = side*1.38*smoothstep(.11,.83,t)
				stretch.y -= .39*h
		if tier>=2: drop += dir*154.*travel-Vector2.DOWN*arc*61.
	n.death_shift = drop
	n.sprite.position = Vector2.UP*n.height+drop
	n.sprite.rotation = rotation+turn
	n.sprite.scale = base*stretch
	n.modulate = Color(Color.WHITE.lerp(tint,dye*Settings.hit_flash*.01),1.-fade)


static func ring(c,p: Vector2,r: float,color: Color,width: float,segments := 24,phase := 0.):
	if r<1.: return
	c.draw_set_transform(p,0.,ISO)
	c.draw_arc(Vector2.ZERO,r,phase,phase+TAU,segments+1,color,width)
	c.draw_set_transform(Vector2.ZERO)


static func bolt(c,a: Vector2,b: Vector2,col: Color,w: float,phase: float):
	var side := a.direction_to(b).orthogonal()
	var path := PackedVector2Array([a,a.lerp(b,.31)+side*sin(phase)*16.,a.lerp(b,.43)-side*14.,a.lerp(b,.69)+side*cos(phase)*19.,b])
	c.draw_polyline(path,col,w*2.)
	c.draw_polyline(path,Color(WHITE,col.a),w*.65)


static func slash(c,p: Vector2,v: Vector2,tint: Color,width: float):
	c.draw_line(p-v,p+v,Color(tint,tint.a*.32),width*2.8)
	c.draw_line(p-v,p+v,tint,width)
	c.draw_line(p-v*.85,p+v*.85,Color(WHITE,tint.a),maxf(1.,width*.32))


static func shard(c,p: Vector2,dir: Vector2,size: float,col: Color):
	if size<.75: return
	var perp := dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([p+dir*size,p+perp*.41*size-dir*size*.65,p-perp*size*.38]),col)
	c.draw_line(p+dir*size,p+perp*.41*size-dir*size*.65,Color(WHITE,col.a),2.)


static func ghost(c,f,t: float,p: Vector2):
	if not f.silhouette: return
	var tex: Texture2D = f.silhouette
	var size: Vector2 = f.region.size*f.silhouette_scale.abs()
	if size.length()>580.: size = size.normalized()*395.
	var flip := -1. if f.silhouette_scale.x<0. else 1.
	c.draw_set_transform(p,0.,Vector2(flip,1.))
	var dir: Vector2 = f.dir*Vector2(flip,1.)
	if f.kind=="laser":
		for j in 2:
			var rect := Rect2(-size*.5+Vector2(0.,size.y*j*.5)+dir*(j*2-1)*t*128.,size*Vector2(1,.5))
			var uv := Rect2(f.region.position+Vector2(0,f.region.size.y*.5*j),f.region.size*Vector2(1,.5))
			c.draw_texture_rect_region(tex,rect,uv,Color(WHITE,1.-t))
	else:
		c.draw_texture_rect_region(tex,Rect2(-size*.5+dir*79.*t,size),f.region,Color(f.tint,(1.-t)*.68))
	c.draw_set_transform(Vector2.ZERO)


static func burst(c,f):
	var t := clampf(f.age/f.duration,0.,1.)
	var a := 1.-t
	var u := 1.-a*a
	var p: Vector2 = f.pos
	var v: Vector2 = f.dir
	if f.boss:
		final_burst(c,f,t)
		return
	var col := Color(f.tint,a)
	var r: float = (17.+u*37.)*f.size
	var scale: float = Settings.hit_flash*.01
	var strength := 1. if f.lethal else .63
	var n: int = (3+f.quality*2)+(3+2*f.tier if f.lethal else 0)
	if f.kind=="smoke" or f.kind=="wound":
		c.draw_circle(p+Vector2(sin(t*3.)*7.,-t*50.),7.+t*9.,Color(col,.36*a))
		if f.kind=="smoke": c.draw_line(p,p+Vector2(t*30.,-t*55.),col,3.)
		return
	if f.silhouette: ghost(c,f,t,p)
	if f.kind in ["shield","shatter"]:
		c.draw_arc(p,r*1.22,.52,TAU+.52,7,col,5.)
		if f.kind=="shield": return
	if f.kind=="gravity":
		c.draw_circle(p,46.*a,INK)
		c.draw_arc(p,53.*a,t*6.,t*6.+5.,24,col,6.)
	if f.kind=="shock" and f.lethal and f.level:
		var spine := p+Vector2(6,-16.)
		c.draw_circle(spine-Vector2.DOWN*44.,14.,Color(WHITE,a*scale))
		for d in [Vector2(-42,35),Vector2(42,16),Vector2(-28,88),Vector2(32,90)]:
			bolt(c,spine,p+d,col,3.,t*33.+d.x)
	if f.kind=="poison" and f.lethal: ring(c,p+Vector2(0,64),r*1.4,col,8.)
	if f.kind in ["dash","laser"]: slash(c,p,v*(r+66.),col,10.*a)
	if f.kind=="blast": ring(c,p,r*2.4,col,7.*a)
	if f.kind=="crash": slash(c,p,v.orthogonal()*r*1.45,col,12.*a)
	if f.kind=="vapor":
		ring(c,p,r*2.1,col,8.)
		c.draw_arc(p,r,0.,TAU,24,col,4.)
	if f.critical or f.weak:
		var flash := Color(PINK,a)
		slash(c,p,Vector2(.78,-.62)*r*1.38,flash,12.*a)
		slash(c,p,Vector2(.48,.88)*r*.81,flash,8.*a)
		if f.weak:
			for i in 4:
				var ang := i*PI*.5+t*1.7
				c.draw_arc(p,r*.96,ang,ang+1.02,9,Color(SUN,a),6.)
	if f.level and scale>0. and t<.62:
		if f.critical or f.lethal:
			c.draw_circle(p,r*.47,Color(f.tint,.35*a*scale))
		c.draw_rect(Rect2(p-Vector2.ONE*r*.16,Vector2.ONE*r*.32),Color(WHITE,a*scale))
	match f.rider:
		"protagonist":
			c.draw_line(p-v*r*1.62,p,col,5.*a)
			c.draw_line(p,p+v.rotated(-1.05)*r,col,3.)
		"photographer":
			for i in 4:
				var d := Vector2.from_angle(i*PI*.5)
				var at := p+(d+d.orthogonal())*r*.7
				c.draw_polyline(PackedVector2Array([at-d*19.,at,at-d.orthogonal()*19.]),Color(WHITE,a),4.)
		"volt":
			for j in [-1.,1.]: slash(c,p+v.orthogonal()*j*8.,v.rotated(j*.12)*r*1.35,Color(LIME,a),4.)
		"swarm":
			c.draw_arc(p,r,0.,TAU,7,Color(CYAN,a),4.)
			if f.level: c.draw_arc(p+v*r*1.45,r*.6,0.,TAU,7,col,3.)
		"hotwire": bolt(c,p-v.orthogonal()*r,p+v.orthogonal()*r,Color(SUN,a),4.,t*23.)
		"highscore": c.draw_rect(Rect2(p-Vector2.ONE*r*.5,Vector2.ONE*r),col,false,4.)
	if not f.lethal and f.kind in ["bullet","melee","armor"] and f.rider not in ["photographer","highscore"]:
		c.draw_set_transform(p+v*r*.3,f.seed*2.39,Vector2.ONE*r)
		c.draw_multiline(sprays[f.quality],col,(2.+3.*a)/r)
		c.draw_set_transform(Vector2.ZERO)
		return
	for i in n:
		var axis := Vector2.from_angle(f.seed*2.39+i*TAU/n)
		var factor := .52+.46*absf(sin(i*14.2+f.seed))
		var offset := axis*r*strength*factor+(v*r*.28 if not f.lethal else v*r*.55)
		var at := p+offset
		var ink := col if i%3 else Color(WHITE,a)
		if f.kind=="gravity": at = p+axis*a*125.*factor
		if f.kind in ["fire","poison"]: at.y -= u*85.
		if f.kind in ["ice","plate","shatter"] or f.rider=="photographer":
			shard(c,at+Vector2.DOWN*t*t*65.,axis.rotated(t*3.),(9.+factor*9.)*a,ink)
		elif f.kind=="poison":
			c.draw_arc(at,a*9.+1.,0.,TAU,9,ink,3.)
		elif f.rider=="highscore" or f.kind in ["crit","vapor"]:
			c.draw_rect(Rect2(at,Vector2.ONE*a*(8.+f.tier*2.)),ink)
		else:
			c.draw_line(at,at+axis*(9.+factor*23.)*a,ink,2.+3.*a)


static func final_burst(c,f,t: float):
	var p: Vector2 = f.pos
	var wave := smoothstep(.04,.9,t)
	var a := 1.-smoothstep(.43,1.,t)
	var ink := Color(f.tint,a)
	var ground := p+Vector2(0,86)
	ring(c,ground,40.+wave*1730.,Color(ink,.65*a),13.,64)
	if f.level: ring(c,ground,24.+wave*1500.,Color(WHITE,.42*a),5.,56)
	for i in 8+4*f.quality:
		var v := Vector2.from_angle(i*TAU/(8.+4.*f.quality))
		var reach := (180.+float(i%5)*65.)*(1.-pow(1.-t,3.))
		var point := p+v*ISO*reach
		match f.boss:
			"rampage":
				var crash: Vector2 = ground+f.dir*215.
				if t>.14:
					shard(c,crash+v*reach*.56+Vector2.DOWN*164.*t*t,v.rotated(6.*t),31.*a,ink)
					c.draw_line(crash,crash+v*ISO*reach,ink,5.)
			"madame_static": bolt(c,p,point,ink,5.,i+t*29.)
			"rummage","toxolotl":
				var pool := point+Vector2(0,86)
				ring(c,pool,24.+wave*37.,ink,7.,12)
				c.draw_circle(pool-Vector2.DOWN*absf(sin(t*6.))*reach*.56,15.*a,Color(INK,a) if i%2 and f.boss=="rummage" else ink)
			"prism": shard(c,point,v.rotated(4.*t),46.*a,Color(RAINBOW[i%6],a))
			"rgb01": slash(c,point,v*a*72.,Color(RAINBOW[i%3],a),8.)
			"crescendo":
				c.draw_circle(point,12.*a,ink)
				c.draw_line(point+Vector2(9,0),point+Vector2(9,-39),ink,5.)
				if i<3: ring(c,ground,wave*(i+1)*193.,ink,5.)
			"sold_out":
				var coin := point-Vector2.DOWN*absf(sin(PI*t))*reach*.62
				c.draw_circle(coin,20.*a,ink)
				c.draw_arc(coin,13.*a,0.,TAU,12,Color(WHITE,a),4.)
			"pinch":
				shard(c,point,v,49.*a,ink)
				c.draw_arc(point,35.*a,t*8.,t*8.+PI,12,Color(WHITE,a),4.)
			"gridlock":
				c.draw_arc(point,43.*a,0.,TAU,9,Color([Color.RED,SUN,LIME][i%3],a),7.)
				c.draw_line(point-v*18.,point+v*18.,Color(WHITE,a),6.)
			"architect":
				var box := Rect2(point-Vector2.ONE*22.,Vector2.ONE*44.)
				c.draw_rect(box,ink,false,3.)
				c.draw_line(point,point-Vector2.DOWN*210.*t,ink,4.)


static func title(c,mid: Vector2,name: String,f):
	var t: float = f.age/f.duration
	var appear := smoothstep(.0,.18,t)*(1.-smoothstep(.72,.99,t))
	var tint := Color(f.tint,appear)
	var width := 730.*appear
	c.draw_rect(Rect2(mid-Vector2(width*.5,63),Vector2(width,126)),Color(INK,.93*appear))
	for side in [-1.,1.]:
		var edge := mid+Vector2(0,side*61.)
		c.draw_line(edge-Vector2.RIGHT*width*.5,edge+Vector2.RIGHT*width*.5,tint,5.)
	if appear<.35: return
	c.draw_string(Metro.font(),mid+Vector2(-360,-12),name,HORIZONTAL_ALIGNMENT_CENTER,720,30,tint)
	c.draw_string(Metro.font(),mid+Vector2(-360,38),"TERMINATED",HORIZONTAL_ALIGNMENT_CENTER,720,45,Color(WHITE,appear))
