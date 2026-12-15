extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(59,7,271,245),Rect2(359,7,272,245),Rect2(653,6,254,245),
	Rect2(941,8,252,246),Rect2(1223,6,274,254)]
const COAT := [Rect2(89,287,236,264),Rect2(389,287,220,265),Rect2(686,285,201,268),
	Rect2(952,287,216,264),Rect2(1226,285,238,267)]
const INK := Color("100913")
const BRASS := Color("f59140")
const STEEL := Color("95716e")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.
var aim := 0.
var raise := 0.
var panels := 0.
var fall := 0.
var kick := [0.,0.]
var tints := [Color.ORANGE,Color.GREEN]
var lamps := [Vector2.ZERO,Vector2.ZERO]


func _init() -> void:
	sheet = preload("res://art/lamplighter/lamplighter_rig.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,clampf(speed/135.,0.,1.) if not actor.dead else 0.,dt*8)
	stride += dt*TAU*clampf(speed/115.,.9,2.7)
	fall = minf(1.,fall+dt*2.4) if actor.dead else 0.
	panels = move_toward(panels,float(actor.flood_left > 0.),dt*4)
	raise = move_toward(raise,float(actor.cast_left > .18),dt*3.6)
	aim = move_toward(aim,float(actor.anim_action.begins_with("aim")),dt*6)
	for i in 2:
		kick[i] = maxf(0.,kick[i]-dt*5.)
		tints[i] = actor.lamp_color(i)
	hips = Vector2(side.x*sin(stride)*gait*2,-HIP_HEIGHT+cos(stride*2)*gait*3+fall*49)
	lean = forward.x*(.18*gait-.1*raise-.07*maxf(kick[0],kick[1]))-fall*1.46
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.6*sin(clock*3.1))
	for i in 2:
		lamps[i] = _shoulder(i)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float) -> void:
	var phase := stride+(PI if s < 0 else 0.)
	var step := cos(phase)*gait*21+s*(1-gait)*5
	var lift := maxf(0.,-sin(phase))*gait
	var hip := hips+_project(side*s*11)
	var foot := Vector2(fall*(35+10*s),-17-lift*15)+_project(side*s*15+forward*step)
	var knee := hip.lerp(foot,.56)+_project(forward*(4+lift*13)+side*s*2)-Vector2(0,lift*7+fall*9)
	var profile := view in [1,2,3]
	var x := 676 if profile else (889 if view == 4 else 487)
	var width := 186 if profile else 138
	var tint := Color(.76,.72,.82) if s > 0 else Color.WHITE
	_bone(Rect2(x,598,width,211),Vector2(65,29),Vector2(68,164),hip,knee,.219,tint)
	_bone(Rect2(x,746,width,157),Vector2(68,20),Vector2(63,135),knee,foot,.207,tint)
	_part(Rect2(x,868,width,135),Vector2(62,15),foot,lift*.35*forward.x,Vector2(.211,.166),tint)


func _tail(s: float) -> void:
	var base := hips+_project(side*s*18-forward*9)
	var swing := -s*side.x*.23+forward.x*(.18+.64*gait)+sin(stride-.6)*gait*.14+.045*sin(clock*3)-fall
	var left := side.x*s < 0 or (view == 2 and s < 0)
	var region := Rect2(1068,586,215,416) if left else Rect2(1325,586,164,416)
	_part(region,Vector2(169 if left else 38,33),base,swing,Vector2(.185,.146))


func _shoulder(i: int) -> Vector2:
	return neck+_project(side*(2*i-1)*(25+6*panels))+Vector2(0,11-5*panels)


func _wrist(i: int) -> Vector2:
	var s := float(i*2-1)
	var a := _shoulder(i)
	var idle := a+Vector2(0,47)+_project(side*s*7-forward*s*sin(stride)*gait*20)
	var firing := a+Vector2(0,13)+_project(forward*(36-kick[i]*10)+side*s*6)
	var sky := a+Vector2(0,-30+kick[i]*8)+_project(side*s*21+forward*14)
	return idle.lerp(firing,aim).lerp(sky,raise)


func _gun_axis(i: int) -> Vector2:
	var idle := Vector2(forward.x*.46+side.x*(2*i-1)*.36,.81)
	var axis := idle.lerp(_project(forward),aim).lerp(Vector2((i*2-1)*.29,-1),raise)
	return axis.rotated(-kick[i]*.24*forward.x)


func muzzle(i: int) -> Vector2:
	return (_wrist(i)+_gun_axis(i)*47)*Vector2(mirror,1)


func _gun(i: int, wrist: Vector2) -> void:
	var axis := _gun_axis(i)
	var tint: Color = tints[i]
	draw_set_transform(wrist*Vector2(mirror,1),axis.angle()*mirror,Vector2(mirror,1))
	var tip := maxf(8.,axis.length()*47)
	var bell := PackedVector2Array([Vector2(-8,-7),Vector2(tip*.56,-7),Vector2(tip,-15),
		Vector2(tip,15),Vector2(tip*.56,7),Vector2(-8,7)])
	draw_colored_polygon(bell,Color("523541"))
	draw_polyline(bell,INK,4,true)
	draw_line(Vector2(-5,-4),Vector2(tip*.6,-4),STEEL,3)
	draw_line(Vector2(tip*.25,-8),Vector2(tip*.25,8),BRASS,4)
	draw_line(Vector2(tip*.48,-7),Vector2(tip*.48,7),tint,3)
	draw_set_transform((wrist+axis*47)*Vector2(mirror,1),axis.angle()*mirror,Vector2((.24+.44*absf(forward.y)*aim)*mirror,1))
	draw_circle(Vector2.ZERO,16,INK)
	draw_circle(Vector2.ZERO,13,BRASS)
	draw_circle(Vector2.ZERO,10,INK)
	draw_circle(Vector2.ZERO,6,tint)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _arm(i: int) -> void:
	var s := 2*i-1
	var a := _shoulder(i)
	var b := _wrist(i)
	var elbow := a.lerp(b,.51)+_project(side*s*(5+aim*7+raise*16)-forward*7)+Vector2(0,6+aim*10)
	var x := 62 if i == 0 else 282
	var tint: Color = tints[i]
	_bone(Rect2(x,753,151,104),Vector2(75,13),Vector2(75,86),a,elbow,.246,Color.WHITE)
	_bone(Rect2(x,831,151,180),Vector2(75,9),Vector2(75,128),elbow,b,.238,Color.WHITE)
	_part(Rect2(x,580,151,201),Vector2(75,130),a,lean*.4+s*.09*panels,Vector2(.25,.25))
	var at := (a+Vector2(s*4,0))*Vector2(mirror,1)
	for flap in [-1,1]:
		var end := at+Vector2(flap*(9+11*panels),-9*panels)
		draw_line(at+Vector2(flap*8,0),end,INK,16*panels+.1)
		draw_line(at+Vector2(flap*8,0),end,tint,9*panels+.1)
	draw_circle(at,17+panels*9,Color(tint,.11+.05*sin(clock*6)))
	for u in range(-1,2):
		for v in range(-1,2):
			draw_rect(Rect2(at+Vector2(u*5,v*4)-Vector2(2,1.5),Vector2(4,3)),tint.lerp(Color.WHITE,.22+.21*sin(clock*6+v)))
	_gun(i,b)


func _lantern() -> void:
	var hook := hips+_project(forward*11-side*6)
	draw_set_transform(hook*Vector2(mirror,1),mirror*(.15*sin(clock*3)+.5*sin(stride-.7)*gait),Vector2.ONE)
	draw_line(Vector2.ZERO,Vector2(0,12),BRASS,2)
	draw_rect(Rect2(-7,9,14,21),INK)
	draw_rect(Rect2(-5,11,10,17),BRASS)
	draw_rect(Rect2(-4,14,8,11),Color("29ceff"))
	draw_line(Vector2(-1,14),Vector2(-1,25),Color.WHITE,2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"aim",&"raise",&"panels",&"fall"]

func _draw_pose() -> void:
	_tail(-1)
	_tail(1)
	if view > 0:
		_arm(1)
	if view >= 3:
		_arm(0)
	_leg(1)
	_leg(-1)
	var torso: Rect2 = COAT[view]
	_part(torso,Vector2(torso.size.x*.5,231),hips,lean,Vector2(.251,.242))
	if view < 3:
		_lantern()
		var cell := (hips+Vector2([2.5,12.,17.][view],-20).rotated(lean))*Vector2(mirror,1)
		for i in 4:
			var hue := Color.from_hsv(i*.17,.78,1.)
			draw_rect(Rect2(cell+Vector2(i*3-5,-4),Vector2(2.4,8)),hue.lerp(Color.WHITE,.4+.4*sin(clock*6-i)))
	if view == 0:
		_arm(1)
	if view < 3:
		_arm(0)
	var head: Rect2 = HEAD[view]
	_part(head,head.size*.5,neck+Vector2(-forward.x*4,-27).rotated(lean),lean*.78-.09*raise,Vector2(.303,.30))
