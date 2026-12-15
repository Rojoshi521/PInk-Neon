extends "res://scripts/elite_rig.gd"
const Bolt = preload("res://scripts/effects/neon_fist.gd")
const HEAD := [Rect2(55,2,250,243),Rect2(349,2,263,243),Rect2(649,2,252,243),
	Rect2(938,2,251,243),Rect2(1231,2,221,243)]
const BODY := [Rect2(48,255,268,392),Rect2(362,255,249,392),Rect2(668,255,200,392),
	Rect2(944,255,234,392),Rect2(1231,255,241,392)]
var power := 0.0
var detached := false
var recall := 0.0
var origin := Vector2.ZERO
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var aim := 0.0
var kick := 0.0
var fall := 0.0
var run := 0.0
var hand := Vector2.ZERO
var elbow := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/surge/surge.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	power = clampf(actor.charge/actor.WINDUP,0,1)
	recall = actor.recall
	detached = is_instance_valid(actor.rocket) or recall > 0
	origin = to_local(actor.return_from)
	var speed: float = actor.velocity.length()
	var active: bool = not actor.dead
	var moving: bool = active and speed > 1 and actor.anim_action in ["run","walk",actor.aim_walk_anim]
	gait = move_toward(gait,1 if moving else 0,dt*10)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*9)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/lerpf(84,119,run),.8,3),TAU)
	aim = move_toward(aim,1 if active and (actor.anim_action.begins_with("aim") or power > 0 or detached) else 0,dt*6)
	kick = move_toward(kick,0,dt*10)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+aim*3+fall*42)
	lean = forward.x*(run*.25+aim*.13-kick*.07-power*.15)-fall*1.4
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var dir := _project(forward)
	var shoulder := _shoulder(-1)
	elbow = shoulder+Vector2(0,25-aim*21)+dir*(5+aim*23+gait*cos(stride)*14-kick*8-power*12)
	hand = elbow+Vector2(0,34-aim*38)+dir*(5+aim*34+gait*cos(stride)*10)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18-forward*10)+Vector2(0,11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+aim*12)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*14+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+aim*5)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 392 if front else 665
	var width := 126 if front else 173
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,668,width,164),Vector2(65,22),Vector2(65,138),hip,knee,.245,tint)
	_bone(Rect2(x,780,width,155),Vector2(65,26),Vector2(65,122),knee,ankle,.245,tint)
	_part(Rect2(x,853,width,157),Vector2(65,48),ankle,forward.x*lift*.39,Vector2(.23,.216),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var tint := Color(.78,.74,.86) if far else Color.WHITE
	if s > 0:
		var joint := shoulder+Vector2(0,24)+_project(side*6-forward*cos(stride)*gait*14)
		var wrist := joint+Vector2(0,29-run*11)+_project(forward*(8+aim*19))
		_bone(Rect2(133,666,128,183),Vector2(68,43),Vector2(51,156),shoulder,joint,.24,tint)
		_bone(Rect2(132,813,105,198),Vector2(50,14),Vector2(46,151),joint,wrist,.24,tint)
		return
	_bone(Rect2(952,673,151,281),Vector2(70,54),Vector2(84,229),shoulder,elbow,.24,tint)
	if not detached:
		_bone(Bolt.ARM,Vector2(61,25),Vector2(70,267),elbow,hand,.24,tint)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"power",&"recall",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"hand",&"elbow"]

func _draw_pose() -> void:
	var rear := view >= 3
	_leg(1,true)
	_leg(-1,false)
	_arm(-1 if rear else 1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,168),hips,lean,Vector2(.25,.225))
	_arm(1 if rear else -1,false)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(2*forward.x,-21).rotated(lean)
	_part(head,head.size*.5,center,lean*.5,Vector2(.293,.296))
	var target := hand*Vector2(mirror,1)
	if power > 0:
		draw_circle(target,13+power*13,Color(.78,1,.03,.38))
		draw_arc(target,37-power*21,clock*7,clock*7+TAU*.82,35,Color("eaff57"),3,true)
	if recall > 0:
		var point := target.lerp(origin,recall)-Vector2(0,66*sin(recall*PI))
		draw_line(elbow*Vector2(mirror,1),point,Color(.8,1,.12,.6),3,true)
		Bolt.fist(self,point,(origin-target).angle())
