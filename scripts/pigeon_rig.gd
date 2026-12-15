extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(55,28,256,299),Rect2(371,28,267,293),Rect2(680,27,261,294),
	Rect2(962,28,246,285),Rect2(1249,29,232,292)]
const BODY := [Rect2(27,369,296,275),Rect2(342,364,304,278),Rect2(656,364,289,276),
	Rect2(962,370,270,271),Rect2(1247,371,273,270)]
var center := Vector2.ZERO
var vent := Vector2.ZERO
var flap := 0.0
var flight := 0.0
var tilt := 0.0
var kick := 0.0
var fall := 0.0


func _init() -> void:
	sheet = preload("res://art/pigeon/pigeon.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*13)
	stride = fmod(stride+speed*dt*.091,TAU)
	flight = smoothstep(0,60,actor.lift)
	flap = sin(clock*18)
	kick = smoothstep(.25,.44,t)*(1-smoothstep(.49,.71,t)) if actor.action=="turn" else 0
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	tilt = forward.x*(.16*gait+.61*flight+.46*kick)-fall*1.4
	center = Vector2(0,-43+sin(clock*4)*1.5-absf(sin(stride))*gait*4+flight*flap*4+fall*26)
	vent = (center-_project(forward*32)+Vector2(0,5-kick*9))*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float) -> void:
	var phase := stride+(PI if s<0 else 0.0)
	var foot := _project(side*s*12+forward*(gait*cos(phase)*13-flight*17))
	foot.y -= gait*maxf(0,sin(phase))*11+flight*17
	_part(Rect2(976,778,155,163),Vector2(66,141),foot,-flight*forward.x*.64,Vector2(.154,.19))


func _wing(s: float) -> void:
	var joint := center+_project(side*s*17)+Vector2(0,-6)
	var tint := Color(.73,.68,.82) if s>0 else Color.WHITE
	if flight<.15:
		var flip := -1.0 if (view==0 and s>0) or (view==4 and s<0) else 1.0
		_part(Rect2(19,699,272,297),Vector2(213,64),joint,tilt*.45+.09*sin(clock*5),Vector2(.186*flip,.17),tint)
	else:
		var reach := _project(side*s*68-forward*(37+s*20))
		reach.y -= 36+flap*55
		_part(Rect2(295,701,442,265),Vector2(380,73),joint,reach.angle()-PI,Vector2(reach.length()/355,.16),tint)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"vent",&"flap",&"flight",&"tilt",&"kick",&"fall"]

func _draw_pose() -> void:
	_leg(1)
	_leg(-1)
	var rear := view>=3
	if not rear:
		_tail()
	if view!=0:
		_wing(1)
	var body: Rect2 = BODY[view]
	_part(body,body.size*.5,center,tilt,Vector2(.226,.21))
	if view==0:
		_wing(1)
	_wing(-1)
	if rear:
		_tail()
	var head: Rect2 = HEAD[view]
	var at := center+Vector2(0,-37).rotated(tilt)+_project(forward*(12+gait*cos(stride)*5))
	_part(head,head.size*.5,at,tilt*.48,Vector2(.222,.225))


func _tail() -> void:
	_part(Rect2(734,718,233,275),Vector2(112,21),center-_project(forward*18),forward.x*(1.1+kick*.65+flight*.48),Vector2(.163,.176))
