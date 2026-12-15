extends "res://scripts/elite_rig.gd"
const Drone = preload("res://scripts/effects/techie_drone.gd")
const HEAD := [Rect2(16,5,300,306),Rect2(324,5,314,306),Rect2(650,5,275,306),
	Rect2(928,5,299,306),Rect2(1246,5,270,306)]
const BODY := [Rect2(97,325,172,270),Rect2(433,325,175,270),Rect2(690,325,190,270),
	Rect2(947,325,211,270),Rect2(1277,325,180,270)]
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var run := 0.0
var fall := 0.0
var cast := 0.0
var toss := 0.0
var throw_hand := Vector2.ZERO
var held := false


func _init() -> void:
	sheet = preload("res://art/techie/techie.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	var gesture := smoothstep(0,.29,t)*(1-smoothstep(.57,actor.RECOVERY,t))
	toss = gesture if actor._move == "throw" else 0.0
	cast = gesture if actor._move == "aim" else 0.0
	held = actor._move == "throw" and t < actor.RELEASE
	var release := smoothstep(.29,.53,t)
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor._move == "" and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*10)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/lerpf(84,119,run),.8,3),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+fall*42)
	lean = forward.x*(run*.21+cast*.14+toss*(release*.55-.23))-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var raised := _shoulder(-1)+_project(-side*25+forward*lerpf(-28,78,release))
	raised.y -= 2+15*sin(PI*release)
	throw_hand = _rest(-1).lerp(raised,toss)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18)+Vector2(0,11)


func _rest(s: float) -> Vector2:
	return _shoulder(s)+_project(side*s*7+forward*(8-s*cos(stride)*gait*22))+Vector2(0,41-run*11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9)+(1-gait)*s*(5+cast*9+toss*12)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-19-lift*(7+run*9))+_project(side*s*15+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14)+side*s*3)
	knee.y -= lift*4
	var x := 532 if view == 0 else 777
	var cx := 77 if view == 0 else 68
	var width := 155 if view == 0 else 166
	var w := .203
	if view == 4:
		x = 1018
		cx = 62
		width = 99
		w = .28
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,635,width,181),Vector2(cx,27),Vector2(cx,155),hip,knee,w,tint)
	_bone(Rect2(x,768,width,164),Vector2(cx,22),Vector2(cx,144),knee,ankle,w,tint)
	_part(Rect2(x,892,width,114),Vector2(cx,20),ankle,forward.x*lift*.39,Vector2(w,.21),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := throw_hand*Vector2(mirror,1) if s < 0 else _rest(s)
	wrist = wrist.lerp(neck+_project(forward*50+side*s*12)+Vector2(0,22),cast)
	var joint := shoulder.lerp(wrist,.52)+_project(side*s*(7+toss*14)-forward*9)+Vector2(0,cast*19+toss*8)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	var x := 76 if s < 0 else 308
	var cx := 68 if s < 0 else 62
	var width := 144 if s < 0 else 124
	_bone(Rect2(x,630,width,234),Vector2(cx+13,60),Vector2(cx,215),shoulder,joint,.19,tint)
	_bone(Rect2(x,820,width,184),Vector2(cx,25),Vector2(cx+5,144),joint,wrist,.19,tint)


func _panel() -> void:
	var pos := neck+_project(forward*47+side*8)+Vector2(0,20+sin(clock*4)*2)
	draw_set_transform(pos*Vector2(mirror,1),-.14*mirror,Vector2(mirror,1)*(1+cast*.6))
	var outline := PackedVector2Array([Vector2(-15,-14),Vector2(23,-14),Vector2(15,14),Vector2(-23,14),Vector2(-15,-14)])
	draw_colored_polygon(outline,Color("103341df"))
	draw_polyline(outline,Drone.CYAN,2,true)
	for i in 5:
		var h := 9+6*sin(clock*7+i)
		draw_line(Vector2(i*5-12,7),Vector2(i*5-12+3,7-h),Drone.CYAN,2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"run",&"fall",&"cast",&"toss",&"throw_hand"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	_arm(1,true)
	if rear and fall == 0:
		_panel()
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,235),hips,lean,Vector2(.25,.231))
	_part(Rect2(1272,830,171,158),Vector2(85,30),hips-_project(side*22+forward*12),
		lean+.2*gait*cos(stride),Vector2(.215,.215))
	_arm(-1,false)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-4*forward.x,-28).rotated(lean)
	_part(head,head.size*.5,center,lean*.53,Vector2(.253,.253))
	if not rear and fall == 0:
		_panel()
	if held:
		Drone.icon(self,throw_hand,clock,.65)
