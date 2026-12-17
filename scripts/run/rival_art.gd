extends RefCounted
## The first row is the finished portrait, followed by the front pose,
## back equipment, front trim and individually animated parts.
const SHEET = preload("res://art/rivals/unmasked.png")
const HEROES := ["protagonist","photographer","volt","swarm","hotwire","highscore"]
const COLORS := [Color("ff405e"),Color("ffc653"),Color("b9ff49"),Color("46e9ff"),Color("ff703b"),Color("c68aff")]
const TITLES := ["DEAD MAN’S DRAW","LAST EXPOSURE","SEVERED SHADOW","HOLLOW QUEEN","MELTDOWN","KILL SCREEN"]
const TIPS := ["Dodge the three-shot fan after a swap.","Break sight before the marked shot.",
	"Sidestep the slash. Avoid the echo.","Get inside the shield dome.",
	"Move clear of the fourth swing.","Save a burst for the second life."]
const EYES := [Vector2(4,-140),Vector2(11,-154),Vector2(-13,-153),Vector2(-18,-153),Vector2(-8,-150),Vector2(2,-148)]
const SIZE := Vector2(256,288)
const FEET := Vector2(128,256)
const RED := Color("ff2856")
const ICE := Color("76ffff")
var id: int
var tint: Color
var back: Node2D
var front: Node2D
var clock := 0.
var forward := true
var spent := false

func _init(hero: String):
	id = HEROES.find(hero)
	tint = COLORS[id]


func portrait(c: CanvasItem, box: Rect2):
	var crop := Rect2(Vector2(id*SIZE.x,0)+FEET+EYES[id]-Vector2(48,53),Vector2(96,96))
	c.draw_texture_rect_region(SHEET,box,crop)


func guide() -> Sprite2D:
	var image := Sprite2D.new()
	image.texture = SHEET
	image.region_enabled = true
	image.region_rect = Rect2(Vector2(id*SIZE.x,0),SIZE)
	image.offset = Vector2(0,-112)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return image


## Keep the original eight-way rig between the two animated costume layers.
## These children inherit the rider's shake, elevation and stealth opacity.
func attach(sprite: AnimatedSprite2D):
	back = Node2D.new()
	front = Node2D.new()
	back.name = "RivalBack"
	front.name = "RivalTrim"
	back.show_behind_parent = true
	for layer in [back,front]:
		layer.scale = Vector2.ONE*2.
		layer.visible = false
		sprite.add_child(layer)
	back.draw.connect(_combat_back)
	front.draw.connect(_combat_front)


func update(actor, delta: float, direction: Vector2):
	clock += delta*(1.25 if actor.enraged else 1.)
	var motion = actor.motion
	var hip: Vector2 = motion.hip if motion.visible else Vector2(0,-66)
	var lean: float = motion.pitch if motion.visible else 0.
	var offset := hip+Vector2(0,66).rotated(lean)
	if motion.visible:
		offset += motion.reach*.33
		offset.x += sin(motion.phase*TAU-.5)*motion.stride*4.+motion.sweep*7.
	forward = direction.y>.25
	spent = actor.continued
	for layer in [back,front]:
		layer.visible = true
		layer.position = offset*2.
		layer.rotation = lean
		layer.scale.x = -2. if direction.x<-.3 else 2.
		layer.queue_redraw()


func _combat_back():
	draw_back(back,Transform2D.IDENTITY,clock)


func _combat_front():
	draw_front(front,Transform2D.IDENTITY,clock,forward)


func _layer(c: CanvasItem, basis: Transform2D, row: int, opacity := 1., reveal := 1.):
	if opacity<=0. or reveal<=0.: return
	var y := clampf(1.-reveal,0.,1.)*SIZE.y
	var crop := Rect2(Vector2(id*SIZE.x,row*SIZE.y+y),SIZE-Vector2(0,y))
	c.draw_set_transform_matrix(basis)
	c.draw_texture_rect_region(SHEET,Rect2(Vector2(0,y)-FEET,crop.size),crop,Color(Color.WHITE,opacity))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## Rotating components are centered on their own atlas frame.
static func part(c: CanvasItem, basis: Transform2D, index: int, at: Vector2, angle := 0., scale := 1., alpha := 1.):
	if scale<=.001 or alpha<=0.: return
	c.draw_set_transform_matrix(basis*Transform2D(angle,Vector2.ONE*scale,0.,at))
	c.draw_texture_rect_region(SHEET,Rect2(-SIZE*.5,SIZE),Rect2(Vector2(index*SIZE.x,4*SIZE.y),SIZE),Color(Color.WHITE,alpha))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func arc_bolt(c: CanvasItem, start: Vector2, end: Vector2, seed_value: int, color: Color):
	var path := PackedVector2Array([start])
	for j in range(1,12):
		var wobble := sin(seed_value*38.61+j*17.032)*cos(j*4.12+seed_value)*10.
		path.append(start.lerp(end,j/12.)+Vector2(wobble,wobble*.43))
	path.append(end)
	c.draw_polyline(path,Color(color,color.a*.3),7.,true)
	c.draw_polyline(path,color,2.6,true)
	c.draw_polyline(path,Color(Color.WHITE,color.a*.9),1.,true)


func draw_back(c: CanvasItem, basis: Transform2D, t: float, alpha := 1., wings := 1.):
	var wave := sin(t*3.4)
	var pose := basis
	match id:
		0:
			part(c,basis,0,Vector2(0,-141),t*.27,1.,alpha)
			pose = basis.rotated_local(wave*.052)
		1:
			part(c,basis,1,Vector2(6,-148),t*.18,1.,alpha)
			pose = basis.rotated_local(wave*.042)
		2: pose = basis.rotated_local(wave*.045)
		3:
			if wings<=.001: return
			pose = basis.translated_local(Vector2(0,-105)).scaled_local(Vector2(.92+.08*cos(t*6.),1.)*wings).translated_local(Vector2(0,105))
		4:
			var spread := 1.+.03*wave-.22*exp(-pow(t-1.25,2)/.012)
			pose = basis.scaled_local(Vector2(spread,1.))
		5: return
	_layer(c,pose,2,alpha)


func draw_front(c: CanvasItem, basis: Transform2D, t: float, facing_front := true, alpha := 1.):
	var trim := basis
	if id==3:
		trim = trim.translated_local(Vector2(0,3.*sin(t*3.4)))
	if facing_front or id==3:
		_layer(c,trim,3,alpha)
	match id:
		0: part(c,basis,2,Vector2(1,-147),0.,1.,alpha)
		3:
			for j in 3:
				var a := t*1.45+j*TAU/3.
				part(c,basis,3,Vector2(-8+99*cos(a),-79+32*sin(a)),.2*cos(a),1.,alpha)
		4:
			c.draw_set_transform_matrix(basis)
			for s in [-1,1]:
				arc_bolt(c,Vector2(70*s,-180),Vector2(43*s,-105),floori(t*12)+s,Color(tint,alpha))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		5:
			var heart := Vector2(0,-237+4*sin(t*3.4))
			if not spent:
				part(c,basis,5,heart,0.,1.,alpha if t>1.65 else alpha*.36)
			c.draw_set_transform_matrix(basis)
			if t<1.65 and not spent:
				c.draw_polyline(PackedVector2Array([heart+Vector2(-2,-13),heart+Vector2(3,-2),heart+Vector2(-2,3),heart+Vector2(1,13)]),Color(Color("100918"),alpha),3.)
			for j in 20:
				var p := Vector2((1 if j%2 else -1)*(43+j*17%36),-22-fmod(t*41.+j*73.,186.))
				c.draw_rect(Rect2(p,Vector2(12 if j%5==0 else 5,5)),Color(tint if j%4 else ICE,alpha))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)


func pose(c: CanvasItem, basis: Transform2D, t: float, alpha := 1., wings := 1., reveal := 1.):
	if alpha<=0.: return
	draw_back(c,basis,t,alpha,wings)
	_layer(c,basis,1,alpha,reveal)
	if reveal>=1. or id!=5:
		draw_front(c,basis,t,true,alpha)
