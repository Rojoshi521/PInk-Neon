extends "res://scripts/elite_rig.gd"
const HEAD := [Rect2(10,70,295,270),Rect2(320,70,284,271),Rect2(613,70,322,273),
	Rect2(949,70,273,271),Rect2(1242,70,280,277)]
const BODY := [Rect2(23,403,275,262),Rect2(322,401,269,263),Rect2(619,404,282,259),
	Rect2(940,406,265,257),Rect2(1244,406,273,265)]
var bob := 0.0
var lunge := 0.0
var gape := 0.0
var power := 0.0
var bolt := 0.0
var plug := Vector2.ZERO
var target := Vector2.ZERO
var fall := 0.0


func _init() -> void:
	sheet = preload("res://art/rat/rat.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*12)
	stride = fmod(stride+speed*dt*.084,TAU)
	lunge = 0
	gape = 0
	power = 0
	bolt = 0
	if actor.action=="bite":
		gape = smoothstep(0,.15,t)*(1-smoothstep(.2,actor.CONTACT,t))
		lunge = smoothstep(.12,actor.CONTACT,t)*(1-smoothstep(.32,.56,t))
	elif actor.action=="shock":
		power = smoothstep(0,actor.WINDUP,t)*(1-smoothstep(.94,1.22,t))
		if t>=actor.WINDUP:
			bolt = 1-smoothstep(.84,1.03,t)
			target = (actor.mark-actor.global_position)*Vector2(mirror,1)
			if actor.connected:
				target.y -= 75
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	bob = 1.5*sin(clock*4)-5*gait*absf(sin(stride))+fall*22
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(end: float, s: float) -> void:
	var front := view==0 or view==4
	var rect := Rect2(663,744,140,237) if front else (Rect2(398,732,170,248) if end>0 else Rect2(68,730,229,250))
	var phase := stride+PI if end*s<0 else stride
	var foot := _project(forward*(end*19+gait*cos(phase)*13+lunge*end*6)+side*s*13)
	foot.y -= maxf(0,sin(phase))*gait*10
	# Anchor the upper leg to the harness even at full stride.
	var joint := _project(forward*(end*15+lunge*10-gape*6)+side*s*10)+Vector2(0,-29+bob)
	_bone(rect,Vector2(rect.size.x*.43,39),Vector2(rect.size.x*.46,rect.size.y-13),joint,foot,.153,Color(.68,.64,.78) if s>0 else Color.WHITE)


func _tail() -> void:
	var base := _project(-forward*21)+Vector2(0,-20+bob)
	var tip := Vector2(-54+8*sin(clock*4),-94+bob+6*sin(clock*3)).lerp(Vector2(6,-125),power)
	var path := PackedVector2Array()
	for i in 41:
		var t := i/40.0
		var point := base.bezier_interpolate(Vector2(-108,-16),Vector2(-22,-66),tip,t)
		point.x += sin(t*TAU*1.6+clock*5)*sin(t*PI)*13
		path.append(point*Vector2(mirror,1))
	draw_polyline(path,Color("180f20"),10,true)
	draw_polyline(path,Color("bc568c"),5,true)
	for i in range(1,39,4):
		draw_line(path[i],path[i+2],Color("ff54ae").lerp(Color("94ffff"),power),4,true)
	var angle := lerp_angle(-.45,(target-tip).angle() if bolt>0 else 0.0,power)
	_part(Rect2(925,780,260,173),Vector2(18,86),tip,angle,Vector2(.136,.136))
	plug = (tip+Vector2.from_angle(angle)*30)*Vector2(mirror,1)
	if power>0:
		draw_circle(plug,5+power*13,Color(.25,.95,1,power*.42))
		draw_circle(plug,5*power,Color.WHITE)


func _discharge() -> void:
	if bolt>0:
		var arc := PackedVector2Array([plug])
		var dest := target*Vector2(mirror,1)
		for i in range(1,15):
			arc.append(plug.lerp(dest,i/15.0)+Vector2(5*cos(clock*70+i),15*sin(clock*58+i*4)))
		arc.append(dest)
		draw_polyline(arc,Color(.05,.9,1,.48*bolt),13,true)
		draw_polyline(arc,Color(1,1,1,bolt),4,true)
		draw_circle(dest,21*bolt,Color(.45,1,1,.6*bolt))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"bob",&"lunge",&"gape",&"power",&"bolt",&"fall"]

func _draw_pose() -> void:
	_tail()
	_leg(-1,1)
	_leg(1,1)
	var body: Rect2 = BODY[view]
	var center := Vector2(0,-36+bob)+_project(forward*(lunge*10-gape*6))
	_part(body,body.size*.5,center,forward.x*(lunge*.2-gape*.19)+fall,Vector2(.235,.217))
	_leg(-1,-1)
	_leg(1,-1)
	var head: Rect2 = HEAD[view]
	var at := center+_project(forward*(19+lunge*22))+Vector2(0,-34+5*lunge-6*gape)
	if gape>0 and view<=2:
		_part(Rect2(1277,801,201,125),Vector2(24,29),at+Vector2(3*forward.x,16),gape*.58,Vector2(.167,.155))
	_part(head,head.size*.5,at,forward.x*(lunge*.21-gape*.26)+fall*.75,Vector2(.245,.237))
	_discharge()
