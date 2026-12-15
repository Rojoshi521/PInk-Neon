extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(50,12,255,251),Rect2(355,12,244,251),Rect2(640,12,250,251),
	Rect2(944,12,239,251),Rect2(1228,12,260,251)]
const BODY := [Rect2(41,289,278,297),Rect2(350,289,248,297),Rect2(654,289,220,297),
	Rect2(936,289,225,297),Rect2(1218,289,270,297)]
const PINK := Color("ff2889")
const INK := Color("120d1b")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var aim := 0.0
var kick := 0.0
var fall := 0.0
var run := 0.0
var hand := Vector2.ZERO
var barrel := Vector2.ZERO
var throw_hand := Vector2.ZERO
var throwing := false
var held := false
var throw_arc := 0.0


func _init() -> void:
	sheet = preload("res://art/hacker/hacker.png")


func prepare_shot(actor: Node) -> void:
	aim = 1
	pose(actor,0)
	kick = 1


func shot_origin() -> Vector2:
	return (hand+barrel)*Vector2(mirror,1)


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	throwing = actor._move == "throw"
	held = throwing and actor._move_t < actor.RELEASE
	var t: float = actor._move_t
	var windup := smoothstep(0,.32,t) if throwing else 0.0
	var release := smoothstep(.32,.55,t) if throwing else 0.0
	var recover := smoothstep(.56,actor.RECOVERY,t) if throwing else 0.0
	throw_arc = windup*(1-recover)
	var speed: float = actor.velocity.length()
	var active: bool = not actor.dead and not throwing
	var moving: bool = active and speed > 1 and actor.anim_action in ["run","walk",actor.aim_walk_anim]
	gait = move_toward(gait,1 if moving else 0,dt*10)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/lerpf(84,119,run),.8,3),TAU)
	aim = move_toward(aim,1 if active and actor.anim_action.begins_with("aim") else 0,dt*6)
	kick = move_toward(kick,0,dt*10)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+aim*3+fall*42)
	lean = forward.x*(run*.25+aim*.13-kick*.07+throw_arc*(release*.6-.28))-fall*1.4
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var dir := _project(forward)
	var shoulder := _shoulder(-1)
	hand = shoulder + Vector2(0,41-aim*34-run*9) + dir*(9+aim*25+gait*cos(stride)*16-kick*4)
	barrel = dir.rotated(-kick*.10*forward.x)*64 + Vector2(0,-8-kick*4)
	var pitch := lerpf(-2.62,1.86,release)
	var arm := _shoulder(1) + _project(side*10) + Vector2(0,41)
	var raised := _shoulder(1)+_project(side*21+forward*sin(pitch)*58)+Vector2(0,cos(pitch)*55)
	# Sweep over her shoulder, then extend into the locked throw direction.
	raised.y -= 80*sin(release*PI)
	throw_hand = arm.lerp(raised,throw_arc)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18)+Vector2(0,11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+aim*12+throw_arc*14)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*14+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+aim*5)+side*s*3)
	knee.y -= lift*4
	var x := 1033
	var width := 165
	var cx := 73
	if view == 0:
		x = 491 if s < 0 else 590
		width = 99
		cx = 56 if s < 0 else 35
	elif view == 4:
		x = 1256 if s > 0 else 1370
		width = 114
		cx = 65 if s > 0 else 48
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	var w := .204 if width > 120 else .258
	_bone(Rect2(x,613,width,210),Vector2(cx,37),Vector2(cx,183),hip,knee,w,tint)
	_bone(Rect2(x,770,width,164),Vector2(cx,26),Vector2(cx,144),knee,ankle,w,tint)
	_part(Rect2(x,893,width,124),Vector2(cx,21),ankle,forward.x*lift*.39,Vector2(w,.225),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	var dir := _project(forward)
	var joint := shoulder.lerp(hand,.54) + _project(-side*8-forward*(aim*10+run*11))+Vector2(0,aim*16)
	if s > 0:
		var rest := shoulder+_project(side*6-forward*cos(stride)*gait*18)+Vector2(0,41-run*12)
		wrist = rest.lerp(hand+dir*32,aim)
		if throwing:
			wrist = throw_hand*Vector2(mirror,1)
		joint = shoulder.lerp(wrist,.48)+_project(side*(6+throw_arc*15))+Vector2(0,aim*15+throw_arc*4)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	var x := 62 if s < 0 else 271
	var cx := 77 if s < 0 else 69
	var width := 156 if s < 0 else 131
	_bone(Rect2(x,616,width,228),Vector2(cx+8,64),Vector2(cx,190),shoulder,joint,.193,tint)
	_bone(Rect2(x,786,width,232),Vector2(cx,20),Vector2(cx,178),joint,wrist,.184,tint)
	if s > 0 and held:
		preload("res://scripts/effects/hack_grenade.gd").icon(self,wrist*Vector2(mirror,1))


func _lmg() -> void:
	var base := hand+Vector2(0,-8)
	var axis := hand+barrel-base
	var turn := lerp_angle(.78,axis.angle(),aim)
	var length_px := lerpf(49,axis.length(),aim)
	draw_set_transform(base*Vector2(mirror,1),turn*mirror,Vector2(mirror,1))
	draw_rect(Rect2(-24,-7,length_px+24,14),INK)
	draw_rect(Rect2(-23,-4,length_px+21,8),Color("704458"))
	draw_rect(Rect2(-11,-12,length_px*.69+12,22),INK)
	draw_rect(Rect2(-8,-9,length_px*.69+6,16),Color("453041"))
	draw_rect(Rect2(7,3,19,18),INK)
	draw_rect(Rect2(10,7,13,11),Color("756073"))
	draw_rect(Rect2(-7,-7,length_px*.52,3),PINK)
	for i in 3:
		draw_rect(Rect2(2+i*6,-1,3,5),Color("ffe59a"))
	draw_rect(Rect2(length_px-9,-8,9,16),INK)
	draw_rect(Rect2(length_px-7,-6,4,12),PINK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"hand",&"barrel",&"throw_hand",&"throw_arc"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if rear:
		_arm(-1,true)
		_lmg()
	else:
		_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,261),hips,lean,Vector2(.235,.213))
	if rear:
		_arm(1,false)
	else:
		_arm(-1,false)
		_lmg()
	var head: Rect2 = HEAD[view]
	var center := neck + Vector2(-3*forward.x,-28).rotated(lean)
	_part(head,head.size*.5,center,lean*.5,Vector2(.287,.287))
