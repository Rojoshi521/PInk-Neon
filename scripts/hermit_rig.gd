extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(46,5,284,264),Rect2(350,5,280,264),Rect2(642,5,282,264),
	Rect2(940,5,282,264),Rect2(1231,5,286,264)]
const BODY := [Rect2(56,294,350,406),Rect2(450,294,234,406),Rect2(740,294,340,406)]
var rage := 0.0
var dash := 0.0
var strike := 0.0
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var run := 0.0
var fall := 0.0
var toss := 0.0
var throw_hand := Vector2.ZERO
var held := false


func _init() -> void:
	sheet = preload("res://art/hermit/hermit.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	var gesture := smoothstep(0,.29,t)*(1-smoothstep(.57,actor.RECOVERY,t))
	toss = gesture if actor._move == "throw" else 0.0
	dash = 1 if actor._move == "charge" else 0
	strike = 1-smoothstep(0,.47,t) if actor._move == "recover" else 0.0
	rage = smoothstep(0,.45,t) if actor._move == "rage" else dash+strike
	self_modulate = Color.WHITE.lerp(Color(1.65,.47,.38),rage)
	held = actor._move == "throw" and t < actor.RELEASE
	var release := smoothstep(.29,.55,t)
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and actor._move in ["","charge"] and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and (actor.anim_action == "run" or dash > 0) else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/105,.8,4),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(2*rage*sin(clock*55),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+fall*42+rage*6)
	lean = forward.x*(.27+run*.14+dash*.15+strike*.25+toss*(release*.56-.31))-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,2*sin(clock*3.4)+fall*32)
	var windup := _shoulder(-1)+_project(-side*29+forward*lerpf(-41,67,release))
	windup.y -= 19+22*sin(PI*release)
	throw_hand = _rest(-1).lerp(windup,toss)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18)+Vector2(0,11)


func _rest(s: float) -> Vector2:
	return _shoulder(s)+_project(side*s*7+forward*(8-s*cos(stride)*gait*22))+Vector2(0,41-run*11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9)+(1-gait)*s*(5+rage*9+toss*12)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-19-lift*(7+run*9))+_project(side*s*15+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 396 if front else 676
	var width := 142 if front else 202
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,734,width,123),Vector2(71,24),Vector2(71,104),hip,knee,.22,tint)
	_bone(Rect2(x,819,width,116),Vector2(71,19),Vector2(71,94),knee,ankle,.215,tint)
	_part(Rect2(x,882,width,134),Vector2(71,31),ankle,forward.x*lift*.39,Vector2(.21,.2),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := throw_hand*Vector2(mirror,1)
	if s > 0:
		var planted := _project(side*39+forward*(58+gait*sin(stride)*13))
		planted.y = clampf(planted.y,-10,6) - 70-gait*maxf(0,cos(stride))*12
		wrist = planted.lerp(shoulder+_project(forward*51+side*25)+Vector2(0,-26+strike*56),rage)
		wrist = wrist.lerp(shoulder+Vector2(0,37),fall)
		var swing := 0.0
		if strike > 0:
			swing = lerpf(2.38,-.9,smoothstep(0,.26,1-strike))*strike
		else:
			swing = rage*2.38
		var tip := wrist+Vector2(-sin(swing)*maxf(.27,forward.x),cos(swing))*70
		tip.y -= sin(swing)*forward.y*33
		tip = tip.lerp(wrist+Vector2(65,8),fall)
		_bone(Rect2(1014,715,128,304),Vector2(69,35),Vector2(44,294),wrist,tip,.23,Color.WHITE)
	var joint := shoulder.lerp(wrist,.52)+_project(side*s*9-forward*8)+Vector2(0,12 if s > 0 else 3)
	var tint := Color(.78,.75,.86) if far else Color.WHITE
	_bone(Rect2(101,723,142,172),Vector2(80,46),Vector2(58,144),shoulder,joint,.22,tint)
	_bone(Rect2(109,847,131,170),Vector2(50,20),Vector2(76,116),joint,wrist,.22,tint)


func _pack() -> void:
	var at := hips-_project(forward*33+side*7)+Vector2(0,-30+gait*sin(stride)*3)
	_part(Rect2(1120,296,351,380),Vector2(175,190),at,lean*.52,Vector2(.216,.239))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"rage",&"dash",&"strike",&"hips",&"neck",&"lean",&"run",&"fall",&"toss",&"throw_hand"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if not rear:
		_pack()
	if view != 0:
		_arm(1,true)
	var torso: Rect2 = BODY[0 if view < 2 else (1 if view == 2 else 2)]
	_part(torso,Vector2(torso.size.x*.5,220),hips,lean,Vector2(.239,.231))
	if view == 0:
		_arm(1,false)
	_arm(-1,false)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(11*forward.x,-24+4*forward.y).rotated(lean*.4)
	_part(head,head.size*.5,center,lean*.44,Vector2(.269,.269))
	if rear:
		_pack()
	if held:
		draw_set_transform(throw_hand,0,Vector2.ONE)
		draw_texture_rect_region(sheet,Rect2(-9,-28,18,36),preload("res://scripts/effects/poison_grenade.gd").VIAL)
