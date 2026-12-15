extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(40,12,266,264),Rect2(341,12,273,264),Rect2(637,12,270,264),
	Rect2(941,12,270,264),Rect2(1242,12,265,264)]
const BODY := [Rect2(66,323,301,342),Rect2(433,323,223,342),Rect2(708,323,295,342)]
const Wrench = preload("res://scripts/effects/wrench.gd")
var deploy := 0.0
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var run := 0.0
var fall := 0.0
var toss := 0.0
var hand := Vector2.ZERO
var held := false


func _init() -> void:
	sheet = preload("res://art/gearhead/gearhead.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	toss = smoothstep(0,.25,t)*(1-smoothstep(.46,.74,t)) if actor._move == "throw" else 0.0
	deploy = smoothstep(0,.55,t)*(1-smoothstep(.62,1,t)) if actor._move == "deploy" else 0.0
	held = not actor.dead and deploy == 0 and (actor._move != "throw" or t < actor.RELEASE)
	var release := smoothstep(.23,.42,t)
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor._move == "" and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and (actor.anim_action == "run") else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/105,.8,4),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(0,-HIP_HEIGHT+gait*(2+2*cos(stride*2))+fall*42+deploy*22)
	lean = forward.x*(.22+run*.12+deploy*.49+toss*(release*.62-.34))-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,2*sin(clock*3.4)+fall*32)
	var windup := _shoulder(-1)+_project(-side*29+forward*lerpf(-41,67,release))
	windup.y -= 19+22*sin(PI*release)
	var reach := _project(forward*64-side*12)+Vector2(0,-15)
	hand = _rest(-1).lerp(windup,toss).lerp(reach,deploy)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	if view == 2 and s < 0:
		return hips+Vector2(-9,-15).rotated(lean)
	return neck+_project(side*s*18)+Vector2(0,11)


func _rest(s: float) -> Vector2:
	return _shoulder(s)+_project(side*s*7+forward*(8-s*cos(stride)*gait*22))+Vector2(0,41-run*11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9)+(1-gait)*s*(5+deploy*9+toss*12)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-19-lift*(7+run*9))+_project(side*s*15+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 332 if front else 594
	var width := 154 if front else 217
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,755,width,105),Vector2(76,16),Vector2(76,90),hip,knee,.21,tint)
	_bone(Rect2(x,816,width,112),Vector2(76,16),Vector2(76,96),knee,ankle,.21,tint)
	_part(Rect2(x,892,width,105),Vector2(76,20),ankle,forward.x*lift*.39,Vector2(.205,.23),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand*Vector2(mirror,1) if s < 0 else _rest(s).lerp(_project(forward*58+side*15)+Vector2(0,-16),deploy)
	if s < 0 and held:
		_part(Wrench.REGION,Wrench.REGION.size*.5,wrist,1.05-toss*1.8,Vector2(.19,.19))
	var joint := shoulder.lerp(wrist,.5)+_project(side*s*8-forward*8)+Vector2(0,5)
	var tint := Color(.78,.75,.86) if far else Color.WHITE
	_bone(Rect2(70,695,170,180),Vector2(98,47),Vector2(52,170),shoulder,joint,.215,tint)
	_bone(Rect2(81,846,141,170),Vector2(42,19),Vector2(82,116),joint,wrist,.23,tint)


func _pack() -> void:
	var at := hips-_project(forward*33+side*7)+Vector2(0,-30+gait*sin(stride)*3)
	_part(Rect2(1080,292,330,375),Vector2(165,190),at,lean*.52,Vector2(.216,.239))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"deploy",&"hips",&"neck",&"lean",&"run",&"fall",&"toss",&"hand"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if not rear:
		_pack()
	if view != 0:
		_arm(1,true)
	var torso: Rect2 = BODY[0 if view < 2 else (1 if view == 2 else 2)]
	_part(torso,Vector2(torso.size.x*.5,176),hips,lean,Vector2(.24,.232))
	if view == 0:
		_arm(1,false)
	_arm(-1,false)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(11*forward.x,-24+4*forward.y).rotated(lean*.4)
	_part(head,head.size*.5,center,lean*.44,Vector2(.269,.269))
	if rear:
		_pack()
