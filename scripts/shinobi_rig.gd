extends "res://scripts/elite_rig.gd"
const Star = preload("res://scripts/effects/shuriken.gd")
const HEAD := [Rect2(24,4,286,320),Rect2(319,4,316,320),Rect2(635,4,295,320),
	Rect2(936,4,291,320),Rect2(1245,4,276,320)]
const BODY := [Rect2(20,345,295,267),Rect2(338,345,260,267),Rect2(665,345,211,267),
	Rect2(941,345,263,267),Rect2(1234,345,287,267)]
var hand := Vector2.ZERO
var held := false
var draw_blade := 0.0
var arc := 0.0
var swing := 0.0
var grip := Vector2.ZERO
var blade_angle := 0.0
var tuck := 0.0
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var fall := 0.0
var run := 0.0


func _init() -> void:
	sheet = preload("res://art/shinobi/shinobi.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	var leap: bool = actor._move == "leap"
	var throwing: bool = actor._move == "throw"
	var land: float = actor.LAND
	held = throwing and t < actor.RELEASE
	var toss := smoothstep(0,.23,t)*(1-smoothstep(.46,.7,t)) if throwing else 0.0
	var release := smoothstep(.22,.38,t)
	draw_blade = smoothstep(.13,.44,t)*(1-smoothstep(land+.32,land+.68,t)) if leap else 0
	tuck = actor.lift/111.0
	swing = smoothstep(land-.17,land+.08,t) if leap else 0
	arc = smoothstep(land-.13,land,t)*(1-smoothstep(land+.05,land+.32,t)) if leap else 0
	var crouch := smoothstep(0,.27,t)*(1-smoothstep(.34,.55,t)) if leap else 0.0
	if leap:
		crouch += smoothstep(land-.1,land+.03,t)*(1-smoothstep(land+.12,land+.55,t))
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor._move == "" and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/108,.8,3),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(2*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+fall*42+crouch*15)
	lean = forward.x*(run*.26+tuck*.19+crouch*.32+toss*(release*.47-.2))-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.5*sin(clock*3.4)+fall*32)
	var shoulder := _shoulder(-1)
	var windup := shoulder+_project(-side*25+forward*lerpf(-35,58,release))+Vector2(0,-17+release*19)
	var wrist := _rest(-1).lerp(windup,toss)
	var back := neck-_project(forward*33+side*35)+Vector2(0,-10)
	var attack := shoulder+_project(forward*lerpf(35,51,swing)-side*17)+Vector2(0,-48+64*swing)
	grip = back.lerp(attack,draw_blade)
	blade_angle = lerpf(-.37,lerpf(2.15,-1.14,swing),draw_blade)
	var grab := smoothstep(0,.16,t)*(1-smoothstep(land+.54,land+.68,t)) if leap else 0.0
	hand = wrist.lerp(grip,grab)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18)+Vector2(0,11)


func _rest(s: float) -> Vector2:
	return _shoulder(s)+_project(side*s*7+forward*(8-s*cos(stride)*gait*22))+Vector2(0,41-run*11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9)+(1-gait)*s*(5+tuck*19)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-19-tuck*(17+s*6)-lift*(7+run*9))+_project(side*s*15+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14)+side*s*3)
	knee.y -= lift*4+tuck*12
	var front := view == 0 or view == 4
	var x := 390 if front else 677
	var width := 147 if front else 199
	var cx := 66 if front else 69
	var w := .223 if front else .195
	var tint := Color(.78,.74,.85) if far else Color.WHITE
	_bone(Rect2(x,648,width,155),Vector2(cx,33),Vector2(cx,132),hip,knee,w,tint)
	_bone(Rect2(x,762,width,152),Vector2(cx,18),Vector2(cx,129),knee,ankle,w,tint)
	_part(Rect2(x,858,width,147),Vector2(cx,33),ankle,forward.x*(lift*.39+tuck*.47),Vector2(w,.18),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand*Vector2(mirror,1) if s < 0 else _rest(s)-_project(forward*tuck*42)
	var joint := shoulder.lerp(wrist,.5)+_project(side*s*9-forward*8)+Vector2(0,draw_blade*5)
	var tint := Color(.78,.75,.86) if far else Color.WHITE
	_bone(Rect2(86,639,155,173),Vector2(85,54),Vector2(56,152),shoulder,joint,.214,tint)
	_bone(Rect2(78,769,123,235),Vector2(64,22),Vector2(62,184),joint,wrist,.21,tint)


func _sword() -> void:
	if arc > 0:
		var a: float = (PI/2+blade_angle)*mirror+(PI if mirror < 0 else 0.0)
		for i in 6:
			var start := a-i*.24*mirror
			var end := start-.26*mirror
			draw_arc(grip*Vector2(mirror,1),77,minf(start,end),maxf(start,end),9,
				Color(1,.06,.53,arc*(1-i*.15)),17-i*2,true)
			draw_arc(grip*Vector2(mirror,1),80,minf(start,end),maxf(start,end),9,
				Color(1,.92,1,arc*(1-i*.15)),4,true)
	_part(Rect2(1004,622,112,394),Vector2(53,58),grip,blade_angle,Vector2(.235,.256))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hand",&"draw_blade",&"arc",&"swing",&"grip",&"blade_angle",&"tuck",&"hips",&"neck",&"lean",&"fall",&"run"]

func _draw_pose() -> void:
	var rear := view >= 3
	_part(Rect2(1202,636,275,382),Vector2(155,47),neck-_project(forward*20+side*11)+Vector2(0,11),
		lean+forward.x*(run*.64+tuck*1.06)+.09*sin(clock*4),Vector2(.2,.24))
	if not rear and draw_blade == 0:
		_sword()
	_leg(1,true)
	_leg(-1,false)
	_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,224),hips,lean,Vector2(.231,.234))
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-3*forward.x,-27).rotated(lean)
	_part(head,head.size*.5,center,lean*.6,Vector2(.263,.238))
	if rear or draw_blade > 0:
		_sword()
	_arm(-1,false)
	if held:
		Star.star(self,hand,clock*12)
