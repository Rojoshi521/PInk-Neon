extends "res://scripts/elite_rig.gd"
## Articulated boss visuals. World movement and hit detection belong to the encounter.
const HEAD := [Rect2(40,5,263,275),Rect2(361,7,259,272),Rect2(659,5,264,275),Rect2(957,10,248,270),Rect2(1242,7,271,274)]
const BODY := [Rect2(45,329,249,235),Rect2(324,329,265,235),Rect2(611,331,297,231),Rect2(939,330,271,234),Rect2(1258,329,249,235)]
const FRONT := Rect2(515,609,224,361)
const REAR := Rect2(798,604,284,366)
const WING := Rect2(22,591,420,393)
const TAIL := Rect2(1151,599,321,361)
const PINK := Color("ff299d")
const INK := Color("160e1b")
const SPECTRUM := [Color("ff2447"),Color("ff9624"),Color("45ff82"),Color("2aaaff"),Color("c559ff")]
const MORTAR_FLIGHT := .78 / preload("res://scripts/pace.gd").PROJECTILE
const MORTAR_IMPACT := .27 + MORTAR_FLIGHT
const LENGTH := {"idle":0., "walk":0., "flight":0., "bite":1., "mortar":2.25,
	"sweep":1.32, "breath":4.3, "dive":3.6, "nest":2., "siphon":2.6,
	"meltdown":6., "defeat":1.4}

var action := "idle"
var facing := "s"
var elapsed := 0.
var body: Vector2
var air: float
var fall: float
var snap: float
var sweep: float
var charge: float
var heat: float
var rotation_step := 0
var cycle: Color
var siphon_target := Vector2.INF


func _ready() -> void:
	sheet = preload("res://art/rgb01/rgb01.png")


func play_action(move: String, direction: String) -> void:
	assert(move in LENGTH and direction in VIEWS)
	facing = direction
	action = move
	elapsed = 0.
	queue_redraw()


func _process(dt: float) -> void:
	var air_target := float(action=="flight")
	flight = move_toward(flight,air_target,dt*5.)
	clock += dt
	elapsed += dt
	if LENGTH[action] > 0 and elapsed >= LENGTH[action] and action != "defeat":
		play_action("idle",facing)
	gait = move_toward(gait,float(action == "walk"),dt*8)
	stride += dt*gait*10
	pose_blend.record(self,POSE_TRACKS,action+facing)


func _window(a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,elapsed)*(1.-smoothstep(c,d,elapsed))


func _screen(v: Vector2) -> Vector2:
	return v*Vector2(mirror,1)


var flight := 0.
const POSE_TRACKS := [&"flight",&"clock",&"stride",&"gait",&"elapsed"]

func _draw_pose() -> void:
	var original := facing
	rotation_step = 0
	if action == "meltdown":
		var directions := ["s","se","e","ne","n","nw","w","sw"]
		rotation_step = roundi(clampf((elapsed-.55)/2.45,0,1)*8)
		facing = directions[(directions.find(original)+rotation_step)%8]
	_orient(self)
	facing = original
	cycle = SPECTRUM[int(clock*7)%5]
	heat = _window(0,.55,2.9,3.2) if action == "meltdown" else 0.
	fall = smoothstep(.15,.88,elapsed) if action == "defeat" else 0.
	if action == "meltdown":
		fall = _window(3,3.42,5.5,6)
	charge = _window(0,2,3.95,4.25) if action == "breath" else heat
	snap = _window(.21,.38,.46,.9) if action == "bite" else 0.
	sweep = _window(.24,.71,.75,1.3) if action == "sweep" else 0.
	air = smoothstep(0.,1.,flight)
	if action == "dive":
		air = maxf(air,_window(0,.32,3.25,3.6)*(.57+.43*cos(elapsed*TAU/1.2)))
	var bob := sin(clock*3)*3-absf(sin(stride))*gait*7+air*(sin(clock*13)*7-78)
	body = Vector2(0,-89+bob+43*fall)+_weight_shift(action,elapsed,8.)+_project(forward)*snap*47
	_ring(Vector2.ZERO,103-30*air,Color(0,0,0,.39))
	_floor_fx()
	if view >= 3:
		_head()
	if view <= 2:
		_tail()
	_wing(1.)
	if view == 0:
		_wing(-1.)
	if view != 0:
		_legs(1.)
	var torso: Rect2 = BODY[view]
	_part(torso,torso.size*.5,body,-.12*snap+.11*fall,Vector2(.61,.57))
	if view == 0:
		_legs(1.)
	_legs(-1.)
	if view > 0:
		_wing(-1.)
	if view >= 3:
		_tail()
	if view <= 2:
		_head()
	if action == "siphon":
		var end := _screen(body+Vector2(29,-41))
		var start := _screen(Vector2(-293,-125)) if siphon_target == Vector2.INF else siphon_target
		_ray(start,end,Color("59f9ff"),4)
		for j in 6:
			_glow(start.lerp(end,fmod(elapsed*1.3+j/6.,1.)),8,Color("59f9ff"))


func _legs(s: float) -> void:
	for f in [-1.,1.]:
		var front: bool = f > 0
		var part := FRONT if front else REAR
		var hip := body+_project(side*46*s+forward*49*f)+Vector2(0,4)
		var step: float = sin(stride)*s*f*gait
		var foot := _project(side*s*(43 if front else 68)+forward*(f*52+step*31+snap*36))
		foot.y -= maxf(0,cos(stride)*s*f)*gait*22
		foot = foot.lerp(hip+Vector2(-23,61),air)
		foot.x += s*22*fall
		var a := Vector2(80,65) if front else Vector2(145,75)
		var b := Vector2(109,339) if front else Vector2(155,342)
		var width := -.304 if s > 0 and view in [0,4] else .304
		_bone(part,a,b,hip,foot,width,Color.WHITE)


func _wing(s: float) -> void:
	var hinge := body+_project(side*39*s-forward*21)+Vector2(0,-28)
	var flap := sin(clock*3)*.08+sin(clock*13)*air*.58
	var breadth := .374-.083*forward.x
	var tint := Color.WHITE.lerp(cycle,heat*.76)
	_part(WING,Vector2(354,367),hinge,s*(.12+flap+fall*.84-charge*.14),
		Vector2(-s*breadth,.405+.04*charge),tint)


func _tail() -> void:
	var root := body-_project(forward)*59+Vector2(-45*absf(forward.y),23)
	var angle := sin(clock*3)*.17+.32*air
	if action == "nest":
		angle += .55*_window(0,.38,.5,.77)-.64*_window(.52,.75,.92,1.54)
	_part(TAIL,Vector2(287,283),root,angle,Vector2(.395*(1-2*sweep),.36))


func _head() -> void:
	var head: Rect2 = HEAD[view]
	var at := body+_project(forward)*(64+snap*37)+Vector2(0,-111-25*maxf(0,forward.y)*(1-fall)+fall*35+snap*27)
	var open := maxf(charge,_window(.04,.2,.32,.4) if action == "bite" else 0.)
	if action == "mortar":
		open = _window(0,.22,.93,1.12)
	var collar := _screen(body+_project(forward*62)+Vector2(0,-80))
	if view <= 2:
		draw_line(collar-Vector2(0,16),_screen(at),INK,45,true)
		draw_line(collar-Vector2(0,16),_screen(at),Color("614e5b"),36,true)
		if charge > 0:
			_glow(collar,charge*21,cycle)
	var angle := .038*sin(clock*3)+fall*.33-open*.13
	var mouth := at+Vector2([0.,40.,62.,56.,0.][view],39).rotated(angle)
	if view < 3 and open > .01:
		var jaw := mouth+Vector2(-8,open*22)
		draw_line(_screen(mouth-Vector2(15,5)),_screen(jaw),INK,38,true)
		draw_line(_screen(jaw-Vector2(19,0)),_screen(jaw+Vector2(14,0)),INK,13,true)
		draw_line(_screen(jaw-Vector2(18,0)),_screen(jaw+Vector2(13,0)),Color("bfa6af"),7,true)
	_part(head,head.size*.5,at,angle,Vector2.ONE*.538)
	mouth.y += 12*open
	if open > 0:
		_glow(_screen(mouth),open*22,cycle if charge > 0 else PINK)
	if action == "mortar":
		_mortar(mouth)
	if charge > 0:
		_breath(mouth)


func _ring(p: Vector2, radius: float, color: Color, width := -1.) -> void:
	draw_set_transform(p,0,Vector2(1,.42))
	draw_circle(Vector2.ZERO,radius,color,width < 0,width,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _glow(p: Vector2, radius: float, color: Color) -> void:
	for j in range(8,0,-1):
		draw_circle(p,radius*j*.24,Color(color,.1))
	draw_circle(p,radius*.66,color)
	draw_circle(p,radius*.33,Color.WHITE)


func _ray(a: Vector2,b: Vector2,color: Color,width: float) -> void:
	draw_line(a,b,Color(color,.18),width*2.4,true)
	draw_line(a,b,color,width,true)
	draw_line(a,b,Color(1,1,1,.7),width*.18,true)


func _breath(mouth: Vector2) -> void:
	var t := (elapsed-2.)/2. if action == "breath" else (elapsed-.55)/2.45
	if t <= 0 or t >= 1:
		return
	var arc := lerpf(-PI/3,PI/3,t) if action == "breath" else (TAU*t-rotation_step*PI/4)*mirror
	var dir := forward.rotated(arc)
	var dist := 390.*minf(1,minf(t,1-t)*9)
	for i in 5:
		var target := _project(dir.rotated(.094*(i-2)))*dist
		var end := mouth+target+Vector2(0,-mouth.y)*dist/390.
		_ray(_screen(mouth),_screen(end),SPECTRUM[i],16)
		_glow(_screen(end),14+sin(clock*25+i)*3,SPECTRUM[i])


func _mortar(mouth: Vector2) -> void:
	for j in 3:
		var t := (elapsed-.27-j*.29)/MORTAR_FLIGHT
		if t < 0:
			continue
		var target := _project(forward.rotated((j-1)*.46))*306
		if t <= 1:
			var p := mouth.lerp(target,t)-Vector2(0,428*t*(1-t))
			_glow(_screen(p),22,PINK)
		else:
			_ring(_screen(target),49,Color(PINK,.48))
			_ring(_screen(target),49,PINK,3)


func _floor_fx() -> void:
	if action == "nest":
		for i in 5:
			var size := 31*_window(.7+i*.07,1.12+i*.07,1.8,2)
			# Skip subpixel crystals at the endpoints of the growth animation.
			if size < .1:
				continue
			var at := _project(Vector2.RIGHT.rotated(TAU*i/5+.32))*258
			_ring(at,size*1.75,Color(SPECTRUM[i],.3))
			var top := at-Vector2(0,size*2.65)
			var left := at-Vector2(size,size)
			var right := at+Vector2(size,-size)
			draw_colored_polygon(PackedVector2Array([at,left,top,right]),SPECTRUM[i])
			draw_colored_polygon(PackedVector2Array([at,left,top]),Color(1,1,1,.53))
			draw_polyline(PackedVector2Array([at,left,top,right,at]),INK,4,true)
	if action == "sweep":
		var t := smoothstep(.22,1.04,elapsed)
		if t > 0 and t < 1:
			draw_set_transform(Vector2.ZERO,0,Vector2(mirror,.45))
			draw_arc(Vector2.ZERO,203,TAU*t-2,TAU*t,46,PINK,15,true)
			draw_arc(Vector2.ZERO,203,TAU*t-2,TAU*t,46,Color.WHITE,3,true)
			_glow(Vector2.RIGHT.rotated(TAU*t)*203,22,PINK)
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if action == "dive":
		var t := fmod(elapsed,1.2)/1.2
		var lane := _screen(_project(forward))*390
		if t < .32:
			draw_line(-lane,lane,Color(PINK,.7),3,true)
		else:
			_ray(Vector2.ZERO,-lane,PINK,21*(1-t))
