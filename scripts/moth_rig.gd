extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(47,15,253,315),Rect2(357,15,259,314),Rect2(677,18,225,307),
	Rect2(957,19,229,305),Rect2(1235,19,272,307)]
const BODY := [Rect2(60,357,216,258),Rect2(378,356,223,267),Rect2(681,357,184,265),
	Rect2(978,354,203,272),Rect2(1273,358,212,259)]
var center := Vector2.ZERO
var lean := 0.0
var charge := 0.0
var dive := 0.0
var flap := 0.0
var trail := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/moth/moth.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	charge = smoothstep(0,actor.RISE,actor.elapsed) if actor.diving else 0
	dive = smoothstep(actor.RISE-.1,actor.RISE+.23,actor.elapsed) if actor.diving else 0
	stride = fmod(stride+dt*(21+charge*14),TAU)
	flap = sin(stride)
	gait = move_toward(gait,1 if actor.velocity.length()>1 else 0,dt*10)
	center = Vector2(0,-67+sin(clock*5)*5+flap*2)
	lean = forward.x*(.14+gait*.35-charge*.28+dive*1.93)
	trail = (actor.launch-actor.mark-Vector2.DOWN*185).normalized()
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _wing(s: float) -> void:
	# Sweep the leading edges first. The smaller hindwings follow with a phase lag.
	var depth := side.y*s
	var spread := -side.x*s
	if absf(spread)<.1:
		spread = 1.0
	var root := center+_project(side*12*s-forward*8)
	var far := depth<0
	var tint := Color(.76,.69,.8) if far else Color.WHITE
	var fan := (.89+.11*flap)*(1-.5*dive)
	var width := signf(spread)*(.94+.06*absf(side.x))*fan
	var angle := signf(spread)*(.42*flap+.32*dive)+lean*.45
	if view==2:
		angle += .62 if far else -.14
	_part(Rect2(893,651,426,361),Vector2(390,35),root,angle-.18*signf(spread)*cos(stride),
		Vector2(width*.135,.135),tint)
	_part(Rect2(151,634,577,363),Vector2(541,260),root,angle,Vector2(width*.145,.158),tint)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"lean",&"charge",&"dive",&"flap",&"trail"]

func _draw_pose() -> void:
	if dive>0:
		for i in [-1,0,1]:
			var pos: Vector2 = center+trail.orthogonal()*i*15
			draw_line(pos,pos+trail*dive*(102-abs(i)*24),Color(1,.21,.51,.62*dive),6,true)
	_wing(1)
	_wing(-1)
	var body: Rect2 = BODY[view]
	_part(body,body.size*.5,center+Vector2(0,14).rotated(lean),lean+.09*sin(clock*6),Vector2(.245,.252))
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,center+Vector2(0,-29).rotated(lean),lean*.65,Vector2(.258,.237))
	if charge>0:
		var at := center*Vector2(mirror,1)
		draw_arc(at,46+7*flap,clock*7,clock*7+4.7,40,Color(1,.51,.15,charge),3,true)
