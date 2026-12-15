extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(10,5,312,270),Rect2(326,5,300,270),Rect2(629,5,290,270),
	Rect2(924,5,294,270),Rect2(1225,5,306,270)]
const BODY := [Rect2(75,301,208,256),Rect2(390,301,207,256),Rect2(692,301,174,256),
	Rect2(965,301,208,256),Rect2(1258,301,215,256)]
var encore := 0.0
var sing := 0.0
var mic := Vector2.ZERO
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var aim := 0.0
var fall := 0.0
var run := 0.0
var hand := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/celebrity/celebrity.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	var gesture := smoothstep(0,.31,t)*(1-smoothstep(.56,.87,t))
	encore = gesture if actor._move == "encore" else 0
	sing = gesture if actor._move == "aim" else 0
	var speed: float = actor.velocity.length()
	var active: bool = not actor.dead and actor._move == ""
	var moving: bool = active and speed > 1 and actor.anim_action in ["run","walk",actor.aim_walk_anim]
	gait = move_toward(gait,1 if moving else 0,dt*10)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/lerpf(84,119,run),.8,3),TAU)
	aim = sing+encore
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+sing*6-encore*4+fall*42)
	lean = forward.x*(run*.22+sing*.16-encore*.18)-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var rest := _shoulder(-1)+Vector2(0,39-run*9)+_project(forward*(12+gait*cos(stride)*16)-side*9)
	var mouth := neck+Vector2(0,-6)+_project(forward*40-side*8)
	var handle := Vector2(9+5*forward.x,-31).rotated(-encore*.38)
	hand = rest.lerp(mouth-handle,aim)
	mic = (hand+handle)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18-forward*5)+Vector2(0,11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+aim*12+encore*10)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*14+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+aim*3+encore*10)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 357 if front else 658
	var width := 200 if front else 221
	var cx := 101 if front else 94
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,590,width,220),Vector2(cx,38),Vector2(cx,189),hip,knee,.182,tint)
	_bone(Rect2(x,752,width,182),Vector2(cx,27),Vector2(cx,151),knee,ankle,.182,tint)
	_part(Rect2(x,875,width,137),Vector2(cx,28),ankle,forward.x*lift*.39,Vector2(.19,.195),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	if s > 0:
		var rest := shoulder+_project(side*7-forward*cos(stride)*gait*18)+Vector2(0,41-run*12)
		wrist = rest.lerp(shoulder+_project(side*43+forward*32)+Vector2(0,-54),encore)
	var joint := shoulder.lerp(wrist,.48)+_project(side*s*12-forward*7)+Vector2(0,aim*18)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	_bone(Rect2(48,591,210,201),Vector2(148,49),Vector2(128,168),shoulder,joint,.21,tint)
	_bone(Rect2(143,755,107,200),Vector2(33,4),Vector2(58,151),joint,wrist,.215,tint)


func _microphone() -> void:
	var tip := mic*Vector2(mirror,1)
	_part(Rect2(968,619,143,352),Vector2(70,277),hand,(tip-hand).angle()+PI/2,Vector2(.155,.155))
	if aim > 0:
		draw_circle(mic,12+4*sin(clock*18),Color(1,.15,.55,.36*aim))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"encore",&"sing",&"mic",&"hips",&"neck",&"lean",&"aim",&"fall",&"run",&"hand"]

func _draw_pose() -> void:
	var rear := view >= 3
	_part(Rect2(1186,590,280,433),Vector2(197,42),neck-_project(forward*18+side*14)+Vector2(0,9),
		lean+run*.45+.15*sin(clock*5),Vector2(.18,.196))
	_leg(1,true)
	_leg(-1,false)
	if rear:
		_arm(-1,true)
		_microphone()
	else:
		_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,220),hips,lean,Vector2(.243,.246))
	_arm(1 if rear else -1,false)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-2*forward.x,-29).rotated(lean)
	_part(head,head.size*.5,center,lean*.55-encore*.13,Vector2(.266,.266))
	if not rear:
		_microphone()
