extends Node2D
## Render front and back independently so animated wings stay behind the same
## eight-way body used by the player, regardless of the equipped combat class.
const Rival = preload("res://scripts/run/rival_art.gd")
const INK := Color("180f28")
const GOLD := Color("ffcd58")
const WHITE := Color("fff8da")
static var atlas: Texture2D
var back := Node2D.new()
var rival
var hero := ""
var index := 0
var coat := 0
var gun := 0
var tint := Color.WHITE
var tone := Color.WHITE
var clock := 0.
var direction := Vector2.DOWN
var muzzle := Vector2.ZERO
var equipped := false
var pistol := false
var active := false
var recoil := 0.

func attach(body: AnimatedSprite2D):
	for layer in [back,self]:
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.scale = Vector2.ONE*2.5
		body.add_child(layer)
	back.show_behind_parent = true
	back.draw.connect(_behind)

func wear(id: String,suit: int,skin: int):
	hero = id
	index = Rival.HEROES.find(id)
	coat = suit
	gun = skin
	tint = Run.CHARACTERS[id].accent
	tone = Color(Run.mastery.GOLD[id])
	active = suit>=15 or skin>0
	visible = active
	back.visible = active
	if active and not atlas: atlas = load("res://art/mastery.res")
	rival = Rival.new(id) if suit==36 else null
	back.queue_redraw()
	queue_redraw()

func follow(p,dt: float):
	if not active: return
	var rig = p.motion
	var shift := Vector2.ZERO
	var lean := 0.
	if rig.visible:
		lean = rig.pitch
		shift = (rig.hip+Vector2(0,66).rotated(lean)+rig.reach*.23)*.8
	elif p.state=="crouch":
		shift.y = 30.
	var aim: Vector2 = p.facing_vector()
	var armed: bool = p.weapon()!="" and p.state not in ["sprint","slide","dash","crouch"] and not p._vaulting
	var tip := Vector2.ZERO
	if armed and gun:
		tip = p.muzzle_position()-p.sprite.position
		if rig.visible and rig.illustration: tip = rig.illustration.mount(true)*.8
		elif p.trio.specialized(): tip = Vector2(0,-78)+aim*65.
		elif rig.visible:
			var barrel: Vector2 = rig.barrel+rig.reach
			barrel.y -= rig.barrel.x*rig.side*rig.kick*.086
			tip = (rig.hip+barrel.rotated(lean))*.8
	drive(dt,aim,shift,lean,armed,(tip-shift).rotated(-lean),p.weapon()=="pistol",rig.recoil*rig.shot/rig.shot_length)

func drive(dt: float,aim: Vector2,shift: Vector2,lean: float,armed: bool,tip: Vector2,short_gun := false,kick := 0.):
	if not active: return
	clock += dt
	direction = aim
	muzzle = tip
	equipped = armed
	pistol = short_gun
	recoil = kick
	for layer in [back,self]:
		layer.position = shift*2.5
		layer.rotation = lean
		layer.queue_redraw()

func part(c,row: int,at: Vector2,angle := 0.,size := Vector2.ONE,ink := Color.WHITE):
	c.draw_set_transform(at,angle,size)
	c.draw_texture_rect_region(atlas,Rect2(-128,-128,256,256),Rect2(index*512,row*512,512,512),ink)
	c.draw_set_transform(Vector2.ZERO)

func _rival_pose() -> Transform2D:
	return Transform2D(0.,Vector2(-.80 if direction.x<-.3 else .80,.8),0.,Vector2.ZERO)

func _dye() -> Color:
	match coat:
		53: return Color("fff0ba").lerp(tint,.38+.23*sin(clock*4.))
		15: return tint.lightened(.3)
		25: return Color("ffbfff")
		35: return Color("ffdf85")
		37: return Color.from_hsv(fposmod(clock*.28,.999),.62,1.)
	return Color.WHITE

func _behind():
	if direction.y<-.2: _weapon(back)
	if rival:
		rival.draw_back(back,_rival_pose(),clock)
		return
	if coat<15: return
	var pulse := sin(clock*3.)
	var hub := Vector2(-direction.x*8.,-80.)
	if coat==53:
		for i in 6:
			var ray := Vector2.from_angle(clock*.68+i*PI/3.)
			var origin := hub-Vector2(0,49.)
			back.draw_arc(origin,82.,ray.angle(),ray.angle()+.7,10,_dye(),4.)
			back.draw_line(origin+ray*86.,origin+ray*108.,tint,5.)
	var wave := sin(clock*19.) if index==3 else pulse
	if coat in [35,37]:
		back.draw_arc(hub-Vector2(0,51),58.+4.*pulse,0,TAU,30,Color(tone if coat==35 else _dye(),.84),3.)
		for j in 10:
			var p := hub-Vector2(0,51)+Vector2.from_angle(clock*.38+TAU*j/10.)*65.
			back.draw_rect(Rect2(p-Vector2(2,2),Vector2(4,4)),WHITE)
	for side in [-1.,1.]:
		var span := .74 if coat==15 else .9 if coat==25 else 1.
		var width := clampf(1.-side*direction.x*.24,.72,1.1)
		part(back,3,hub,side*wave*(.20 if index==3 else .06),Vector2(side*width,1.)*span,_dye())

func _weapon(c):
	if not equipped or not gun: return
	var ink: Color = {5:Color("aecfff"),13:tint.lightened(.16),20:GOLD,29:Color.from_hsv(fposmod(.5+clock*.56,1.),.72,1.),31:tone}.get(gun,Color.WHITE)
	var angle := direction.angle()
	var k := Vector2(.56 if pistol else .92,.83 if pistol else 1.)
	var tip := muzzle-direction*minf(7.,recoil*6.)
	if index==4:
		for side in [-1,1]:
			part(c,2,tip+direction.orthogonal()*side*28.,angle+side*.28,k*.8,ink)
	else:
		part(c,2,tip,angle,k,ink)
	if gun in [13,29,31]:
		var spot := tip-direction*k.x*(53.-40.*fposmod(clock*1.8,1.))
		c.draw_circle(spot,6.,Color(ink,.42))
		c.draw_line(spot-Vector2(0,6),spot+Vector2(0,6),WHITE,2.)
		c.draw_line(spot-Vector2(5,0),spot+Vector2(5,0),WHITE,2.)

func _draw():
	var side := -1. if direction.x<-.25 else 1.
	var lift := sin(clock*3.)*1.5
	var top := Vector2(direction.x*8.,[-148.,-155.,-151.,-158.,-152.,-151.][index]+lift)
	var middle := Vector2(direction.x*3.,-77.+lift*.44)
	if rival:
		rival.draw_front(self,_rival_pose(),clock,direction.y>.25)
	elif coat>=25:
		var dye := _dye()
		var w := Vector2(side*(1.-absf(direction.x)*.24),1.)
		part(self,1,middle,0.,w,dye)
		if coat>=30:
			part(self,0,top,side*.025*sin(clock*2.2),Vector2(side,1.),dye)
			match index:
				0:
					for j in 3:
						var a := clock*1.9+TAU*j/3.
						draw_set_transform(Vector2(cos(a)*61,-70+sin(a)*20),a*.4,Vector2.ONE)
						draw_rect(Rect2(-7,-10,14,20),INK)
						draw_rect(Rect2(-6,-9,12,18),WHITE)
						draw_set_transform(Vector2(cos(a)*61,-70+sin(a)*20),a*.4+.79,Vector2.ONE)
						draw_rect(Rect2(-3,-3,6,6),Color("e43463"))
						draw_set_transform(Vector2.ZERO)
				1:
					for j in 3:
						var a := clock*.95+TAU*j/3.
						var p := Vector2(cos(a)*82.,-81.+sin(a)*18.)
						draw_circle(p,10.,INK)
						draw_arc(p,8.,0,TAU,12,tone,3.)
						draw_circle(p+Vector2(-1,-2),3.,Color.CYAN)
				2:
					for j in 4:
						var a := clock*1.65+j*1.57
						draw_arc(middle,65.,a,a+.62,8,Color(tone,.6),2.)
				3:
					for sign_x in [-1.,1.]:
						var p := middle+Vector2(sign_x*67.,-12.+sin(clock*6.+sign_x)*11.)
						draw_circle(p+Vector2(0,-7),6.,Color("99ffff"))
						draw_circle(p,9.,INK)
						draw_rect(Rect2(p-Vector2(5,4),Vector2(10,8)),GOLD)
						draw_line(p-Vector2(0,4),p+Vector2(0,4),INK,3.)
				4:
					for j in 7:
						var u := fposmod(clock*1.14+j*.37,1.)
						var p := middle+Vector2((58.+sin(u*6.+j)*10.)*(-1 if j%2 else 1),-70.*u)
						draw_rect(Rect2(p,Vector2(3,7)*(1.-u)),Color("ffb630"))
				5:
					for j in 6:
						var a := clock*1.5+j*TAU/6.
						var p := Vector2(cos(a)*70.,-68.+sin(a)*19.)
						draw_rect(Rect2(p-Vector2.ONE*4.,Vector2(8,8)),Color.from_hsv(j/6.,.82,1.))
	if direction.y>=-.2: _weapon(self)
