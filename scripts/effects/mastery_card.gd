extends RefCounted
## Shared by the in-run HUD and the locker. A preview can substitute just one slot.
const Flair = preload("res://scripts/effects/mastery_fx.gd")
const Metro = preload("res://scripts/metro_ui.gd")
# South-facing heads on the source sheets. MeshTexture ignores source rects.
const HEAD := {
	"protagonist":Rect2(549,452,228,228),"photographer":Rect2(153,7,205,205),
	"volt":Rect2(121,9,213,213),"swarm":Rect2(86,4,151,151),
	"hotwire":Rect2(92,3,140,140),"highscore":Rect2(91,6,151,151)}

static func paint(c,hero: String,frames: SpriteFrames,p: Vector2,w: float,t: float,slot := -1,id := 0):
	var m = Run.mastery
	var pattern: int = id if slot==5 else m.worn(hero,5)
	var face: int = id if slot==6 else m.worn(hero,6)
	var title: int = id if slot==13 else m.worn(hero,13)
	var trim: int = id if slot==14 else m.worn(hero,14)
	if slot<0 and not (pattern or face or title or trim): return false
	var data: Dictionary = Run.CHARACTERS[hero]
	var accent: Color = data.accent
	var ink := Color(m.GOLD[hero]) if trim else accent
	if title==37: ink = Color.from_hsv(fposmod(t*.28,1.),.6,1.)
	if title>=38: ink = m.hue(hero,title)
	if trim==47: ink = Color("ffbf37")
	if trim==54: ink = Color("32faff") if sin(t*18.)>.2 else Color("ff449a")
	if title==55: ink = Color("ffcc52").lerp(Color("fff9e9"),.5+.5*sin(t*5.))
	var h := w*.205
	var rect := Rect2(p,Vector2(w,h))
	c.draw_rect(rect,Color("100e20ed"))
	if pattern==50:
		for i in 21:
			var high := h*(.25+fposmod(i*.38,.65))
			var corner := p+Vector2(i*w/21.,h-high)
			c.draw_rect(Rect2(corner,Vector2(w/22.,high)),Color(accent,.23))
			c.draw_line(corner,corner+Vector2(w/22.,0),Color(accent,.75),2.)
	elif pattern==46:
		for i in 12:
			var y := h*fposmod(i/12.+t*.24,1.)
			c.draw_line(p+Vector2(0,y),p+Vector2(w,y),Color(accent,.08+.33*y/h),2.)
		c.draw_circle(p+Vector2(w-.54*h,h*.47),h*.3,Color("ff3b95"))
	elif pattern:
		c.draw_rect(rect,Color(accent,.14))
		for i in 6:
			var start := p+Vector2(w-h*(.2+i*.28),0)
			c.draw_line(start,start+Vector2(-h*.46,h),Color(accent,.25-i*.033),h*.16)
		if title<38: Flair.icon(c,hero,p+Vector2(w-h*.55,h*.5),h*.3,ink)
	if title>=38 and title<=45: medal(c,title-38,p+Vector2(w-h*.55,h*.5),h*.36,t)
	if title==55:
		var center_star := p+Vector2(w-h*.55,h*.5)
		for i in 8:
			var v := Vector2.from_angle(t*.8+i*PI*.25)
			c.draw_line(center_star+v*h*.12,center_star+v*h*(.29+.11*(i%2)),ink,3.)
	var center := p+Vector2.ONE*h*.5
	if face:
		c.draw_rect(Rect2(p,Vector2.ONE*h),Color(ink,.27))
		var tex: MeshTexture = frames.get_frame_texture("idle_s",0)
		var crop: Rect2 = HEAD[hero]
		if face==24:
			crop = crop.grow(-4.-3.*sin(t*3.))
			crop.position.y += sin(t*3.)*2.
		c.draw_texture_rect_region(tex.base_texture,Rect2(p,Vector2.ONE*h),crop)
		if face==24:
			var y := h*fposmod(t*.83,1.)
			c.draw_line(p+Vector2(0,y),p+Vector2(h,y),Color(ink,.44),1.4)
			var point := p+Vector2(h*.85,h*.21)
			var ray := Vector2.from_angle(t*2.)*h*(.07+.055*sin(t*4.))
			for d in [ray,ray.orthogonal()]: c.draw_line(point-d,point+d,Metro.WHITE,2.)
	else:
		Metro.stop(c,center,ink,h*.24)
		c.draw_string(Metro.font(),p+Vector2(0,h*.6),"%02d"%m.rank(hero),HORIZONTAL_ALIGNMENT_CENTER,h,int(h*.33),Metro.WHITE)
	var label: String = m.title(hero,13,title).to_upper() if title else "MASTERY  /  %02d"%m.rank(hero)
	var face_font := Metro.font()
	var display: String = data.name.to_upper()
	var available := w-h*2.13
	var px := int(h*.43)
	while px>10 and face_font.get_string_size(display,0,-1,px).x>available: px -= 1
	c.draw_string(face_font,p+Vector2(h*1.15,h*.47),display,0,available,px,Metro.WHITE)
	c.draw_string(ThemeDB.fallback_font,p+Vector2(h*1.15,h*.85),label,0,w-h*2.13,int(h*.236),ink.lightened(.25))
	c.draw_rect(rect,Color(ink,.8),false,1.5)
	if trim==47: c.draw_rect(rect.grow(-4.),Color("ffdb71"),false,2.)
	if trim==54:
		for i in 5:
			var pos := p+Vector2(fposmod(t*240.+i*77.,w-34),h*float(i%2))
			c.draw_line(pos,pos+Vector2(32,sin(t*24.+i)*6.),Color("ff4691"),4.)
	if trim:
		for i in 2:
			var x := fposmod(t*.6,1.)
			var point := p+Vector2(w*(x if i==0 else 1.-x),h*i)
			c.draw_line(point-Vector2(h*.28,0),point+Vector2(h*.28,0),ink,3.)
			c.draw_circle(point,3.,Color.WHITE)
	return true

static func medal(c,i: int,p: Vector2,r: float,t: float):
	var color := Color.from_hsv(i/8.,.63,1.)
	c.draw_circle(p,r,Color("110a24"))
	c.draw_arc(p,r,-PI*.5,TAU-PI*.5,4+i,color,r*.13,true)
	c.draw_arc(p,r*.77,t*1.6,t*1.6+1.8,12,Color.WHITE,r*.07,true)
	c.draw_string(Metro.font(),p+Vector2(-r,.30*r),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,r*2.,int(r*.72),color)
