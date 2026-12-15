extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(42,3,284,305),Rect2(348,3,284,305),Rect2(647,3,255,305),
	Rect2(932,3,270,305),Rect2(1229,3,271,305)]
const BODY := [Rect2(40,322,280,341),Rect2(350,322,247,341),Rect2(655,322,215,341),
	Rect2(930,320,240,343),Rect2(1231,320,269,343)]
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var run := 0.0
var fall := 0.0
var lead := 1.0
var swipe := 0.0
var wind := 0.0
var venom := 0.0
var rush := 0.0


func _init() -> void:
	sheet = preload("res://art/wretch/wretch.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	lead = actor.lead
	var t: float = actor.elapsed
	swipe = smoothstep(.16,actor.CONTACT,t)*(1-smoothstep(.36,.62,t)) if actor.action=="swipe" else 0.0
	wind = smoothstep(0,.16,t)*(1-smoothstep(.16,.29,t)) if actor.action=="swipe" else 0.0
	rush = 1.0 if actor.action=="dash" else (1-smoothstep(0,.25,t) if actor.action=="recover" else 0.0)
	venom = smoothstep(0,actor.WINDUP,t) if actor.action=="windup" else rush
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor.action=="" and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and actor.anim_action=="run" else 0,dt*10)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/112,.8,3),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(0,-HIP_HEIGHT+7+gait*(2+3*cos(stride*2))+venom*12+fall*34)
	lean = forward.x*(.57+run*.18-wind*.35+swipe*.22+rush*.43)-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,2*sin(clock*4)+fall*25)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(19+run*9) + (1-gait)*s*(13+swipe*9+rush*16)
	var hip := hips + _project(side*s*16)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*21+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+swipe*5)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 960 if front else 1255
	var width := 162 if front else 182
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,674,width,146),Vector2(78,23),Vector2(78,126),hip,knee,.23,tint)
	_bone(Rect2(x,774,width,155),Vector2(78,25),Vector2(78,130),knee,ankle,.217,tint)
	_part(Rect2(x,873,width,137),Vector2(78,39),ankle,forward.x*lift*.39,Vector2(.23,.21),tint)


func _arm(s: float, far: bool) -> void:
	var reach := maxf(rush,swipe if lead==s else 0.0)
	var lift := wind if lead==s else 0.0
	var shoulder := neck+_project(side*s*21-forward*12)+Vector2(0,13)
	var elbow := shoulder+_project(side*s*10+forward*(25*reach-17*lift-7-s*gait*cos(stride)*12))
	elbow.y += 32-28*reach-18*lift
	var wrist := elbow+_project(forward*(22+19*reach-s*gait*cos(stride)*11)+side*s*(4-24*reach))
	wrist.y += 26-35*reach-56*lift-venom*10-run*9
	# Plant the long fingertips on the projected floor during the crouch.
	var floor_y := _project(side*s*30+forward*25).y
	var excess := maxf(0,wrist.y+37-floor_y)
	wrist.y -= excess
	elbow.y -= excess*.45
	wrist.x += excess*.46*forward.x
	var tint := Color(.74,.67,.79) if far else Color.WHITE
	_bone(Rect2(87,681,143,330),Vector2(73,64),Vector2(50,284),shoulder,elbow,.183,tint)
	_bone(Rect2(365,705,108,286),Vector2(62,25),Vector2(45,257),elbow,wrist,.176,tint)
	var turn := forward.x*(-1.32*reach+.62*lift-.18)
	var at := (wrist+Vector2(0,22).rotated(turn))*Vector2(mirror,1)
	if venom > 0:
		draw_circle(at,20+venom*10,Color(.67,1,.05,.42*venom))
		tint = tint.lerp(Color(1.2,1.65,.45),venom)
	_part(Rect2(568,697,284,315),Vector2(145,39),wrist,turn,Vector2(.152,.147),tint)
	if lead==s and swipe>.56:
		for i in 3:
			draw_arc(at,17+i*6,-1.3 if mirror>0 else 1.84,1.3 if mirror>0 else 4.44,16,Color(1,.62,.79,swipe),3,true)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"run",&"fall",&"swipe",&"wind",&"venom",&"rush"]

func _draw_pose() -> void:
	_leg(1,true)
	_leg(-1,false)
	var near := lead if view==0 or view==4 else -1.0
	_arm(-near,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,203),hips,lean,Vector2(.245,.226))
	_arm(near,false)
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,neck+Vector2(17*forward.x,-15),lean*.25,Vector2(.266,.256))
