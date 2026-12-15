extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(32,4,282,310),Rect2(330,4,305,310),Rect2(638,4,296,310),
	Rect2(938,4,282,310),Rect2(1240,4,256,310)]
const BODY := [Rect2(75,325,225,260),Rect2(384,325,224,260),Rect2(686,325,178,260),
	Rect2(960,325,201,260),Rect2(1256,325,211,260)]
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
	sheet = preload("res://art/mercenary/mercenary.png")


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
	barrel = dir.rotated(-kick*.10*forward.x)*71 + Vector2(0,-8-kick*4)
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
	var x := 250 if front else 472
	var width := 164 if front else 190
	var cx := 94 if front else 76
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,605,width,217),Vector2(cx,32),Vector2(cx,182),hip,knee,.215,tint)
	_bone(Rect2(x,745,width,179),Vector2(cx,42),Vector2(cx,151),knee,ankle,.213,tint)
	_part(Rect2(x,854,width,152),Vector2(cx,42),ankle,forward.x*lift*.39,Vector2(.215,.205),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	if s > 0:
		var rest := shoulder+_project(side*6-forward*cos(stride)*gait*18)+Vector2(0,41-run*12)
		wrist = rest.lerp(hand+_project(forward)*31,aim)
		wrist = wrist.lerp(shoulder+Vector2(0,55)+_project(forward*38),deploy)
	var joint := shoulder.lerp(wrist,.5)+_project(side*s*8-forward*(aim*10+run*10))+Vector2(0,aim*21)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	_bone(Rect2(38,609,145,174),Vector2(87,49),Vector2(54,148),shoulder,joint,.245,tint)
	_bone(Rect2(38,731,145,266),Vector2(54,26),Vector2(77,214),joint,wrist,.204,tint)


func _shotgun() -> void:
	var turn := lerp_angle(.79,barrel.angle(),aim)
	var length_px := lerpf(47,barrel.length(),aim)
	_part(Rect2(665,688,451,221),Vector2(157,67),hand,turn,Vector2(length_px/289,.20))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"deploy",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"hand",&"barrel"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	if rear:
		_arm(-1,true)
		_shotgun()
	else:
		_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,229),hips,lean,Vector2(.235,.237))
	if rear:
		_arm(1,false)
	else:
		_arm(-1,false)
		_shotgun()
	var head: Rect2 = HEAD[view]
	var center := neck + Vector2(-3*forward.x,-30).rotated(lean)
	_part(head,head.size*.5,center,lean*.5,Vector2(.252,.252))
