extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(37,7,286,260),Rect2(350,7,292,260),Rect2(653,7,295,260),
	Rect2(956,7,271,260),Rect2(1241,7,282,260)]
const BODY := [Rect2(70,291,247,295),Rect2(389,291,234,295),Rect2(701,291,205,295),
	Rect2(964,291,218,295),Rect2(1240,291,243,295)]
const PINK := Color("ff138e")
var palm := Vector2.ZERO
var grip := Vector2.ZERO
var angle := 0.0
var sip := 0.0
var draw_flask := 0.0
var power := 0.0
var reach := 0.0
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var fall := 0.0
var run := 0.0


func _init() -> void:
	sheet = preload("res://art/ruffian/ruffian.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	var beam: bool = actor._move == "beam"
	var shot: bool = actor._move == "aim"
	sip = smoothstep(.19,.52,t)*(1-smoothstep(.85,1.12,t)) if beam else 0.0
	draw_flask = smoothstep(0,.19,t)*(1-smoothstep(1.12,1.34,t)) if beam else 0.0
	var cast := smoothstep(.32,.48,t)*(1-smoothstep(.57,.85,t)) if shot else 0.0
	reach = smoothstep(1.37,1.73,t)*(1-smoothstep(2.3,2.62,t)) if beam else cast
	power = smoothstep(.51,1.45,t)*(1-smoothstep(2.23,2.57,t)) if beam else 0.0
	if shot:
		power = smoothstep(0,.34,t)*(1-smoothstep(.47,.69,t))
	actor.hit_material.set_shader_parameter("charge",power*(1.12+.15*sin(clock*29)))
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor._move == "" and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/108,.8,3),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(2*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+fall*42+reach*4)
	lean = forward.x*(run*.23+reach*.19-sip*.16)-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.5*sin(clock*3.4)+fall*32)
	var back := neck-_project(forward*28+side*25)+Vector2(0,12)
	angle = lerpf(-.54+lean,-2.07,sip)
	var mouth := neck+Vector2(forward.x*18+4,-10-7*sip)
	grip = back.lerp(mouth+Vector2(0,25).rotated(-2.07),sip)
	grip.y -= 23*sin(PI*sip)
	var shoulder := _shoulder(-1)
	var hand := _rest(-1).lerp(grip,draw_flask)
	var gather := shoulder+_project(-side*15+forward*13)+Vector2(0,18)
	hand = hand.lerp(gather,power*(1-draw_flask))
	hand = hand.lerp(shoulder+_project(forward*61-side*7)+Vector2(0,-5),reach)
	palm = hand*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18)+Vector2(0,11)


func _rest(s: float) -> Vector2:
	return _shoulder(s)+_project(side*s*7+forward*(8-s*cos(stride)*gait*22))+Vector2(0,41-run*11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9)+(1-gait)*s*(5+reach*12)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-19-lift*(7+run*9))+_project(side*s*15+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := (426 if s < 0 else 555) if front else 831
	var width := 129 if front else 208
	var cx := (67 if s < 0 else 56) if front else 79
	var w := .245 if front else .19
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,608,width,168),Vector2(cx,38),Vector2(cx,140),hip,knee,w,tint)
	_bone(Rect2(x,726,width,192),Vector2(cx,22),Vector2(cx,175),knee,ankle,w,tint)
	_part(Rect2(x,868,width,142),Vector2(cx,33),ankle,forward.x*lift*.39,Vector2(w,.19),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := palm*Vector2(mirror,1) if s < 0 else _rest(s)-_project(forward*reach*23)
	var joint := shoulder.lerp(wrist,.51)+_project(side*s*6-forward*5)+Vector2(0,24*draw_flask if s < 0 else 0)
	var tint := Color(.78,.75,.86) if far else Color.WHITE
	_bone(Rect2(135,610,162,201),Vector2(106,54),Vector2(43,175),shoulder,joint,.196,tint)
	_bone(Rect2(120,764,130,241),Vector2(58,21),Vector2(64,190),joint,wrist,.196,tint)


func _flask() -> void:
	_part(Rect2(1228,609,147,399),Vector2(72,197),grip,angle,Vector2(.16,.156))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"palm",&"grip",&"angle",&"sip",&"draw_flask",&"power",&"reach",&"hips",&"neck",&"lean",&"fall",&"run"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if not rear and draw_flask == 0:
		_flask()
	_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,238),hips,lean,Vector2(.229,.216))
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-4*forward.x,-31).rotated(lean)
	_part(head,head.size*.5,center,lean*.5-sip*.32,Vector2(.276,.276))
	if rear or draw_flask > 0:
		_flask()
	_arm(-1,false)
	var k := power*(1-draw_flask)
	if k > 0:
		draw_circle(palm,22*k,Color(PINK,.32))
		draw_circle(palm,12*k,PINK)
		draw_circle(palm,7*k,Color.WHITE)
		for i in 5:
			var pt := palm+Vector2.from_angle(i*TAU/5+clock*8)*k*(19+3*sin(clock*19+i))
			draw_line(pt,pt.lerp(palm,.35),Color.WHITE,1.7,true)
