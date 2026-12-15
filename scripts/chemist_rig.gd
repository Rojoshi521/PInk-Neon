extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(18,12,305,235),Rect2(330,10,291,239),Rect2(638,16,262,236),
	Rect2(919,13,283,247),Rect2(1230,15,284,247)]
const BODY := [Rect2(14,304,334,296),Rect2(348,301,296,300),Rect2(647,300,263,301),
	Rect2(910,302,279,302),Rect2(1195,302,331,302)]
const FACE := [Vector2(170,153),Vector2(220,148),Vector2(235,146),Vector2(252,154),Vector2(142,153)]
const TANKS := [Vector2(-103,-2),Vector2(-16,-34),Vector2(60,-4),Vector2(129,-4)]
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var mouth := Vector2.ZERO
var head_at := Vector2.ZERO
var lean := 0.
var fall := 0.
var pressure := 0.
var dosing := 0.
var spit := 0.
var spent := 0.
var active := []
var colors := []
var fluid := 0


func _init() -> void:
	sheet = preload("res://art/chemist/chemist_rig.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	colors = actor.COLORS
	active = actor.mix
	fluid = actor.chemical
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,clampf(speed/105.,0.,1.) if not actor.dead else 0.,dt*8)
	stride += dt*TAU*clampf(speed/117.,.7,2.4)
	var t: float = actor.elapsed
	fall = minf(1.,fall+dt*2.2) if actor.dead else 0.
	pressure = t/1.5 if actor.action == "pressure" else 0.
	dosing = smoothstep(.04,.43,t)*(1.-smoothstep(.59,.98,t)) if actor.action == "cocktail" else 0.
	spit = smoothstep(.3,.46,t)*(1.-smoothstep(.49,.75,t)) if actor.action == "reflux" else 0.
	var inhale := smoothstep(0,.3,t)*(1.-smoothstep(.3,.44,t)) if actor.action == "reflux" else 0.
	spent = smoothstep(0,.18,t)*(1.-smoothstep(1.65,2.,t)) if actor.action == "exhausted" else 0.
	var bob := cos(stride*2)*gait*4
	hips = Vector2(4*sin(stride)*gait,-55+bob+spent*9+fall*42)
	lean = forward.x*(gait*.18+spent*.48-inhale*.29+spit*.35-pressure*.14)-fall*1.43
	neck = hips+Vector2(0,-55).rotated(lean)+Vector2(0,1.8*sin(clock*3)+spent*13)
	head_at = neck+Vector2(6*forward.x,-23).rotated(lean)+Vector2(0,spent*9-inhale*5+spit*5)
	var head: Rect2 = HEAD[view]
	mouth = (head_at+((FACE[view]-head.size*.5)*.281).rotated(lean*.78))*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float) -> void:
	var cycle := stride + (PI if s < 0 else 0.)
	var lift := maxf(0.,-sin(cycle))*gait
	var foot := Vector2(fall*(36+s*11),-15-lift*14)+_project(side*s*21+forward*(cos(cycle)*gait*19+s*4))
	var hip := hips+_project(side*s*16)
	var knee := hip.lerp(foot,.52)+_project(forward*(5+lift*12)+side*s*2)-Vector2(0,5*lift+9*fall)
	var profile := view in [1,2,3]
	var x := 464 if profile else 247
	var width := 211 if profile else 169
	var tint := Color(.75,.71,.8) if s>0 else Color.WHITE
	_bone(Rect2(x,685,width,180),Vector2(86,33),Vector2(87,128),hip,knee,.225,tint)
	_bone(Rect2(x,806,width,112),Vector2(87,12),Vector2(84,88),knee,foot,.218,tint)
	_part(Rect2(x,883,width,99),Vector2(82,13),foot,lift*.4*forward.x,Vector2(.22,.18),tint)


func _tail(s: float) -> void:
	var left := side.x*s < 0 or (view == 2 and s < 0)
	var panel := Rect2(708 if left else 906,648,150,342)
	var swing := -s*side.x*.24+forward.x*(.29+gait*.57)+.12*sin(stride-.5)*gait-fall
	_part(panel,Vector2(107 if left else 55,23),hips+_project(side*s*30-forward*17),swing,Vector2(.22,.16))


func _pack() -> void:
	var center := neck+Vector2(-forward.x*46,-19+gait*4*sin(stride-.4)+fall*42)+Vector2(sin(clock*48)*pressure*3,0)
	if view >= 3:
		center.y += 20
	var scale_xy := Vector2(.326-.125*forward.x,.395)
	var spin := lean*.5+.04*gait*sin(stride)
	_part(Rect2(1105,628,425,373),Vector2(213,186),center,spin,scale_xy)
	for i in 4:
		var at: Vector2 = center+(TANKS[i]*scale_xy).rotated(spin)
		var tint: Color = colors[i]
		draw_set_transform(at*Vector2(mirror,1),spin*mirror,Vector2(mirror,1))
		if i in active or pressure > 0:
			var glow := tint if pressure == 0 else Color("ff3126")
			draw_circle(Vector2.ZERO,28,Color(glow,.28))
			draw_rect(Rect2(-8,-16,16,33),Color(glow.lightened(.46),.65))
		for j in 4:
			var u := fmod(clock*.75+i*.21+j*.27,1.)
			var pos := Vector2(4*sin(clock*3+i+j),15-u*31)
			draw_circle(pos,1.+u,Color(1,1,1,.64*(1.-u)))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _arm(s: float) -> void:
	var shoulder := neck+Vector2(side.x*s*(36+pressure*7)-14*forward.x,12+side.y*s*4)
	var wrist := shoulder+Vector2(0,55-spent*12)+_project(side*s*9-forward*s*sin(stride)*gait*24)
	wrist += _project(side*s*26)*pressure-Vector2.DOWN*pressure*21
	if s<0:
		wrist = wrist.lerp(neck+Vector2(0,14)+_project(forward*24),dosing)
	var elbow := shoulder.lerp(wrist,.48)+_project(side*s*(8+13*dosing)-forward*4)+Vector2(0,11*dosing)
	var tint := Color(.8,.74,.82) if s>0 and view in [1,2,3] else Color.WHITE
	# The jacket includes a sleeve cap. Only the rolled cuff moves below it.
	_bone(Rect2(25,743,184,99),Vector2(90,5),Vector2(86,71),shoulder+Vector2(0,9),elbow,.226,tint)
	_bone(Rect2(35,798,161,207),Vector2(76,8),Vector2(77,154),elbow,wrist,.248,tint)


func _torso() -> void:
	var body: Rect2 = BODY[view]
	var breath := .008*sin(clock*3.1)
	var ratio := Vector2(.31+breath+.076*pressure,.255+breath*.4+.014*pressure)
	_part(body,Vector2(body.size.x*.5,249),hips,lean,ratio)
	if view >= 3:
		return
	var panel := hips+(Vector2([10,66,74][view],-150)*ratio).rotated(lean)
	draw_set_transform(panel*Vector2(mirror,1),lean*mirror,Vector2(mirror,1))
	for i in 4:
		var c: Color = colors[i]
		if pressure > 0:
			c = Color.RED.lerp(Color.WHITE,.5+.5*sin(clock*30))
		elif i not in active and not active.is_empty():
			c = Color("592339")
		draw_rect(Rect2((i-1.5)*3.8-1.3,-3,2.7,6),c)
	for i in active:
		var start := Vector2((i-1.5)*4,7)
		var end := Vector2((i-1.5)*10,23)
		var path := PackedVector2Array([start,start+Vector2(2,7),end])
		draw_polyline(path,Color("301121"),6,true)
		draw_polyline(path,colors[i],3.5,true)
		draw_circle(start.lerp(end,fmod(clock*2+i*.4,1.)),1.9,Color.WHITE)
		if view < 2:
			var vein := Vector2(-1 if i < 2 else 1,1)
			draw_polyline([end,end+vein*4,end+Vector2(0,7),end+vein*10],Color(colors[i],.72),1.25,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"mouth",&"head_at",&"lean",&"fall",&"pressure",&"dosing",&"spit",&"spent"]

func _draw_pose() -> void:
	if colors.is_empty():
		return
	if view < 3:
		_pack()
	_tail(-1)
	_tail(1)
	if view != 0:
		_arm(1)
	_leg(1)
	_leg(-1)
	_torso()
	if view == 0:
		_arm(1)
	_arm(-1)
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,head_at,lean*.78,Vector2(.281,.281))
	if view >= 3:
		_pack()
	elif spit > .01:
		draw_circle(mouth,8*spit,Color("330a23"))
		draw_circle(mouth,5*spit,colors[fluid])
	if view < 3 and not active.is_empty():
		var eye: Vector2 = [Vector2(-7,-8),Vector2(-7,-7),Vector2(-5,-7)][view]
		for i in (1 if view == 2 else 2):
			draw_circle(mouth+(eye+Vector2(i*(13 if view==0 else 10),0)).rotated(lean*.78)*Vector2(mirror,1),2.3,colors[active[i]])
