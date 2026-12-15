extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(31,34,290,223),Rect2(340,34,277,219),Rect2(643,35,302,222),
	Rect2(964,36,259,222),Rect2(1241,37,279,222)]
const BODY := [Rect2(32,318,270,346),Rect2(327,318,253,348),Rect2(636,319,273,349),
	Rect2(946,319,257,351),Rect2(1253,314,256,356)]
var center := Vector2.ZERO
var tilt := 0.0
var bite := 0.0
var ready_bite := 0.0
var swipe := 0.0
var lift := 0.0
var fall := 0.0


func _init() -> void:
	sheet = preload("res://art/ferret/ferret.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*12)
	stride = fmod(stride+speed*dt*.075,TAU)
	ready_bite = 0
	bite = 0
	lift = 0
	swipe = 0
	if actor.action=="bite":
		ready_bite = smoothstep(0,.38,t)*(1-smoothstep(.46,actor.WINDUP,t))
		bite = smoothstep(.43,actor.WINDUP,t)*(1-smoothstep(.67,.96,t))
	elif actor.action=="swipe":
		lift = smoothstep(0,.14,t)*(1-smoothstep(.16,.32,t))
		swipe = smoothstep(.12,actor.CONTACT,t)*(1-smoothstep(.29,.53,t))
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	var bob := 1.7*sin(clock*4)-6*gait*absf(sin(stride))+fall*29+ready_bite*10+bite*8
	center = Vector2(0,-47+bob)+_project(forward*(bite*16+swipe*10-ready_bite*7))
	tilt = forward.x*(.48*gait+.82*bite+.18*swipe-.19*ready_bite)+fall
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(end: float, s: float) -> void:
	var front := view==0 or view==4
	var rect := Rect2(550,720,119,262) if front else (Rect2(337,725,152,255) if end>0 else Rect2(43,723,207,257))
	var phase := stride+PI if end*s<0 else stride
	var joint := center+_project(forward*end*14+side*s*11)+Vector2(0,11)
	var paw := _project(forward*(end*18+gait*cos(phase)*15+bite*end*13)+side*s*14)
	paw.y -= maxf(0,sin(phase))*gait*12+4
	var active := end>0 and s<0
	if active:
		paw += _project(forward*62*swipe+side*swipe*14)
		paw.y -= 54*lift+37*swipe
	var tint := Color(.71,.66,.8) if s>0 else Color.WHITE
	_bone(rect,Vector2(rect.size.x*.45,38),Vector2(rect.size.x*.55,rect.size.y-19),joint,paw,.162,tint)
	if active and swipe>.55:
		for i in 3:
			var angle := _project(forward*Vector2(mirror,1)).angle()
			draw_arc(paw*Vector2(mirror,1),10+i*5,angle-.9,angle+.9,18,Color(1,.36,.68,swipe),3,true)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"tilt",&"bite",&"ready_bite",&"swipe",&"lift",&"fall"]

func _draw_pose() -> void:
	var tail := center-_project(forward*16)+Vector2(0,19)
	_part(Rect2(730,737,539,241),Vector2(40,121),tail,.15*sin(clock*5)+gait*.25*cos(stride)-.48*ready_bite,Vector2(-.157,.164))
	_leg(-1,1)
	_leg(1,1)
	var body: Rect2 = BODY[view]
	_part(body,body.size*.5,center,tilt,Vector2(.221,.204))
	_leg(-1,-1)
	_leg(1,-1)
	var head: Rect2 = HEAD[view]
	var at := center+Vector2(0,-39).rotated(tilt)+_project(forward*(11+bite*14))
	if ready_bite>0 and view<=2:
		_part(Rect2(1319,804,166,108),Vector2(24,41),at+Vector2(6*forward.x,11),.24,Vector2(.19,.17))
	_part(head,head.size*.5,at,tilt*.41-ready_bite*.34*forward.x,Vector2(.248,.249))
	if ready_bite>0:
		draw_arc(at*Vector2(mirror,1),38,clock*8,clock*8+4,28,Color(1,.14,.58,ready_bite),3,true)
