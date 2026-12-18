extends RefCounted
## The picker and the street use identical floor decals and sprite poses.
const Rules = preload("res://scripts/map/mutations.gd")
const Shape = preload("res://scripts/map/mutation_sprites.gd")
const Atlas = preload("res://art/terrain/mutations.res")
const Grid = preload("res://scripts/map/cell_grid.gd")
const Elevation = preload("res://scripts/map/elevation.gd")
const ISO := Vector2(1,.5)
const INK := Color("120e24")
const WHITE := Color("fff9ec")
const MINT := Color("58ffd7")
const ORANGE := Color("ff7650")
const PINK := Color("ff479e")
const HALF := 1078.
const TRIGGER := ["generator","nest","crate","turret","fuel","coil","atm","vault","chest","courier"]


static func object(kind: String,point: Vector2) -> Dictionary:
	return {"kind":kind,"pos":point,"home":point,"damage":0.,"friendly":false,"gone":false,"seen":-1,
		"blink":-1.,"hold":0.,"count":0,"target":point,"warn":0.}


static func effect(kind: String,pos: Vector2,lift: float,clock: float,duration: float,radius: float) -> Dictionary:
	return {"kind":kind,"pos":pos,"lift":lift,"start":clock,"end":clock+duration,"next":clock,"radius":radius}


static func lamps(node: Node) -> Array:
	return node.find_children("*","StaticBody2D",true,false).filter(func(lamp):
		return lamp.is_in_group("light_fixture") and lamp.has_method("outage"))


static func dim_preview(node: Node,id: String):
	var fixtures := lamps(node)
	for i in fixtures.size(): fixtures[i].outage(id=="blackout" or i%3!=2)


static func setup(node: Node2D,piece: Dictionary,base: Vector2) -> Dictionary:
	var id: String = piece.mutation
	var z := {"base":base,"id":id,"clock":.8,"lift":piece.base_level*Elevation.STEP,
		"center":base+Grid.project(3,3),"near":true,"links":[],"active":false,"flash":-5.,
		"props":[],"trail":[],"effects":[],"next":0.,"pull":0.,"color":Rules.tint(id)}
	z.seams = {}
	for other in piece.get("mutation_links",{}):
		var link: String = piece.mutation_links[other]
		z.seams[other-piece.site] = link
		if link not in z.links: z.links.append(link)
	for entry in piece.get("mutation_props",[]):
		var key: Vector2i = entry[1]-piece.site*7
		z.props.append(object(entry[0],base+Grid.project(key.x,key.y)))
	for behind in [true,false]:
		var layer := Node2D.new()
		layer.z_index = -7 if behind else 2
		layer.z_as_relative = false
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		layer.material = mat
		if behind:
			z.floor_art = layer
			layer.draw.connect(floor_pass.bind(layer,z))
		else:
			z.sprite = layer
			layer.draw.connect(objects.bind(layer,z))
		node.add_child(layer)
	return z


static func pose(c: CanvasItem,kind: String,p: Vector2,clock: float,scale := 1.,tint := Color.WHITE):
	var i := Shape.NAMES.find(kind)
	if i<0: return
	var frame := posmod(floori(clock*9.),8)
	var a := Vector2(i%2*8+frame,i/2)*Shape.SIZE
	c.draw_texture_rect_region(Atlas,Rect2(p-Shape.ORIGIN*scale,Shape.SIZE*scale),Rect2(a,Shape.SIZE),tint)


static func pocket(z: Dictionary,i: int) -> Vector2:
	return z.center+Vector2.from_angle(z.clock*.7+PI*i)*ISO*383.


static func ring(c: CanvasItem,p: Vector2,r: float,color: Color,w: float,a := 0.,span := TAU):
	var points := PackedVector2Array()
	for i in 29: points.append(p+Vector2.from_angle(a+span*i/28.)*r*ISO)
	c.draw_polyline(points,color,w,true)


static func diamond(p: Vector2,w: float) -> PackedVector2Array:
	return PackedVector2Array([p-Vector2(w,0),p-Vector2(0,w*.5),p+Vector2(w,0),p+Vector2(0,w*.5),p-Vector2(w,0)])


# Stencils on both sides of an open connection. The sweep travels down
# one block and up the other, even when one side was placed much earlier.
const GLYPHS := {
	"thunder":[0x00e,0x01c,0x038,0x070,0x0fe,0x01c,0x038,0x070,0x0c0],
	"thermal":[0x044,0x022,0x044,0x088,0x044,0x000,0x1ff,0x0fe,0x07c],
	"ground":[0x07c,0x0fe,0x1ff,0x133,0x133,0x1ff,0x06c,0x07c,0x054],
	"ghost":[0x038,0x07c,0x0fe,0x0d6,0x0d6,0x0fe,0x0fe,0x0aa,0x082],
	"fort":[0x038,0x044,0x044,0x0fe,0x0fe,0x0ee,0x0ee,0x0fe,0x0fe],
	"breach":[0x1ff,0x082,0x044,0x028,0x010,0x028,0x054,0x0ba,0x1ff],
	"horizon":[0x038,0x044,0x082,0x10f,0x1ff,0x1e1,0x082,0x044,0x038],
	"crimson":[0x000,0x0c6,0x1ef,0x1ff,0x1ff,0x0fe,0x07c,0x038,0x010]}


static func emblem(c: CanvasItem,p: Vector2,key: String,t: float,scale := 1.):
	var ink := Color(Rules.LINKS[key][4])
	var radius := 100.*scale
	c.draw_colored_polygon(diamond(p,radius).slice(0,4),Color(INK,.9))
	c.draw_polyline(diamond(p,radius),ink,4.*scale,true)
	var k := fmod(t*.68,1.)
	c.draw_polyline(diamond(p,radius*(1.+k*.35)),Color(ink,.65*(1.-k)),5.*scale,true)
	var mask: Array = GLYPHS[key]
	for y in 9:
		var color := ink.lerp(WHITE,maxf(0.,1.-absf(k*11.-y-1.)*.55))
		for x in 9:
			if mask[y] & (256>>x):
				c.draw_rect(Rect2(p+Vector2(x-4.5,y-4.5)*ISO*11.*scale,ISO*11.1*scale),color)


static func floor_pass(c: Node2D,z: Dictionary):
	var p: Vector2 = z.center-z.base-Vector2.DOWN*z.lift
	var t: float = z.clock
	var col: Color = z.color
	var rim := diamond(p,HALF-12.)
	var shadow: bool = z.id in ["blackout","abandoned"] and z.active
	c.draw_colored_polygon(rim.slice(0,4),Color(INK,.51) if shadow else Color(col,.083))
	c.draw_polyline(rim,Color(col,.44),5.,true)
	for i in 4:
		var a := rim[i]
		var b := rim[i+1]
		var f := fmod(t*.24+i*.25,1.)
		var color := col if not z.links else Color(Rules.LINKS[z.links[i%z.links.size()]][4])
		var track := a.lerp(b,.12)
		c.draw_line(track,a.lerp(b,.88),Color(color,.25),14.)
		c.draw_line(track.lerp(a.lerp(b,.77),f),track.lerp(a.lerp(b,.77),f)+.085*(b-a),color,5.)
		if z.id in ["quarantine","military"]:
			for j in 12:
				var k := a.lerp(b,.18+.054*j).lerp(p,.05)
				c.draw_line(k,k+Vector2(18,13),INK,13.)
				c.draw_line(k,k+Vector2(18,13),col,6.)
	for dir in z.seams:
		var v := Grid.project(dir.x,dir.y)
		var edge: Vector2 = p+3.5*v
		var inward := p+2.46*v
		var phase := fmod(t*.82,1.)
		if dir.x+dir.y<0: phase = 1.-phase
		var color := Color(Rules.LINKS[z.seams[dir]][4])
		c.draw_line(inward,edge,Color(color,.28),16.)
		c.draw_circle(inward.lerp(edge,phase),9.,color)
		emblem(c,inward,z.seams[dir],t)
	match z.id:
		"gravity","zero":
			for i in 4:
				var f := fmod(t*.46+i*.25,1.)
				if z.id=="zero" or fmod(t,4.)<2.: f = 1.-f
				ring(c,p,80.+f*416.,Color(col,.7*(1.-f)),6.,t+i*PI*.5,4.9)
		"time":
			for i in 2:
				var at: Vector2 = pocket(z,i)-z.base-Vector2.DOWN*z.lift
				ring(c,at,220.,Color(col,.25),31.)
				ring(c,at,220.,col,4.)
				for j in 12:
					var v := Vector2.from_angle(j*PI/6.-t*.35)*ISO
					c.draw_line(at+v*193.,at+v*215.,col,5.)
				c.draw_line(at,at+Vector2.from_angle(-t)*ISO*175.,col,4.)
		"flood","frozen":
			for i in 13:
				var a := p+Grid.project(sin(i*5.7)*2.83,cos(i*8.1)*2.74)
				if z.id=="flood":
					var k := fmod(i*.43+t*.64,1.)
					ring(c,a,k*76.,Color(col,.73*(1.-k)),3.)
				else:
					c.draw_line(a,a+Vector2(87,-43.5),Color(WHITE,.34+.2*sin(t+i)),4.)
		"military":
			if z.active:
				for obj in z.props:
					if obj.gone or obj.kind!="turret": continue
					var at: Vector2 = obj.pos-z.base-Vector2.DOWN*z.lift
					var a := t+at.x
					c.draw_colored_polygon(PackedVector2Array([at,at+Vector2.from_angle(a)*ISO*453.,at+Vector2.from_angle(a+.4)*ISO*453.]),Color(MINT if obj.friendly else col,.15))
		"blackout":
			if t-z.flash<.26: ring(c,z.flash_pos-z.base-Vector2.DOWN*z.lift,147.,Color(WHITE,.25),150.)
		"moon":
			for i in 6:
				var a := p+Grid.project(sin(i*7.)*2.,cos(i*9.)*2.)+Vector2(68.*sin(t+i),0)
				ring(c,a,155.,Color(col,.095),98.)
	for fx in z.effects:
		var at: Vector2 = fx.pos-z.base-Vector2.DOWN*fx.lift
		var k: float = clampf((t-fx.start)/(fx.end-fx.start),0.,1.)
		if fx.kind=="cash": continue
		var color := MINT if fx.kind in ["coin","heal","ally"] else col
		if fx.kind=="lightning": color = ORANGE
		if fx.kind=="ghostlight": color = preload("res://scripts/lamp_colors.gd").LIGHT.get(fx.hue,MINT)
		ring(c,at,fx.radius,Color(color,.2),38.)
		ring(c,at,fx.radius,Color(color,.85),4.)
		if fx.kind=="lightning": ring(c,at,fx.radius*(1.-k),WHITE,3.)


static func label(c: CanvasItem,at: Vector2,s: String,col: Color):
	var font := ThemeDB.fallback_font
	c.draw_string_outline(font,at-Vector2(138,0),s,HORIZONTAL_ALIGNMENT_CENTER,276,20,6,INK)
	c.draw_string(font,at-Vector2(138,0),s,HORIZONTAL_ALIGNMENT_CENTER,276,20,col)


static func objects(c: Node2D,z: Dictionary):
	var t: float = z.clock
	var p: Vector2 = z.center-z.base-Vector2.DOWN*z.lift
	var col: Color = z.color
	for obj in z.props:
		if obj.gone: continue
		var point: Vector2 = obj.pos-z.base-Vector2.DOWN*z.lift
		var ink := MINT if obj.friendly else col
		var tint := Color(2,2,2) if obj.blink>t else Color.WHITE
		if obj.friendly: tint = Color(.45,1.5,1.2)
		if obj.kind=="moon": point = p-Vector2(0,427.)
		if obj.kind=="core": point = p+Vector2(0,-70.)
		if obj.kind in TRIGGER and not obj.friendly and (z.active or obj.kind not in ["turret","generator","courier"]):
			ring(c,point,80.,Color(ink,.95),4.,t,2.)
			ring(c,point,80.,Color(ink,.95),4.,t+PI,2.)
		if obj.kind=="ghost":
			point += Vector2(55.*sin(t+point.y),16.*cos(t+point.y))
			tint.a = .66
		var large: bool = obj.kind in ["core","moon"]
		if z.has("viewer") and (point-Vector2(0,54)).distance_to(z.viewer)<(190. if large else 124.):
			tint.a *= .4
		pose(c,obj.kind,point,t+obj.home.x*.008,1.35 if large else .84,tint)
		if obj.warn>t:
			var target: Vector2 = obj.target-z.base-Vector2.DOWN*z.lift
			var r := 139. if obj.kind=="turret" else 189.
			ring(c,target,r,ink,6.)
			ring(c,target,r*(obj.warn-t)/1.05,WHITE,3.)
			if obj.kind=="turret": c.draw_line(point-Vector2(0,70),target,Color(ink,.85),3.)
		if z.active and obj.kind=="turret" and not obj.friendly:
			label(c,point-Vector2(0,125),"STAND NEAR TO HACK",WHITE)
			if obj.hold>0.: ring(c,point,91.,MINT,8.,0.,obj.hold*TAU)
		if obj.kind=="vault": label(c,point-Vector2(0,125),"FORT KNOX",Color("ffd353"))
	if not z.near: return
	if z.active and z.id=="military":
		var orbit := Vector2.from_angle(t*.68)*ISO
		var flight := p+orbit*544.-Vector2(0,178.+14.*sin(t*4.))
		pose(c,"drone",flight,t,.68)
		c.draw_line(flight,flight+Vector2.DOWN*178.+orbit*75.,Color(col,.48),3.)
	for i in 13:
		var a := p+Grid.project(sin(i*2.43+2)*2.75,cos(i*4.27)*2.75)
		var k := fmod(t*.47+i*.396,1.)
		match z.id:
			"flood","abandoned":
				a += Vector2(74*sin(t*.8+i),23*cos(t+i))
				c.draw_colored_polygon(diamond(a,12.+i%4*4).slice(0,4),Color(WHITE if z.id=="abandoned" else INK,.48))
			"burning","gold","frozen","time","moon","infested":
				a.y += 155.*(k-1.) if z.id=="frozen" else -140.*k
				if z.id=="time": a.y = p.y+sin(i*6.)*300.+8.*sin(i+t*.25)
				c.draw_circle(a,3.+i%4,Color(col,sin(k*PI)))
				if z.id in ["time","frozen"]: c.draw_line(a,a+Vector2(4,13),Color(WHITE,.62),2.)
			"zero","gravity":
				if i<5:
					var at := p+Vector2.from_angle(t*.64+i*1.25)*ISO*(300.+i*36.)
					if i==0: pose(c,"car",at,t,.66)
					else: pose(c,"crate",at-Vector2(0,40.*sin(t+i)),t,.24)
			"charged":
				if i<3 and k<.35:
					var path := PackedVector2Array([a])
					for j in 7: path.append(a+Vector2(j*23.,sin(i*17+j*71+floor(t*12))*24.-j*10))
					c.draw_polyline(path,col,5.)
					c.draw_polyline(path,WHITE,2.)
			"glitch":
				c.draw_rect(Rect2(a+Vector2(sin(i+floor(t*9))*31,0),Vector2(80,5)),Color(CYAN_COLOR if i%2 else PINK,.6))
			"blackout":
				if i%3==0: c.draw_polyline(diamond(a,21.),Color(col,.6+.32*sin(t*3.)),4.)
	if z.id=="spectral":
		for i in z.trail.size():
			pose(c,"ghost",z.trail[i],t,.53,Color(MINT,.45*(1.-i/7.)))
		var travel := fmod(t,9.)/3.
		if travel<1.:
			for i in 3:
				pose(c,"train",p+Grid.project(-4.+travel*8.-i*.72,-2.6),t,.55,Color(MINT,.4))
	for fx in z.effects:
		var at: Vector2 = fx.pos-z.base-Vector2.DOWN*fx.lift
		match fx.kind:
			"heal","coin":
				c.draw_circle(at-Vector2(0,33+sin(t*6.)*6),17.,INK)
				c.draw_circle(at-Vector2(0,33+sin(t*6.)*6),12.,MINT if fx.kind=="heal" else Color("ffce54"))
			"ally": pose(c,"ghost",at,t,1.,Color(MINT,.82))
			"cash": label(c,at-Vector2(0,90+(t-fx.start)*48),"+%d SCRAP"%fx.radius,Color("ffd452"))
			"steam":
				for i in 24:
					var phase := fmod(t*.77+i*.31,1.)
					var drift := Vector2(sin(t+i*3.)*155,cos(i*4.)*56-phase*149)
					c.draw_circle(at+drift,54.,Color("cbecff",.25*(1.-phase)))
			"lightning":
				var path := PackedVector2Array([at])
				for j in 9: path.append(at+Vector2(sin(t*36.+j*7.)*39,-j*48))
				c.draw_polyline(path,Color("8cf7ff88"),11.)
				c.draw_polyline(path,WHITE,3.)


const CYAN_COLOR := Color("55e4ff")
