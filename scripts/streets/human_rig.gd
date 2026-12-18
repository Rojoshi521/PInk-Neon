extends "res://scripts/elite_rig.gd"
## The same five source angles and skeleton as the original street enemies.
## Left turns mirror the right-facing projection, including the held item.
@export var atlas: Texture2D
@export var heads: Array[Rect2]
@export var torsos: Array[Rect2]
@export var arm: Rect2
@export var legs: Rect2
@export var profile_leg: Rect2
@export var gear: Rect2
@export var head_size: Vector2
@export var coat_size: Vector2
@export var arm_x: Vector3 # shoulder, elbow and palm in atlas pixels relative to arm
@export var build_width := 1.
@export var pixel_height := 170.

const TRACKS := [&"clock",&"gait",&"stride",&"hips",&"neck",&"lean",&"fall",&"wind",&"reach",
	&"ground",&"palm",&"other",&"angle",&"board_angle",&"board_x"]
const TINT := Color(.77,.73,.87)
var kind: String
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var palm := Vector2.ZERO
var other := Vector2.ZERO
var lean := 0.
var fall := 0.
var wind := 0.
var reach := 0.
var ground := 0.
var angle := 0.
var board_angle := 0.
var board_x := 0.
var pose_index := 0


func _ready():
	sheet = atlas
	kind = get_parent().kind


func pose(actor, dt: float):
	_orient(actor)
	clock += dt
	var moving: bool = actor.velocity.length()>10. and actor.stagger_timer<=0. and not actor.dead
	if moving:
		stride = fmod(stride+dt*TAU*clampf(actor.velocity.length()/106.,.9,3.4),TAU)
	gait = move_toward(gait,1. if moving and actor.action=="" else 0.,dt*11.)
	fall = clampf(actor.state_timer/.45,0.,1.) if actor.dead else 0.
	var preparing: bool = actor.action=="windup"
	var active: bool = actor.action=="active"
	var t: float = actor.elapsed if active else 0.
	var u: float = t/actor.duration
	pose_index = 3 if preparing else (4 if active else 0)
	if pose_index==0 and moving: pose_index = 1 if cos(stride)>0. else 2
	pose_blend.transition("down" if actor.dead else (actor.action if actor.action!="" else "idle"),dt)
	wind = smoothstep(0.,1.,actor.elapsed/actor.windup) if preparing else 0.
	reach = 0.
	if active:
		var hold := .12
		match kind:
			"bouncer","skater","traffic_controller": hold = actor.duration*.73
			"welder": hold = .92
			"paramedic": hold = 1.84
			"graffiti_artist": hold = 1.62
			"magician": hold = 1.45
			"butcher":
				wind = 1.-smoothstep(.39,.54,t)
				hold = .61
			"conductor","marionettist":
				var beat := fmod(t,.42)
				wind = smoothstep(.19,.4,beat)
				reach = 1.-smoothstep(.05,.34,beat)
		if kind not in ["conductor","marionettist"]:
			reach = 1.-smoothstep(hold,minf(hold+.3,actor.duration),t)
			if kind=="butcher": reach *= 1.-wind
	ground = 0.
	board_angle = 0.
	if kind=="skater":
		ground = 6.+sin(clock*6.)*2.+75.*sin(PI*u)
		board_angle = -.12*wind+.24*sin(TAU*u)+.04*gait*cos(stride)
	var skate := kind in ["skater","courier"]
	var lift := gait*(1.-cos(2.*stride))*(1.2 if skate else 2.3)
	var bend := 8.*wind+lift+36.*fall
	if kind=="graffiti_artist": bend += 18.*reach
	if kind=="skater":
		bend += 5.+4.*wind
		board_x = 21.*(1.-wind*.17)
	var flinch := .19 if actor.stagger_timer>0. or actor.shake_timer>0. else 0.
	lean = forward.x*(.16*gait-.12*wind+.19*reach)-flinch-fall*1.4
	hips = Vector2(gait*side.x*sin(stride)*2.,-HIP_HEIGHT+bend-ground)
	neck = hips+Vector2(0,-TORSO_LENGTH).rotated(lean)+Vector2(0,1.5*sin(clock*3.4))
	palm = _rest(-1.)
	other = _rest(1.)
	angle = 0.
	_action(t,active)
	pose_blend.record(self,TRACKS,actor.facing)


func _shoulder(s: float) -> Vector2:
	return neck+_project(side*s*19.*build_width)+Vector2(0,10)


func _rest(s: float) -> Vector2:
	var swing := cos(stride)*gait*s
	return _shoulder(s)+_project(side*s*8.*build_width+forward*(8.-swing*22.))+Vector2(0,41.-gait*9.)


func _action(t: float, active: bool):
	var aim := _project(forward)
	var spread := _project(side)
	var thrust := _shoulder(-1.)+aim*53.
	var raised := _shoulder(-1.)-spread*27.-aim*7.+Vector2(0,-19)
	match kind:
		"bouncer":
			palm = neck+aim*(34.-wind*15.+reach*25.)-spread*36.+Vector2(0,25.-wind*8.-reach*9.)
			other -= aim*22.*reach
		"courier":
			palm = palm.lerp(raised-aim*12.,wind).lerp(thrust,reach)
			if not active: palm.y -= 8.
			angle = -.12-.34*wind
		"graffiti_artist":
			palm += Vector2(0,wind*(-34.+sin(clock*43.)*7.))+aim*reach*31.
			angle = .24+reach*1.12+wind*.22*sin(clock*43.)
		"paramedic","undertaker","locksmith","gambler":
			palm = palm.lerp(raised,wind).lerp(thrust,reach)
			other += aim*(wind*13.-reach*19.)
			angle = -.33-wind*.6+reach*1.72
		"butcher":
			other = other.lerp(_shoulder(1.)+aim*55.,wind if active else 0.)
			palm = palm.lerp(raised,wind).lerp(thrust+Vector2(0,18),reach)
			angle = .76+wind*.5-reach*2.95
		"skater":
			palm -= spread*22.+aim*32.*reach
			other += spread*24.+aim*34.*reach
			palm.y -= 13.+reach*17.
			other.y -= 16.+wind*16.
		"welder":
			palm = palm.lerp(thrust,reach)+Vector2(0,-wind*20.)
			angle = .47+reach*(.62+.45*sin(t*5.))
		"magician","marionettist","traffic_controller":
			var lift := wind*17.+reach*36.
			if kind=="marionettist": lift += 17.+sin(clock*6.)*3.
			var open := spread*(23.*reach-26.*wind)
			if kind=="magician": open.x = lerpf(open.x,24.,reach)
			palm += Vector2(0,-lift)-open+aim*reach*8.
			other += Vector2(0,-lift)+open+aim*reach*18.
			angle = (-.81+wind*1.64+.37*reach)*signf(side.x)
		"conductor":
			palm = palm.lerp(raised,wind).lerp(thrust,reach)
			angle = -.65-.48*wind+2.46*reach
			other += spread*13.+Vector2(0,-reach*24.)
		"tax_collector":
			palm += Vector2(0,-wind*19.).lerp(aim*39.-Vector2(0,24),reach)
			angle = -.08-.22*wind+.27*reach


func _draw_pose():
	var rear := view>=3
	if kind=="skater":
		_item(Vector2(0,-ground-7.),Vector2(109,22),Vector2(.5,.5),board_angle)
	if kind=="undertaker" and not rear: _coffin()
	_leg(1.)
	_leg(-1.)
	if view!=0: _arm(1.)
	if rear: _arm(-1.)
	var chest: Rect2 = torsos[view]
	var size := Vector2(coat_size.x*chest.size.x/torsos[0].size.x,coat_size.y)
	_part(chest,Vector2(chest.size.x*.5,0),neck-Vector2(0,10).rotated(lean),lean,size/chest.size)
	if view==0: _arm(1.)
	var face: Rect2 = heads[view]
	var hsize := Vector2(head_size.x*face.size.x/heads[0].size.x,head_size.y)
	var hinge := Vector2(.5,.95)
	if kind in ["courier","skater","conductor"] and view<=2: hinge.x += .11 if view==0 else .14
	_part(face,face.size*hinge,neck+Vector2(forward.x*3.,2.),lean*.56-.08*wind,hsize/face.size)
	if not rear: _arm(-1.)
	if kind=="undertaker" and rear: _coffin()


func _coffin():
	_item(neck-_project(forward*38.)+Vector2(0,-8),Vector2(78,156),Vector2(.5,.47),lean-.12)


func _item(at: Vector2, size: Vector2, pivot: Vector2, rotation_angle: float, tint:=Color.WHITE):
	_part(gear,gear.size*pivot,at,rotation_angle,size/gear.size,tint)


func _leg(s: float):
	var front := view==0 or view==4
	var phase := stride+(PI if s<0 else 0.)
	var lift := maxf(0.,-sin(phase))*gait
	var step := cos(phase)*gait*20.+s*(1.-gait)*forward.x*6.
	var boot_y := -15.-lift*13.-ground
	if kind=="courier":
		boot_y += lift*7.
		step *= .6
	var origin := hips+_project(side*s*11.*build_width)
	var foot := Vector2(0,boot_y)+_project(side*s*15.*build_width+forward*step)
	# Both shoes stay on the deck even when the actor turns or takes off.
	if kind=="skater":
		foot = Vector2(s*board_x,-30.).rotated(board_angle)+Vector2(0,-ground)
		lift = 0.
	var knee := origin.lerp(foot,.53)+_project(forward*(5.+lift*15.+wind*8.)+side*s*3.)-Vector2(0,4.*lift)
	var src := profile_leg
	if front:
		src = legs
		src.size.x = floorf(legs.size.x*.5)
		if s>0: src.position.x += src.size.x
	var tint := TINT if s>0 and not front else Color.WHITE
	var w := (30. if front else 39.)*build_width/src.size.x
	var x := src.size.x*(.5 if front else .39)
	var h := src.size.y
	var top := Rect2(src.position,Vector2(src.size.x,h*.51))
	var shin := Rect2(src.position+Vector2(0,h*.38),Vector2(src.size.x,h*.46))
	var boot := Rect2(src.position+Vector2(0,h*.71),Vector2(src.size.x,h*.29))
	_bone(top,Vector2(x,h*.08),Vector2(x,h*.45),origin,knee,w,tint)
	_bone(shin,Vector2(x,h*.07),Vector2(x,h*.4),knee,foot,w,tint)
	_part(boot,Vector2(x,h*.07),foot,board_angle+forward.x*lift*.31,Vector2(w,15./(h*.22)),tint)


func _arm(s: float):
	var start := _shoulder(s)
	var end := palm if s<0 else other
	# Bend out from the shoulder rather than compressing a forearm when
	# the wrist comes close to the chest during anticipation.
	var bend := maxf(0.,42.-start.distance_to(end))
	var elbow := start.lerp(end,.5)+_project(side*s*(6.+bend*.18)-forward*6.)+Vector2(0,bend*.52)
	# Keep a foreshortened forearm behind the glove when the hand reaches
	# toward the camera. The weapon and wrist still share one endpoint.
	var wrist_axis := end-elbow
	if (wind>0. or reach>0.) and wrist_axis.length_squared()<16.*16.:
		var fold := (1. if s<0. else -1.)*signf(side.x)
		var pole := Vector2(fold,-.5).normalized()
		if wrist_axis.length_squared()>1.: pole = wrist_axis.normalized()
		elbow = end-pole*16.
	var tint := TINT if s>0. and view not in [0,4] else Color.WHITE
	var w := .19*build_width*(-s if view in [0,4] else 1.)
	var h := arm.size.y
	var upper := Rect2(arm.position,Vector2(arm.size.x,h*.56))
	var lower := Rect2(arm.position+Vector2(0,h*.42),Vector2(arm.size.x,h*.58))
	_bone(upper,Vector2(arm_x.x,h*.14),Vector2(arm_x.y,h*.49),start,elbow,w,tint)
	_bone(lower,Vector2(arm_x.y,h*.07),Vector2(arm_x.z,h*.45),elbow,end,w,tint)
	if s<0: _weapon()
	elif kind=="traffic_controller":
		_item(other,Vector2(16,65),Vector2(.5,.83),-angle)
		# A green baton in the off hand, retaining the same grip as the red one.
		draw_set_transform(other*Vector2(mirror,1.),-angle*mirror)
		draw_line(Vector2(0,-45),Vector2(0,-17),Color("71f330"),12.,true)
		draw_circle(Vector2(0,-45),6.,Color("71f330"),true,-1,true)
		draw_line(Vector2(-2,-46),Vector2(-2,-19),Color("eaffe7"),4.,true)
		draw_set_transform(Vector2.ZERO)


func _weapon():
	match kind:
		"bouncer": _item(palm,Vector2(54,94),Vector2(.64,.47),-.08+reach*.16)
		"courier":
			if pose_index!=4: _item(palm,Vector2(37,32),Vector2(.5,.7),angle)
		"graffiti_artist": _item(palm,Vector2(19,40),Vector2(.5,.66),angle)
		"paramedic":
			if pose_index!=4: _item(palm,Vector2(39,34),Vector2(.5,.12),-.1)
		"gambler":
			if pose_index!=4: _item(palm,Vector2(48,31),Vector2(.5,.91),angle)
		"butcher": _item(palm,Vector2(28,63),Vector2(.63,.84),-angle)
		"welder": _item(palm,Vector2(33,54),Vector2(.36,.76),angle)
		"magician":
			if pose_index!=4: _item(palm,Vector2(30,31),Vector2(.55,.8),angle*.42)
		"conductor": _item(palm,Vector2(9,67),Vector2(.5,.88),angle)
		"tax_collector": _item(palm,Vector2(62,44),Vector2(.5,.08),angle)
		"locksmith": _item(palm,Vector2(42,91),Vector2(.5,.56),angle)
		"traffic_controller": _item(palm,Vector2(16,65),Vector2(.5,.83),angle)
		"marionettist": _item(palm,Vector2(39,29),Vector2(.5,.5),angle)
