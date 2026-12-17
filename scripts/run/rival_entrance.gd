extends RefCounted
## Both the street and the alert render this timeline from the same countdown.
## It uses no random gameplay state and never advances during pause.
const Art = preload("res://scripts/run/rival_art.gd")
const DURATION := 2.5
const INK := Color("0a0817")
const BONE := Color("fff0d9")
const IMPACT := [1.42,1.21,1.05,1.48,1.21,1.56]
var art: Art
var canvas: CanvasItem
var basis: Transform2D
var t: float
var q: float
var tint: Color

func _init(costume: Art):
	art = costume
	tint = art.tint


func _ease(value: float) -> float:
	return 1.-pow(1.-clampf(value,0.,1.),3.)


func _glow_line(a: Vector2, b: Vector2, color: Color, width := 3.):
	canvas.draw_line(a,b,Color(color,color.a*.23),width*3.,true)
	canvas.draw_line(a,b,color,width,true)
	canvas.draw_line(a,b,Color(BONE,color.a*.9),width*.36,true)


func _burst():
	canvas.draw_set_transform_matrix(basis.scaled_local(Vector2(1,.45)))
	var radius := 77.+29.*clampf(1.-t/DURATION,0.,1.)
	canvas.draw_circle(Vector2.ZERO,79.,Color("08081780"))
	for k in 4:
		var angle := t*.7+k*PI*.5
		canvas.draw_arc(Vector2.ZERO,radius,angle,angle+1.11,22,Art.RED,5.,true)
		canvas.draw_arc(Vector2.ZERO,radius+7.,angle,angle+.37,10,tint,2.,true)
	if q>=0. and q<.62:
		var life := 1.-q/.62
		canvas.draw_arc(Vector2.ZERO,70.+(1.-life)*182.,0.,TAU,64,Color(tint,life),5.,true)
		for j in 22:
			var v := Vector2.from_angle(j*TAU/22.)
			var d := 90.+(1.-life)*(85.+45.*sin(j*47.))
			canvas.draw_line(v*d,v*(d+14.),Color(tint,life),3.)
	canvas.draw_set_transform_matrix(basis)
	for k in 32:
		var u := fposmod(k*.47+t*(.18+.09*sin(k*3.1)),1.)
		var x := sin(k*371.)*175.
		canvas.draw_rect(Rect2(x,12.-u*295.,2.,5.),Color(tint if k%3 else Art.RED,.7*(1.-u)))


func draw(c: CanvasItem, at: Vector2, scale: float, time: float):
	canvas = c
	basis = Transform2D(0.,Vector2.ONE*scale,0.,at)
	t = time
	q = t-IMPACT[art.id]
	_burst()
	match art.id:
		0: _draw_card()
		1: _exposure()
		2: _shadow()
		3: _hive()
		4: _meltdown()
		5: _pixels()
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	canvas = null


func _draw_card():
	var alpha := 1.-smoothstep(1.04,1.58,t)
	Art.part(canvas,basis,4,Vector2(0,-112),-2.6+_ease(t/1.38)*8.88,_ease(t/.48),alpha)
	art.pose(canvas,basis,t,smoothstep(.95,1.15,t))
	alpha = smoothstep(.52,.74,t)*(1.-smoothstep(1.21,1.78,t))
	if alpha<=0.: return
	var font := ThemeDB.fallback_font
	for s in [-1,1]:
		var v := _ease((t-1.04)/.72)
		canvas.draw_set_transform_matrix(basis*Transform2D(s*v*.65,Vector2(s*159.*v,-107.+32.*v)))
		var paper := Rect2(-56 if s<0 else 0,-80,56,160)
		canvas.draw_rect(paper,Color(BONE,alpha))
		canvas.draw_rect(paper,Color(INK,alpha),false,4.)
		var ink := Color(Color("9d123c"),alpha)
		canvas.draw_string(font,Vector2(s*36-10,s*58+9),"A",0,-1,26,ink)
		var spade := PackedVector2Array([Vector2(0,-30),Vector2(21*s,-4),Vector2(22*s,10),Vector2(13*s,15),Vector2(4*s,10),Vector2(10*s,25),Vector2(0,25)])
		canvas.draw_colored_polygon(spade,ink)
		_glow_line(Vector2(0,-82),Vector2(0,82),Color(tint,alpha),4.)


func _exposure():
	for s in [-1,1]:
		var offset := 1.-smoothstep(0.,1.28,t)
		art.pose(canvas,basis*Transform2D(s*.08*offset,Vector2(s*152.*offset,0)),t,.73*offset)
	art.pose(canvas,basis,t,smoothstep(.94,1.19,t))
	var alpha := 1.-smoothstep(1.22,1.72,t)
	if alpha<=0.: return
	var r := 156.-114.*_ease(t/1.19)
	var lens := basis.translated_local(Vector2(9,-96))
	canvas.draw_set_transform_matrix(lens)
	for x in [-1,1]:
		for y in [-1,1]:
			var p := Vector2(x*r,y*r*.61)
			_glow_line(p,p-Vector2(24*x,0),Color(tint,alpha))
			_glow_line(p,p-Vector2(0,23*y),Color(tint,alpha))
	for k in 8:
		canvas.draw_set_transform_matrix(lens.rotated_local(k*PI/4.+t*1.5))
		canvas.draw_arc(Vector2.ZERO,r*.83,0,.59,10,Color(tint,alpha),3.,true)
		var blade := PackedVector2Array([Vector2(0,-r*.83),Vector2(r*.54,-r*.57),Vector2(-r*.3,-r*.29)])
		canvas.draw_colored_polygon(blade,Color(Color("382333"),alpha*.7))
		canvas.draw_polyline(blade,Color(tint,alpha),1.5)
	var flash := clampf(1.-absf(q)*5.,0.,1.)
	if flash>0.:
		for k in 6:
			canvas.draw_circle(Vector2.ZERO,18.+k*24.,Color(BONE,flash*.15))


func _shadow():
	var gap := _ease((t-.33)/.52)*(1.-smoothstep(1.1,1.75,t))
	if gap>.001:
		var cut := PackedVector2Array([Vector2(-146,12),Vector2(-94*gap,-133),Vector2(144,-290),Vector2(98*gap,-128)])
		canvas.draw_colored_polygon(cut,INK)
		canvas.draw_polyline(cut+PackedVector2Array([cut[0]]),tint,4.,true)
	var alpha := .64*(1.-smoothstep(1.04,1.37,t))
	if alpha>0.:
		for s in [-1,1]:
			var pos := Vector2(s*(275.-340.*smoothstep(.32,1.17,t)),-15.+sin(t*3.)*10.)
			var ghost := basis*Transform2D(s*.16,pos)
			art.pose(canvas,ghost,t,alpha)
			canvas.draw_set_transform_matrix(ghost)
			_glow_line(Vector2(20,-52),Vector2(-144*s,-140),Color(tint,alpha))
	art.pose(canvas,basis,t,smoothstep(.91,1.15,t))
	if absf(q)<.45:
		canvas.draw_set_transform_matrix(basis)
		_glow_line(Vector2(-222,-204),Vector2(240,-17),Color(tint,1.-absf(q)/.45),4.)


func _hive():
	var open := _ease((t-1.28)/.56)
	art.pose(canvas,basis,t,smoothstep(.78,1.28,t),open)
	if open>=1.: return
	canvas.draw_set_transform_matrix(basis)
	for j in range(-2,3):
		for k in range(-2,3):
			var d := Vector2(j,k).length()
			if d>2.45: continue
			var center := Vector2(j*39,k*45+absi(j)%2*22.5)*(1.+open*1.5)-Vector2(0,109)
			var alpha := smoothstep(.1+d*.23,.4+d*.23,t)*(1.-open)
			var poly := PackedVector2Array()
			for n in 6:
				poly.append(center+Vector2.from_angle(n*TAU/6.+open*.63)*(25.+open*11.))
			canvas.draw_colored_polygon(poly,Color(Color("16304b"),alpha))
			canvas.draw_polyline(poly+PackedVector2Array([poly[0]]),Color(tint,alpha),2.5,true)
	for k in 6:
		var a := k*TAU/6.+t*1.85
		Art.part(canvas,basis,3,Vector2(152*cos(a),-108+100*sin(a)),a,1.,1.-open)


func _meltdown():
	var drop := pow(clampf((t-.47)/.74,0.,1.),2.)
	var dy := -387.*(1.-drop)+9.*clampf(1.-q/.62,0.,1.)*sin(q*21.)
	var lift := smoothstep(1.25,1.7,t)
	for s in [-1,1]:
		if lift<1.:
			var end := Vector2(72*s,dy-197.-270.*lift)
			canvas.draw_line(Vector2(s*90,-460),end,INK,14.)
			canvas.draw_line(Vector2(s*90,-460),end,Color("625775"),6.)
			Art.arc_bolt(canvas,Vector2(s*176,-350),end,12*s+floori(t*11),Color(tint,1.-lift))
	if q>0.:
		canvas.draw_set_transform_matrix(basis.scaled_local(Vector2(1,.45)))
		for k in 10:
			var v := Vector2.from_angle(k*TAU/10.)
			Art.arc_bolt(canvas,v*40.,v*(148.+58.*sin(k*18.))*_ease(q/.25),k,Color(tint,.25+.75*maxf(0.,1.-q/.62)))
	art.pose(canvas,basis.translated_local(Vector2(0,dy)),t)
	if q>0. and q<1.:
		canvas.draw_set_transform_matrix(basis)
		for k in 54:
			var p := Vector2(sin(k*12.)*230.*q,-(290.+215.*sin(k*7.))*q+530.*q*q)
			if p.y<4.: canvas.draw_line(p,p+Vector2(5,-6),tint if k%3 else BONE,2.)


func _pixels():
	var reveal := clampf((t-.19)/1.42,0.,1.)
	art.pose(canvas,basis,t,1.,1.,reveal)
	canvas.draw_set_transform_matrix(basis)
	for k in 12:
		var u := clampf((t-.06-k*.112)/.32,0.,1.)
		if u<=0. or u>=1.: continue
		var y := -315.+(304.-20.*k)*u*u
		var alpha := 1.-smoothstep(.73,1.,u)
		for j in range(-3,4):
			canvas.draw_rect(Rect2(19*j-9,y,17,17),Color(tint if (j+k)%3 else Art.ICE,alpha))
			canvas.draw_rect(Rect2(19*j-7,y+2,11,3),Color(BONE,alpha))
	if q>-.25 and q<.63:
		for s in [-1,1]:
			Art.part(canvas,basis,5,Vector2(77*s,-190-q*55),0.,.86,clampf(1.-(q+.12)/.77,0.,1.))
