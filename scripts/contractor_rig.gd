extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(15,6,288,267),Rect2(321,6,300,268),Rect2(635,6,249,270),
	Rect2(930,6,248,273),Rect2(1238,6,275,279)]
const BODY := [Rect2(15,289,285,350),Rect2(316,286,293,352),Rect2(636,283,225,356),
	Rect2(925,286,247,357),Rect2(1219,290,300,352)]
var deploy := 0.0
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var aim := 0.0
var kick := 0.0
var fall := 0.0
var run := 0.0
var hand := Vector2.ZERO
var barrel := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/contractor/contractor.png")


func prepare_shot(actor: Node) -> void:
	aim = 1
	pose(actor,0)
	kick = 1


func shot_origin() -> Vector2:
	return (hand+barrel)*Vector2(mirror,1)


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor._move_t
	deploy = smoothstep(0,.48,t)*(1-smoothstep(.64,1,t)) if actor._move == "deploy" else 0
	var speed: float = actor.velocity.length()
	var active: bool = not actor.dead and actor._move == ""
	var moving: bool = active and speed > 1 and actor.anim_action in ["run","walk",actor.aim_walk_anim]
	gait = move_toward(gait,1 if moving else 0,dt*10)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/lerpf(84,119,run),.8,3),TAU)
	aim = move_toward(aim,1 if active and actor.anim_action.begins_with("aim") else 0,dt*6)
	kick = move_toward(kick,0,dt*10)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+aim*3+deploy*22+fall*42)
	lean = forward.x*(run*.25+aim*.13-kick*.07+deploy*.48)-fall*1.4
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var dir := _project(forward)
	var shoulder := _shoulder(-1)
	hand = shoulder + Vector2(0,41-aim*34-run*9-deploy*7) + dir*(9+aim*25+deploy*20+gait*cos(stride)*16-kick*4)
	barrel = dir.rotated(-kick*.10*forward.x)*99 + Vector2(0,-8-kick*4)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18-forward*10)+Vector2(0,11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+aim*12+deploy*18)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*14+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+aim*5+deploy*18)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 218 if front else 397
	var width := 124 if front else 176
	var cx := 62
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,681,width,144),Vector2(cx,22),Vector2(cx,125),hip,knee,.26,tint)
	_bone(Rect2(x,776,width,143),Vector2(cx,29),Vector2(cx,121),knee,ankle,.26,tint)
	_part(Rect2(x,861,width,131),Vector2(cx,36),ankle,forward.x*lift*.39,Vector2(.24,.215),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	if s > 0:
		var rest := shoulder+_project(side*6-forward*cos(stride)*gait*18)+Vector2(0,41-run*12)
		wrist = rest.lerp(hand+_project(forward)*31,aim)
		wrist = wrist.lerp(shoulder+Vector2(0,55)+_project(forward*38),deploy)
	var joint := shoulder.lerp(wrist,.5)+_project(side*s*8-forward*(aim*10+run*10))+Vector2(0,aim*21)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	_bone(Rect2(18,805,124,145),Vector2(64,18),Vector2(54,105),joint,shoulder,.245,tint)
	_bone(Rect2(39,700,128,153),Vector2(80,39),Vector2(42,123),wrist,joint,.204,tint)


func _rifle() -> void:
	var turn := lerp_angle(.79,barrel.angle(),aim)
	var length_px := lerpf(65,barrel.length(),aim)
	_part(Rect2(580,741,600,185),Vector2(162,70),hand,turn,Vector2(length_px/428,.188))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"deploy",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"hand",&"barrel"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if rear:
		_arm(-1,true)
		_rifle()
	else:
		_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,179),hips,lean,Vector2(.235,.237))
	if rear:
		_arm(1,false)
	else:
		_arm(-1,false)
		_rifle()
	var head: Rect2 = HEAD[view]
	var center := neck + Vector2(2*forward.x,-15).rotated(lean)
	_part(head,head.size*.5,center,lean*.5,Vector2(.293,.298))
