extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(21,22,314,274),Rect2(359,18,323,272),Rect2(688,17,274,277),
	Rect2(962,22,285,277),Rect2(1252,23,280,276)]
const BODY := [Rect2(49,341,282,280),Rect2(359,341,267,280),Rect2(664,341,258,280),
	Rect2(951,341,263,280),Rect2(1252,341,262,280)]
var center := Vector2.ZERO
var tilt := 0.0
var spit := 0.0
var charge := 0.0
var swipe := 0.0
var lift := 0.0
var fall := 0.0
var mouth := Vector2.ZERO
var head_at := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/cat/cat.png")


func release_x(actor: Node) -> float:
	_orient(actor)
	return 52*forward.x*mirror


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*12)
	stride = fmod(stride+speed*dt*.075,TAU)
	charge = 0
	spit = 0
	lift = 0
	swipe = 0
	if actor.action=="hairball":
		charge = smoothstep(0,.5,t)*(1-smoothstep(.54,actor.WINDUP,t))
		spit = smoothstep(.53,actor.WINDUP,t)*(1-smoothstep(.78,1.1,t))
	elif actor.action=="claw":
		lift = smoothstep(0,.14,t)*(1-smoothstep(.16,.32,t))
		swipe = smoothstep(.12,actor.CONTACT,t)*(1-smoothstep(.29,.53,t))
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	var bob := 1.7*sin(clock*4)-6*gait*absf(sin(stride))+fall*29+charge*6+spit*4
	center = Vector2(0,-41+bob)+_project(forward*(spit*9+swipe*10-charge*7))
	tilt = forward.x*(.46*gait+.35*spit+.18*swipe-.19*charge)+fall
	head_at = center+Vector2(0,-36)+_project(forward*(12+spit*10+gait*12))
	mouth = head_at+Vector2(21*forward.x,17)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(end: float, s: float) -> void:
	var active := end>0 and s<0
	var rect := Rect2(44,692,210,298) if end<0 else (Rect2(526,695,185,296) if active else Rect2(315,694,163,297))
	var phase := stride+PI if end*s<0 else stride
	var joint := center+_project(forward*end*14+side*s*11)+Vector2(0,11)
	var paw := _project(forward*(end*18+gait*cos(phase)*15+spit*end*13)+side*s*14)
	paw.y -= maxf(0,sin(phase))*gait*12+4
	if active:
		paw += _project(forward*62*swipe+side*swipe*14)
		paw.y -= 54*lift+37*swipe
	var tint := Color(.71,.66,.8) if s>0 else Color.WHITE
	_bone(rect,Vector2(rect.size.x*.45,38),Vector2(rect.size.x*.55,rect.size.y-19),joint,paw,.153,tint)
	if active and swipe>.38:
		for i in 3:
			var angle := _project(forward*Vector2(mirror,1)).angle()
			draw_arc(paw*Vector2(mirror,1),10+i*5,angle-.9,angle+.9,18,Color(1,.38,.71,swipe),4,true)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"tilt",&"spit",&"charge",&"swipe",&"lift",&"fall",&"mouth",&"head_at"]

func _draw_pose() -> void:
	var tail := center-_project(forward*19)+Vector2(0,26)
	_part(Rect2(746,659,167,333),Vector2(95,312),tail,-.36+.18*sin(clock*5)-gait*.61+.39*charge,Vector2(.211,.22))
	_leg(-1,1)
	_leg(1,1)
	var body: Rect2 = BODY[view]
	_part(body,body.size*.5,center,tilt,Vector2(.236,.219))
	_leg(-1,-1)
	_leg(1,-1)
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,head_at,tilt*.28-charge*.23*forward.x,Vector2(.238,.239))
	if view<=2 and spit+charge>.25:
		_part(Rect2(1322,803,145,118),Vector2(70,57),mouth,0,Vector2(.121,.13*(spit+charge)))
	if charge>0:
		draw_circle(mouth*Vector2(mirror,1),13*charge,Color(1,.12,.57,.5*charge))
