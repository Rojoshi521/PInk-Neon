extends "res://scripts/elite_rig.gd"
## Shoulder, hip and coat sockets follow the same projected heading.
const HEAD := [Rect2(38,9,292,276),Rect2(340,9,298,276),Rect2(642,9,267,276),
	Rect2(924,9,270,276),Rect2(1205,9,296,276)]
const JACKET := [Rect2(51,309,280,277),Rect2(363,309,249,277),Rect2(674,309,199,277),
	Rect2(938,309,232,277),Rect2(1219,309,271,277)]
const INK := Color("100c17")
const PINK := Color("ff3993")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.0
var aim := 0.0
var kick := 0.0
var phase := 0.0
var fall := 0.0
var run := 0.0
var coat := 0.0
var hand := Vector2.ZERO
var elbow := Vector2.ZERO
var barrel := Vector2.ZERO
var sparks := Node2D.new()


func _init() -> void:
	sheet = preload("res://art/overseer/overseer_rig.png")


func _ready() -> void:
	add_child(sparks)
	sparks.draw.connect(_draw_sparks)


func prepare_shot(actor: Node) -> void:
	aim = 1.0
	pose(actor,0)
	kick = 1.0


func shot_origin() -> Vector2:
	return (hand + barrel) * Vector2(mirror,1)


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var speed: float = actor.velocity.length()
	var active: bool = actor._move == "" and not actor.dead
	var stepping: bool = active and speed > 1 and actor.anim_action in ["walk","run",actor.aim_walk_anim]
	gait = move_toward(gait,1 if stepping else 0,dt*9)
	run = move_toward(run,1 if stepping and actor.anim_action == "run" else 0,dt*8)
	if stepping:
		stride = fmod(stride + dt*TAU*clampf(speed / lerpf(91,130,run),.78,2.8),TAU)
	fall = minf(1,fall+dt*2.5) if actor.dead else 0.0
	var returning: bool = actor._move == "appear"
	phase = 0.0
	if actor._move == "vanish" or returning:
		phase = clampf(actor._move_t/actor._move_len,0,1)
		if returning:
			phase = 1.0-phase
	elif actor._move == "gone":
		phase = 1.0
	var aiming: bool = (active and actor.anim_action.begins_with("aim")) or returning
	aim = move_toward(aim,1 if aiming else 0,dt*4.3)
	kick = move_toward(kick,0,dt*5.8)
	actor.hit_material.set_shader_parameter("phase",phase)
	actor.hit_material.set_shader_parameter("flare",kick)
	var bob := cos(stride*2)*gait
	var dip := sin(phase*PI)
	hips = Vector2(2.5*side.x*sin(stride)*gait,-HIP_HEIGHT + bob*(2+run*2) + run*3 - dip*9 + fall*42)
	lean = forward.x*(run*.23+aim*.06-kick*.14-dip*.12) - fall*1.45
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.8*sin(clock*3.2) + fall*32)
	coat = (run*.74 + gait*.16 + dip*.86 + .055*sin(clock*3.2-.6))
	_arm_pose()
	pose_blend.record(self,POSE_TRACKS,actor.facing)
	sparks.queue_redraw()


func _leg(s: float, far: bool) -> void:
	var cycle := stride + (PI if s < 0 else 0.)
	var lift := maxf(0,-sin(cycle))*gait
	var step := cos(cycle)*gait*(17+run*9) + (1-gait)*s*(5+aim*8)
	var hip := hips + _project(side*s*12)
	var ankle := Vector2(0,-19 - lift*(7+run*9)) + _project(side*s*16+forward*step)
	var knee := hip.lerp(ankle,.54) + _project(forward*(4+lift*(9+run*12))+side*s*3)
	knee.y -= lift*(2+run*3)
	var x := 440
	var w := 169
	var cx := 85
	if view in [1,2,3]:
		x = 650
		w = 196
		cx = 70
	elif view == 4:
		x = 884
		cx = 86
	var tint := Color(.73,.72,.84) if far else Color.WHITE
	_bone(Rect2(x,626,w,206),Vector2(cx+5,39),Vector2(cx,164),hip,knee,.203,tint)
	_bone(Rect2(x,764,w,146),Vector2(cx,26),Vector2(cx,118),knee,ankle,.2,tint)
	_part(Rect2(x,858,w,146),Vector2(cx,24),ankle,.43*lift*forward.x,Vector2(.207,.181),tint)


func _tail(s: float) -> void:
	var pivot := hips + _project(side*s*19-forward*8)
	var sway := sin(stride-.7)*gait*.15
	var swing := -side.x*s*(.37+phase*.53) + forward.x*(.14+coat) + sway - fall
	if view == 2:
		swing += s*.12
	var left := side.x*s < 0 or (view == 2 and s < 0)
	var fabric := Rect2(1106,620,150,385) if left else Rect2(1327,620,157,385)
	var origin := Vector2(109,22) if left else Vector2(37,22)
	_part(fabric,origin,pivot,swing,Vector2(.265,.137+.009*s))


func _shoulder(s: float) -> Vector2:
	return neck + _project(side*s*21) + Vector2(0,10)


func _arm_pose() -> void:
	var shoulder := _shoulder(-1)
	var swing := cos(stride)*gait
	var idle_elbow := shoulder + _project(forward*(swing*23-run*8)-side*6) + Vector2(0,22-run*6)
	var idle_hand := idle_elbow + _project(forward*(run*22+swing*11)-side*3) + Vector2(0,20-run*10)
	var line := _project(forward)
	var reach := line * (58-9*kick)
	elbow = idle_elbow.lerp(shoulder+reach*.49+Vector2(0,9-kick*3),aim)
	hand = idle_hand.lerp(shoulder+reach+Vector2(0,4-kick*11),aim)
	barrel = line.rotated(-kick*.34*forward.x)*40 + Vector2(0,-8-kick*4)


func _arm(offhand: bool, far: bool) -> void:
	var shoulder := _shoulder(1 if offhand else -1)
	var joint := elbow
	var glove := hand
	if offhand:
		var swing := -cos(stride)*gait
		joint = shoulder + _project(side*7+forward*(swing*23-run*9)) + Vector2(0,22-run*7)
		glove = joint + _project(side*2+forward*(run*20+swing*11)) + Vector2(0,20-run*10)
		joint = joint.lerp(shoulder+_project(forward*19)+Vector2(0,21),aim)
		glove = glove.lerp(neck+_project(forward*38)+Vector2(0,21),aim)
	var tint := Color(.73,.7,.84) if far else Color.WHITE
	var x := 252 if offhand else 51
	_bone(Rect2(x,620,136,206),Vector2(68,53),Vector2(67,177),shoulder,joint,.204,tint)
	_bone(Rect2(x,772,136,226),Vector2(67,25),Vector2(67,169),joint,glove,.19,tint)
	if not offhand and aim > .05:
		_draw_sidearm()


func _draw_sidearm() -> void:
	# Draw the carried prop in the same tilted plane as the forearm.
	var tip := hand + barrel
	var base := hand + Vector2(0,-9)
	var axis := (tip-base).normalized()
	var size := tip.distance_to(base)
	draw_set_transform(base*Vector2(mirror,1),axis.angle()*mirror,Vector2(mirror,1)*aim)
	draw_rect(Rect2(-8,-8,size+9,16),INK)
	draw_rect(Rect2(-6,-6,size+4,10),Color("6e5565"))
	draw_rect(Rect2(-5,-6,size+2,2),Color("d2a1aa"))
	draw_rect(Rect2(3,-9,15,18),INK)
	draw_rect(Rect2(5,-7,11,14),Color("413044"))
	draw_line(Vector2(7,-4),Vector2(14,-4),PINK,2)
	draw_line(Vector2(7,1),Vector2(14,1),Color("ae8994"),2)
	draw_rect(Rect2(size-6,-6,4,10),PINK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"aim",&"kick",&"fall",&"run",&"coat",&"hand",&"elbow",&"barrel"]

func _draw_pose() -> void:
	_tail(-1)
	_tail(1)
	if view < 3:
		_arm(true,true)
	else:
		_arm(false,true)
	_leg(1,true)
	_leg(-1,false)
	var jacket: Rect2 = JACKET[view]
	_part(jacket,Vector2(jacket.size.x*.5,246),hips,lean,Vector2(.24,.23))
	_arm(view >= 3,false)
	var head: Rect2 = HEAD[view]
	var at := neck + Vector2(-4*forward.x,-30).rotated(lean) + Vector2(0,sin(clock*3.2)*.9)
	_part(head,head.size*.5,at,lean*.66-forward.x*kick*.12,Vector2(.281,.281))


func _draw_sparks() -> void:
	if phase <= 0 or phase >= 1:
		return
	var energy := sin(phase*PI)
	for i in 78:
		var seed_x := sin(i*82.7)
		var u := fposmod(i*.618,1)
		var at := Vector2(seed_x*(26+phase*57),-u*170-47*phase)
		at.x += sin(phase*4+i)*16
		var radius := (1.3+fposmod(i*1.73,3.0))*energy
		sparks.draw_circle(at,radius*2.5,Color(1,.08,.53,.18*energy))
		sparks.draw_circle(at,radius,Color(PINK if i%3 else Color.WHITE,energy))
		if i%5 == 0:
			sparks.draw_line(at,at+Vector2.UP*24*energy,Color(1,.39,.77,energy),radius*.7,true)
	for ring in 2:
		sparks.draw_set_transform(Vector2(0,-phase*170+ring*8),0,Vector2(1,.34))
		sparks.draw_arc(Vector2.ZERO,51+energy*16,0,TAU,48,Color(PINK,energy),4-ring*2,true)
