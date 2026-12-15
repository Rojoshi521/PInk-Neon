extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(49,9,247,294),Rect2(329,8,276,289),Rect2(631,8,269,285),Rect2(937,8,257,285),Rect2(1236,8,258,294)]
const CHEST := [Rect2(19,307,282,302),Rect2(319,307,290,302),Rect2(621,307,268,302),Rect2(915,307,264,302),Rect2(1216,307,294,302)]
const GUN := Rect2(918,664,596,275)
const COLORS := [Color("ff303d"),Color("ff8a21"),Color("74ff40"),Color("38ceff"),Color("b15aff"),Color("ff308a")]
var spin := 0.
var wind := 0.
var brace := 0.
var heat := 0.
var fall := 0.
var recoil := 0.
var lock := -1
var flare := -1
var hip := Vector2.ZERO
var neck := Vector2.ZERO
var grip := Vector2.ZERO
var muzzle := Vector2.ZERO
var sweep := false


func _init():
	sheet = preload("res://art/clipper/clipper_rig.png")


func pose(actor, dt: float):
	_orient(actor)
	clock += dt
	gait = move_toward(gait,clampf(actor.velocity.length()/145.,0.,1.) if not actor.dead else 0.,dt*7.)
	stride += dt*7.5*gait
	fall = minf(1.,fall+dt/.6) if actor.dead else 0.
	heat = move_toward(heat,float(actor.action == "hot"),dt*3.)
	sweep = actor.action in ["warn","sweep"]
	lock = actor.color_index if actor.action in ["lock","locked"] else -1
	var firing: bool = actor.action in ["burst","locked","sweep"]
	brace = move_toward(brace,float(actor.action != "" and actor.action != "hot" and not actor.dead),dt*4.)
	wind = move_toward(wind,brace,dt*(1.6 if brace > 0 else .7))
	spin += dt*(.9+wind*17.+fall*40.)
	recoil = maxf(0.,recoil-dt*12.) if firing else 0.
	hip = Vector2(0,-71-absf(sin(stride))*4*gait+brace*5+fall*54)
	neck = hip+Vector2(0,-54+sin(clock*3)*1.7+heat*12+fall*29)+_project(forward)*(5*brace+heat*14+fall*22)
	grip = hip+Vector2(-23+forward.x*21,-10+heat*18-brace*9)+_project(forward)*12
	if view >= 3:
		grip.x = 17.
	var aim := Vector2(absf(cos(actor.aim)),sin(actor.aim))
	var axis := Vector2(.88,.37).lerp(Vector2(aim.x,aim.y*.55),brace)
	grip -= axis*recoil*5.
	muzzle = grip+axis*78+Vector2(0,fall*21+heat*18)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func origin() -> Vector2:
	return muzzle*Vector2(mirror,1)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"spin",&"wind",&"brace",&"heat",&"fall",&"recoil",&"hip",&"neck",&"grip",&"muzzle"]

func _draw_pose() -> void:
	var step := sin(stride)*gait
	var rear := view >= 3
	if rear:
		_gun()
	_arm(1)
	_leg(1,step)
	_leg(-1,-step)
	if not rear:
		var belt := hip+Vector2([4,19,27][view],4)
		_part(Rect2(758,635,119,363),Vector2(65,14),belt,.13*step+.1*forward.x,Vector2(.22,.175))
	var body: Rect2 = CHEST[view]
	_part(body,Vector2(body.size.x*.5,265),hip,(hip-neck).angle()-PI/2,Vector2(.296,.263))
	var head: Rect2 = HEAD[view]
	_part(head,Vector2(head.size.x*.5,246),neck+Vector2(0,-3+heat*7+recoil*2),.025*step+.22*heat+.46*fall,Vector2.ONE*.316)
	if sweep or lock >= 0:
		for i in 3:
			var p := neck+Vector2([6,26,33,-10,0][view]+(i-1)*4,29)
			var col := _color(i+int(clock*10))
			draw_circle(p*Vector2(mirror,1),9.,Color(col,.26))
			draw_line(p*Vector2(mirror,1)-Vector2(0,5),p*Vector2(mirror,1)+Vector2(0,5),col,2.)
	if not rear:
		_gun()
	_arm(-1)
	if heat > 0 or fall > 0:
		for i in 15:
			var u := fmod(i*.618+clock*1.7,1.)
			var p := neck+Vector2(-35+sin(i*9.)*13-u*18,-u*59)
			draw_circle(p*Vector2(mirror,1),3+u*9,Color(COLORS[i%6],(1-u)*maxf(heat,fall)*.6))


func _leg(s: float, step: float):
	var hip_joint := hip+_project(side)*s*15
	var ankle := Vector2(0,-12)+_project(side*s*(19+brace*6)+forward*(step*25+s*4))
	ankle.y -= maxf(0.,s*cos(stride))*gait*12
	var knee := hip_joint.lerp(ankle,.48)+_project(forward)*(4.+brace*5+fall*21+absf(step)*5.)
	var profile := view in [1,2,3]
	var x := 511 if profile else 279
	var j := 91 if profile else 78
	var width := 197 if profile else 162
	var tint := Color("e2ceda") if s > 0 else Color.WHITE
	_bone(Rect2(x,635,width,175),Vector2(j,25),Vector2(j,135),hip_joint,knee,.249,tint)
	_bone(Rect2(x,752,width,250),Vector2(j,18),Vector2(j,164),knee,ankle,.245,tint)


func _arm(s: float):
	var a := neck+_project(side)*s*33+Vector2(0,19)
	var b := a+Vector2(s*3,25)-_project(forward)*6
	var hand := grip.lerp(muzzle,.38 if s>0 else 0.)+Vector2(0,-12 if s>0 else 4)
	if view >= 3 and s < 0:
		hand = a+Vector2(12,42)
	var bend := clampf((24.-b.distance_to(hand))/18.,0.,1.)
	b += Vector2(s*14,-2)*bend
	_bone(Rect2(48,630,159,178),Vector2(84,60),Vector2(70,162),a,b,.255,Color.WHITE)
	draw_circle(b*Vector2(mirror,1),9.,Color("bc6f59"))
	_bone(Rect2(48,773,159,234),Vector2(70,19),Vector2(90,176),b,hand,.24,Color.WHITE)


func _color(i: int) -> Color:
	return COLORS[lock if lock >= 0 else i%6]


func _gun():
	var axis := muzzle-grip
	var angle := axis.angle()
	var length := axis.length()
	_part(GUN,Vector2(159,155),grip,angle,Vector2(length/403.,.18))
	draw_set_transform(origin(),angle*mirror,Vector2(mirror,1))
	var width := lerpf(7.,16.,absf(sin(angle)))
	draw_circle(Vector2.ZERO,17.,Color("190f19"))
	for i in 6:
		var p := Vector2.from_angle(spin+i*TAU/6)*Vector2(width,13)
		var col := _color(i)
		draw_circle(p,5.,Color("100b13"))
		draw_circle(p,3.6,col)
		draw_circle(p,1.8,Color.WHITE)
		if sweep or lock >= 0:
			draw_line(Vector2(-length*.37,p.y),Vector2(-14,p.y),Color(col,.86),2.)
	if recoil > 0 and flare >= 0:
		var col := _color(flare)
		draw_circle(Vector2(6,0),24*recoil,Color(col,.4))
		draw_colored_polygon([Vector2(-4,-9),Vector2(38*recoil,0),Vector2(-4,9)],col)
		draw_circle(Vector2(4,0),8*recoil,Color.WHITE)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
