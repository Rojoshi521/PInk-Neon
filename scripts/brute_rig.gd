extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(54,23,245,238),Rect2(345,23,255,238),Rect2(638,23,266,238),
	Rect2(946,23,249,238),Rect2(1247,23,247,238)]
const BODY := [Rect2(8,288,329,319),Rect2(344,288,298,319),Rect2(651,288,257,319),
	Rect2(922,288,285,319),Rect2(1221,288,306,319)]
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var run := 0.0
var fall := 0.0
var lead := 1.0
var pull := 0.0
var jab := 0.0
var boosted := false


func _init() -> void:
	sheet = preload("res://art/brute/brute.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	lead = actor.lead
	var t: float = actor.swing
	pull = smoothstep(0,.22,t)*(1-smoothstep(.22,.36,t))
	jab = smoothstep(.22,actor.CONTACT,t)*(1-smoothstep(.43,.7,t))
	boosted = actor.frenzy > 0
	var speed: float = actor.velocity.length()
	var moving: bool = not actor.dead and t == 0 and speed > 1
	gait = move_toward(gait,1 if moving else 0,dt*12)
	run = move_toward(run,1 if moving and actor.anim_action == "run" else 0,dt*10)
	if moving:
		stride = fmod(stride+dt*TAU*clampf(speed/112,.8,3),TAU)
	fall = minf(1,fall+dt*2.6) if actor.dead else 0
	hips = Vector2(0,-HIP_HEIGHT+gait*(2+2*cos(stride*2))+pull*6+fall*42)
	lean = forward.x*(run*.24+.06-pull*.23+jab*.37)-fall*1.4
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,2*sin(clock*3.6)+fall*32)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.0)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(16+run*9) + (1-gait)*s*(4+jab*12)
	var hip := hips + _project(side*s*16)
	var ankle := Vector2(0,-21-lift*(7+run*9))+_project(side*s*21+forward*step)
	var knee := hip.lerp(ankle,.53)+_project(forward*(4+lift*14+jab*5)+side*s*3)
	knee.y -= lift*4
	var front := view == 0 or view == 4
	var x := 643 if front else 930
	var width := 192 if front else 220
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	_bone(Rect2(x,642,width,161),Vector2(98,22),Vector2(98,138),hip,knee,.219,tint)
	_bone(Rect2(x,730,width,183),Vector2(98,47),Vector2(98,153),knee,ankle,.22,tint)
	_part(Rect2(x,852,width,149),Vector2(98,42),ankle,forward.x*lift*.39,Vector2(.219,.203),tint)


func _arm(s: float, far: bool) -> void:
	var active := lead == s
	var reach := jab if active else 0.0
	var wind := pull if active else 0.0
	var shoulder := neck+_project(side*s*31-forward*12)+Vector2(0,12)
	var elbow := shoulder+_project(side*s*9+forward*(-5-19*wind+45*reach-s*gait*cos(stride)*13))
	elbow.y += 28-26*reach-10*wind
	var fist := elbow+_project(forward*(15+27*reach+run*8)+side*s*(3-23*reach))
	fist.y += 25-30*reach-48*wind-run*21-(0 if active else 32*(pull+jab))
	var tint := Color(.77,.7,.81) if far else Color.WHITE
	_bone(Rect2(57,647,222,329),Vector2(123,85),Vector2(94,267),shoulder,elbow,.2,tint)
	if boosted:
		var at := fist*Vector2(mirror,1)
		draw_circle(at,26+3*sin(clock*16),Color(1,.09,.32,.36))
		draw_arc(at,24,clock*9,clock*9+4,22,Color("ffb632"),3,true)
		tint *= Color(1.42,.91,.8)
	_bone(Rect2(340,644,238,354),Vector2(104,46),Vector2(130,286),elbow,fist,.195,tint)
	if reach > .45 and view <= 1:
		_part(Rect2(1222,707,241,217),Vector2(120,108),fist,0,Vector2(.2,.2),tint)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"run",&"fall",&"pull",&"jab"]

func _draw_pose() -> void:
	if boosted:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.45))
		for i in 3:
			var angle := clock*4+i*TAU/3
			draw_arc(Vector2.ZERO,59,angle,angle+1.62,22,Color("ff713b"),5,true)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	_leg(1,true)
	_leg(-1,false)
	var near := lead if view == 0 or view == 4 else -1.0
	_arm(-near,true)
	var torso: Rect2 = BODY[view]
	_part(torso,Vector2(torso.size.x*.5,245),hips,lean,Vector2(.275,.243))
	_arm(near,false)
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,neck+Vector2(7*forward.x,-23),lean*.4,Vector2(.295,.292))
