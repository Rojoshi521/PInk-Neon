extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(28,3,279,274),Rect2(337,5,282,266),Rect2(635,3,272,269),
	Rect2(935,5,278,270),Rect2(1230,4,277,265)]
const BODY := [Rect2(30,306,299,253),Rect2(357,303,256,258),Rect2(679,304,198,256),
	Rect2(938,305,241,253),Rect2(1227,304,285,253)]
const PACK := Rect2(1203,610,310,365)
const ORANGE := Color("ff8a15")
const GEAR := preload("res://art/mercenary/mercenary.png")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var hand := Vector2.ZERO
var barrel := Vector2.ZERO
var lean := 0.
var aim := 0.
var kick := 0.
var slide := 0.
var crouch := 0.
var inject := 0.
var charge := 0.
var fall := 0.
var dazed := 0.
var dash := 0.
var tired := 0.
var motion := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/rusher/rusher_rig.png")


func prepare_shot(actor: Node) -> void:
	aim = 1.
	pose(actor,0.)
	kick = 1.


func shot_origin() -> Vector2:
	return (hand+barrel)*Vector2(mirror,1)


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var move: String = actor.action
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	motion = actor.velocity.normalized()
	gait = move_toward(gait,clampf(speed/200.,0.,1.) if move == "" and not actor.dead else 0.,dt*10)
	if gait > .01:
		stride = fmod(stride+dt*TAU*clampf(speed/128.,.9,3.2),TAU)
	fall = minf(1.,fall+dt*2.5) if actor.dead else 0.
	slide = move_toward(slide,float(move=="slide"),dt*8)
	crouch = move_toward(crouch,float(move=="windup"),dt*8)
	dazed = move_toward(dazed,float(move=="stun"),dt*7)
	dash = move_toward(dash,float(move=="dash"),dt*13)
	tired = move_toward(tired,float(actor.exhausted>0),dt*4)
	charge = move_toward(charge,float(actor.boost>0 or actor.overlit>0 or move=="dash"),dt*6)
	inject = smoothstep(0.,.32,t)*(1.-smoothstep(.48,.7,t)) if move=="inject" else 0.
	aim = move_toward(aim,float(move=="slide"),dt*10)
	kick = maxf(0.,kick-dt*5.)
	var idle := (1.-gait)*sin(clock*4)
	hips = Vector2(side.x*(4*gait*sin(stride)+2*idle),-HIP_HEIGHT+gait*(4+4*cos(stride*2))+slide*38+crouch*24+dash*11+fall*45+dazed*12)
	lean = forward.x*(.31*gait+.65*crouch+.63*dash-.24*slide-.16*kick+.34*dazed+.21*tired)-fall*1.49
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.9*idle+9*dazed+fall*12)
	var rest := _shoulder(-1)+Vector2(0,43-11*gait)+_project(forward*(gait*cos(stride)*21-26*dash))
	hand = rest.lerp(neck+Vector2(0,14)+_project(forward*(23-kick*8)-side*12),aim)
	barrel = _project(forward)*64+Vector2(0,-8-kick*10)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+Vector2(side.x*s*23-10*forward.x,12+side.y*s*5)


func _leg(s: float) -> void:
	var cycle := stride+(PI if s>0 else 0.)
	var lift := maxf(0.,-sin(cycle))*gait
	var reach := cos(cycle)*gait*29+s*(5+slide*42+crouch*23+dash*37)
	var hip := hips+_project(side*s*11)
	var ankle := Vector2(fall*(34+s*12),-17-19*lift)+_project(side*s*15+forward*reach)
	var knee := hip.lerp(ankle,.51)+_project(forward*(4+lift*16+crouch*16)+side*s*4)
	knee.y -= lift*7+slide*(14 if s>0 else -8)
	var front := view == 0 or view == 4
	var x := 446 if view == 0 else (941 if view==4 else 693)
	var width := 169 if view == 0 else (99 if view==4 else 171)
	var cx := 77 if view == 0 else (49 if view == 4 else 69)
	var tint := Color(.78,.73,.84) if s>0 else Color.WHITE
	_bone(Rect2(x,599,width,252),Vector2(cx,28),Vector2(cx,211),hip,knee,.26 if view==4 else .209,tint)
	_bone(Rect2(x,793,width,143),Vector2(cx,18),Vector2(cx,118),knee,ankle,.235,tint)
	_part(Rect2(x,886,width,115),Vector2(cx,25),ankle,forward.x*(lift*.65-slide*s*.38),Vector2(.24 if front else .217,.2),tint)


func _arm(s: float) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	if s > 0:
		wrist = shoulder+Vector2(0,42-gait*19)+_project(side*5-forward*(cos(stride)*gait*26+dash*24))
		wrist = wrist.lerp(hand+_project(forward)*33,aim)
		wrist = wrist.lerp(neck+Vector2(0,16)+_project(forward*15),inject)
	var elbow := shoulder.lerp(wrist,.5)+_project(side*s*(6+inject*9)-forward*10*gait)+Vector2(0,aim*15+inject*8)
	var tint := Color(.76,.73,.84) if s>0 and view in [1,2,3] else Color.WHITE
	var x := 246 if s>0 else 26
	_bone(Rect2(x,595,144,228),Vector2(79,59),Vector2(61,197),shoulder,elbow,.233,tint)
	_bone(Rect2(x,768,144,226),Vector2(61,26),Vector2(71,164),elbow,wrist,.222,tint)


func _gear() -> void:
	var turn := lerp_angle(.86+.18*sin(stride)*gait,barrel.angle(),aim)
	var length_px := lerpf(47,barrel.length(),aim)
	sheet = GEAR
	_part(Rect2(665,688,451,221),Vector2(157,67),hand,turn,Vector2(length_px/289,.2))
	sheet = preload("res://art/rusher/rusher_rig.png")


func _pack() -> void:
	var anchor := neck+Vector2(-forward.x*29,16+sin(stride)*gait*3).rotated(lean)
	_part(PACK,Vector2(162,190),anchor,lean,Vector2(.22,.21))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"hand",&"barrel",&"lean",&"aim",&"kick",&"slide",&"crouch",&"inject",&"charge",&"fall",&"dazed",&"dash",&"tired",&"motion"]

func _draw_pose() -> void:
	var torso: Rect2 = BODY[view]
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-3*forward.x,-29).rotated(lean*.73)+Vector2(sin(clock*15)*dazed*4,dazed*6)
	var ratio := Vector2(.24 if view!=2 else .26,.24)
	if (gait > .62 or dash > 0) and not motion.is_zero_approx():
		for i in [2,1]:
			var offset: Vector2 = -motion*Vector2(mirror,1)*i*(12+dash*23)
			var ghost := Color(1,.48,.07,(.18+.22*dash)/i)
			_part(torso,Vector2(torso.size.x*.5,221),hips+offset,lean,ratio,ghost)
			_part(head,head.size*.5,center+offset,lean*.52,Vector2(.284,.284),ghost)
	var rear := view >= 3
	if not rear:
		_pack()
	_leg(1)
	_leg(-1)
	if rear:
		_arm(-1)
		_gear()
	elif inject <= .01:
		_arm(1)
	_part(torso,Vector2(torso.size.x*.5,221),hips,lean,ratio)
	if rear:
		_arm(1)
		_pack()
	else:
		_arm(-1)
		_gear()
		if inject > .01:
			_arm(1)
	_part(head,head.size*.5,center,lean*.52,Vector2(.284,.284))
	if dazed > 0:
		for i in 3:
			var angle := i*TAU/3+clock*6
			var p := center*Vector2(mirror,1)+Vector2(cos(angle)*27,-46+sin(angle)*7)
			draw_circle(p,4*dazed,ORANGE)
			draw_circle(p,2*dazed,Color.WHITE)
