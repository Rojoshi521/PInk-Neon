extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(25,5,294,274),Rect2(330,5,301,274),Rect2(636,5,259,274),
	Rect2(920,5,277,274),Rect2(1217,5,296,274)]
const BODY := [Rect2(41,289,274,291),Rect2(355,289,259,291),Rect2(660,289,217,291),
	Rect2(918,289,248,291),Rect2(1218,289,266,291)]
var calling := 0.0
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
	sheet = preload("res://art/billionaire/billionaire.png")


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
	calling = smoothstep(0,.48,t)*(1-smoothstep(.64,1,t)) if actor._move == "call" else 0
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
	hips = Vector2(3*side.x*gait*sin(stride),-HIP_HEIGHT+gait*(2+2*cos(stride*2))+aim*3+calling*3+fall*42)
	lean = forward.x*(run*.25+aim*.13-kick*.07+calling*.05)-fall*1.4
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.7*sin(clock*3.4)+fall*32)
	var dir := _project(forward)
	var shoulder := _shoulder(-1)
	hand = shoulder + Vector2(0,41-aim*30-run*9-calling*7) + dir*(9+aim*46+calling*20+gait*cos(stride)*16-kick*4)
	barrel = dir.rotated(-kick*.32*forward.x)*49 + Vector2(0,-18-kick*5)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*18-forward*10)+Vector2(0,11)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+aim*12+calling*18)
	var hip := hips + _project(side*s*11)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*14+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+aim*5+calling*18)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 323 if front else 565
	var width := 164 if front else 204
	var cx := 80 if front else 72
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,610,width,218),Vector2(cx,36),Vector2(cx,185),hip,knee,.21,tint)
	_bone(Rect2(x,775,width,141),Vector2(cx,20),Vector2(cx,118),knee,ankle,.21,tint)
	_part(Rect2(x,870,width,130),Vector2(cx,23),ankle,forward.x*lift*.39,Vector2(.21,.21),tint)


func _arm(s: float, far: bool) -> void:
	var shoulder := _shoulder(s)
	var wrist := hand
	if s > 0:
		wrist = shoulder+_project(side*7-forward*cos(stride)*gait*18)+Vector2(0,41-run*12)
		wrist = wrist.lerp(shoulder+_project(side*38+forward*66)+Vector2(0,-24),calling)
	var joint := shoulder.lerp(wrist,.5)+_project(side*s*9-forward*5)+Vector2(0,aim*12+calling*16)
	var tint := Color(.76,.73,.86) if far else Color.WHITE
	_bone(Rect2(46,607,163,207),Vector2(94,58),Vector2(68,166),shoulder,joint,.204,tint)
	_bone(Rect2(46,746,177,261),Vector2(68,27),Vector2(106,204),joint,wrist,.192,tint)
	if s > 0 and calling > 0:
		draw_set_transform(wrist*Vector2(mirror,1),-.28*mirror,Vector2.ONE*calling)
		draw_rect(Rect2(-16,-20,32,21),Color("1a101d"))
		draw_rect(Rect2(-13,-17,26,15),Color("ffcd4b"))
		draw_rect(Rect2(-13,-14,26,4),Color("613143"))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _pistol() -> void:
	var turn := lerp_angle(1.14,barrel.angle()+.35,aim)
	_part(Rect2(780,679,365,250),Vector2(78,174),hand,turn,Vector2(lerpf(.159,barrel.length()/294,aim),.158))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"calling",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"hand",&"barrel"]

func _draw_pose() -> void:
	var rear := view >= 3
	_part(Rect2(1141,605,384,400),Vector2(190,40),hips-_project(forward*12)+Vector2(0,-15),
		lean+run*.38+.038*sin(clock*4),Vector2(.19,.162))
	_leg(1,true)
	_leg(-1,false)
	if rear:
		_arm(-1,true)
		_pistol()
	else:
		_arm(1,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,250),hips,lean,Vector2(.235,.222))
	if rear:
		_arm(1,false)
	else:
		_arm(-1,false)
		_pistol()
	var head: Rect2 = HEAD[view]
	var center := neck + Vector2(-3*forward.x,-30).rotated(lean)
	_part(head,head.size*.5,center,lean*.5,Vector2(.27,.27))
