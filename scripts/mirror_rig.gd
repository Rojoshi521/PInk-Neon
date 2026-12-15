extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(73,9,257,265),Rect2(362,9,273,260),Rect2(646,8,249,259),
	Rect2(921,10,251,256),Rect2(1205,10,264,262)]
const BODY := [Rect2(56,283,292,267),Rect2(376,283,253,267),Rect2(677,283,183,267),
	Rect2(916,283,229,267),Rect2(1189,283,282,267)]
const VISOR := [Vector2(134,176),Vector2(180,174),Vector2(204,180),Vector2(194,205)]
const PINK := Color("ff268c")
const ICE := Color("74fff9")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var lean := 0.
var guard := 0.
var flick := 0.
var wind := 0.
var crack := 0.
var split := 0.
var is_copy := false
var down := false
var hand := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/mirror/mirror_rig.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	down = actor.dead
	is_copy = actor.is_copy
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,clampf(speed/120.,0.,1.),dt*9.)
	stride += dt*clampf(speed/115.,.8,2.6)*TAU
	guard = move_toward(guard,float(actor.reflect_left > 0),dt*6.)
	flick = move_toward(flick,0.,dt*3.8)
	var ready: bool = actor.anim_action.begins_with("aim") and actor.fire_timer <= .35 and guard == 0
	wind = move_toward(wind,float(ready),dt*6.)
	crack = maxf(0.,crack-dt)
	split = sin(PI*clampf(actor.split_left/.72,0,1))
	var bob := cos(stride*2)*gait*3.
	hips = Vector2(2*sin(stride)*side.x*gait,-HIP_HEIGHT+bob+4*wind-9*split)
	lean = forward.x*(gait*.17+flick*.19-wind*.11-guard*.06)
	neck = hips + Vector2(0,-TORSO_LENGTH).rotated(lean) + Vector2(0,1.45*sin(clock*3.6))
	hand = _wrist(-1.)*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float) -> void:
	var phase := stride + (PI if s < 0 else 0.)
	var lift := maxf(0.,-sin(phase))*gait
	var step := cos(phase)*gait*24+(1-gait)*s*6
	var hip := hips+_project(side*s*11)
	var foot := _project(side*s*(15+guard*3)+forward*step)+Vector2(0,-16-lift*15)
	var knee := hip.lerp(foot,.55)+_project(forward*(4+lift*16)+side*s*3)-Vector2(0,lift*6)
	var profile := view in [1,2,3]
	var x := 632 if profile else (870 if view == 4 else 414)
	var width := 182 if profile else 135
	var tint := Color(.73,.7,.82) if s > 0 else Color.WHITE
	_bone(Rect2(x,594,width,226),Vector2(68,31),Vector2(72,172),hip,knee,.248,tint)
	_bone(Rect2(x,745,width,155),Vector2(71,22),Vector2(61,132),knee,foot,.233,tint)
	_part(Rect2(x,857,width,140),Vector2(61,20),foot,lift*.36*forward.x,Vector2(.235,.165),tint)


func _panel(s: float) -> void:
	var left := s*side.x < 0
	var region := Rect2(1061 if left else 1314,590,183,410)
	var base := hips+_project(side*s*19-forward*9)
	var tilt := -side.x*s*(.19+.52*split)+forward.x*(.18+.65*gait)+.12*sin(stride-.5)*gait+.05*sin(clock*3)
	_part(region,Vector2(147 if left else 35,35),base,tilt,Vector2(.21,.145))


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*22)+Vector2(0,11)


func _wrist(s: float) -> Vector2:
	var wrist := _shoulder(s)+Vector2(0,46)+_project(side*s*6-forward*s*sin(stride)*gait*27)
	if s < 0:
		wrist = wrist.lerp(neck+Vector2(0,9)+_project(-side*38-forward*15),wind)
		wrist = wrist.lerp(neck+Vector2(0,12)+_project(forward*70-side*7),flick)
	wrist = wrist.lerp(neck+_project(side*s*68)+Vector2(0,-8),split)
	return wrist.lerp(neck+_project(-side*s*17+forward*24)+Vector2(0,8+s*4),guard)


func _arm(s: float) -> void:
	var a := _shoulder(s)
	var b := _wrist(s)
	var elbow := a.lerp(b,.52)+_project(side*s*(6+guard*9)-forward*6)+Vector2(0,5+guard*10)
	var tint := Color(.76,.72,.84) if s > 0 and view in [1,2,3] else Color.WHITE
	var x := 222 if s*side.x > 0 else 32
	var cx := 60
	# The torso already includes the pauldrons. Rotate the sleeve underneath.
	_bone(Rect2(x,700,145,111),Vector2(cx+3,0),Vector2(cx,87),a+Vector2(0,5),elbow,.255,tint)
	_bone(Rect2(x,784,145,207),Vector2(cx,7),Vector2(cx,140),elbow,b,.242,tint)
	if s < 0 and wind > .1:
		draw_circle(b,wind*16,Color(PINK,.34))
		for i in 3:
			var dir := Vector2.UP.rotated((i-1)*.55)
			draw_colored_polygon([b,b+dir*26*wind,b+dir.rotated(.4)*12*wind],[ICE,Color.WHITE,PINK][i])


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"lean",&"guard",&"flick",&"wind",&"crack",&"split",&"hand"]

func _draw_pose() -> void:
	if down or split > .92:
		return
	if gait > .1:
		for i in 3:
			var start := hips+Vector2(0,-30+i*20)
			var trail := -_project(forward)*(46+i*11)*gait
			var edge := Color(ICE if i==1 else PINK,.32*gait)
			draw_polyline_colors([start,start+trail*.6,start+trail],[edge,edge,Color(edge,0)],2.4,true)
	_panel(-1)
	_panel(1)
	if view in [1,2,3]:
		_arm(1)
	_leg(1)
	_leg(-1)
	if view >= 3:
		_arm(-1)
		if view == 4:
			_arm(1)
	var body: Rect2 = BODY[view]
	_part(body,Vector2(body.size.x*.5,231),hips,lean,Vector2(.267,.243))
	if view == 0:
		_arm(1)
	if view < 3:
		_arm(-1)
	var head: Rect2 = HEAD[view]
	var center := neck+Vector2(-forward.x*4,-29).rotated(lean)
	_part(head,head.size*.5,center,lean*.68,Vector2(.30,.29))
	if view < 4:
		var mask: Vector2 = center+((VISOR[view]-head.size*.5)*Vector2(.30,.29)).rotated(lean*.68)
		draw_set_transform(mask*Vector2(mirror,1),lean*.68,Vector2(mirror,1))
		if not is_copy:
			var t := fmod(clock*.7,1.)
			var glint := Vector2((t-.5)*[24.,19.,7.,2.][view],-4.)
			var size := sin(t*PI)*(4+guard*6)
			draw_circle(glint,size*1.6,Color(ICE,.24))
			draw_line(glint-Vector2(size,0),glint+Vector2(size,0),Color.WHITE,1.4,true)
			draw_line(glint-Vector2(0,size*1.7),glint+Vector2(0,size*1.7),Color.WHITE,1.4,true)
		if crack > 0:
			draw_polyline([Vector2(-5,-10),Vector2(1,-2),Vector2(-2,2),Vector2(4,11)],Color(ICE,crack*2),1.3,true)
			draw_line(Vector2(1,-2),Vector2(7,-4),Color.WHITE,1.)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if guard > 0:
		var rim := PackedVector2Array()
		for i in 8:
			rim.append(Vector2(51,85)*Vector2.UP.rotated(PI*i/4)+Vector2(0,-88))
		draw_colored_polygon(rim,Color(.72,.95,1.,.14*guard))
		for i in 8:
			draw_line(rim[i],rim[(i+1)%8],Color(ICE.lerp(PINK,.5+.5*sin(i+clock*7)),guard),2.5,true)
