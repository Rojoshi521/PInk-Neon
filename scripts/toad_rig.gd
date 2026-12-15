extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(12,80,313,243),Rect2(326,80,294,243),Rect2(624,80,292,242),
	Rect2(921,79,290,243),Rect2(1219,80,312,243)]
const BODY := [Rect2(13,364,311,320),Rect2(325,364,300,321),Rect2(630,364,285,315),
	Rect2(926,364,290,315),Rect2(1222,364,299,321)]
const ORB := Rect2(969,797,150,142)
var center := Vector2.ZERO
var hop := 0.0
var fall := 0.0
var open := 0.0
var swell := 0.0
var pop := -1.0
var direction := Vector2.RIGHT
var tip := 0.0
var radius := 0.0


func _init() -> void:
	sheet = preload("res://art/toad/toad.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*12)
	stride = fmod(stride+speed*dt*.073,TAU)
	hop = maxf(0,sin(stride))*gait
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	open = smoothstep(.15,actor.WINDUP,t)*(1-smoothstep(.88,1.12,t)) if actor.action=="tongue" else 0
	swell = smoothstep(0,actor.POP,t) if actor.action=="burst" and t<actor.POP else 0
	pop = (t-actor.POP)/.55 if actor.action=="burst" and t>=actor.POP else -1
	direction = actor.axis
	tip = actor.tip
	radius = actor.RADIUS
	var bob := -17*hop+fall*26+sin(clock*3)*1.7+open*4-swell*6
	center = Vector2(0,-53+bob)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(front: bool, s: float) -> void:
	var rect := Rect2(40,730,247,260)
	if front:
		rect = Rect2(660,730,200,254) if view in [0,4] else Rect2(367,741,218,235)
	var end := 1.0 if front else -1.0
	var foot := _project(forward*end*(24+gait*11*cos(stride))+side*s*(21 if front else 34))
	foot.y -= 4+hop*13
	var tint := Color(.73,.69,.78) if s>0 else Color.WHITE
	_part(rect,Vector2(rect.size.x*.45,rect.size.y-15),foot,hop*end*.36,Vector2(.214,.209),tint)


func _tongue(mouth: Vector2) -> void:
	if open>0 and view<3:
		_part(Rect2(1217,742,296,241),Vector2(148,120),mouth,0,Vector2(.155,.125*open))
	if tip<=0:
		return
	var start := mouth*Vector2(mirror,1)
	var end := direction*tip-Vector2.DOWN*69
	var path := PackedVector2Array()
	for i in 17:
		var k := i/16.0
		path.append(start.lerp(end,k)+Vector2.DOWN*sin(PI*k)*minf(13,tip*.1))
	draw_polyline(path,Color("321626"),20,true)
	draw_polyline(path,Color("f34d85"),14,true)
	draw_polyline(path,Color("ffbdb9"),4,true)
	draw_set_transform(end,direction.angle(),Vector2(1.28,1))
	draw_circle(Vector2.ZERO,17,Color("301224"))
	draw_circle(Vector2.ZERO,14,Color("f44c84"))
	draw_circle(Vector2(2,-6),5,Color("ffdecf"))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"hop",&"fall",&"open",&"swell",&"tip",&"radius"]

func _draw_pose() -> void:
	var mouth := center+_project(forward*46)+Vector2(0,-16)
	if view>=3:
		_tongue(mouth)
	_leg(false,1)
	_leg(true,1)
	var body: Rect2 = BODY[view]
	_part(body,body.size*.5,center+Vector2(0,4),0,Vector2(.308,.29)*(1+.1*swell))
	_leg(false,-1)
	_leg(true,-1)
	var head: Rect2 = HEAD[view]
	var at := center+_project(forward*21)+Vector2(0,-23-open*6)
	_part(head,head.size*.5,at,-open*.15*forward.x+fall,Vector2(.279,.268))
	if view<3:
		_tongue(mouth)
	if swell>0:
		for i in 7:
			var angle := TAU*i/7.0
			var spot := center+Vector2.from_angle(angle)*Vector2(43,36)
			_part(ORB,ORB.size*.5,spot,0,Vector2.ONE*swell*(.17+.018*sin(clock*28+i)))
	elif pop>=0 and pop<1:
		for i in 26:
			var spot := Vector2.from_angle(i*2.4)*Vector2(1,.5)*radius*sqrt(pop)*(.62+.38*(i%4)/3.0)
			spot.y -= 55*(1-pop)+(40+17*(i%5))*sin(PI*pop)
			_part(ORB,ORB.size*.5,spot,0,Vector2.ONE*(.118-pop*.08),Color(1.3,1.2,.65,1-pop*pop))
