extends "res://scripts/elite_rig.gd"
## Visuals only. Positions are relative to the feet in projected game pixels.
const HEAD := [Rect2(15,9,305,310),Rect2(332,7,303,313),Rect2(635,9,266,310),Rect2(905,7,291,313),Rect2(1210,8,311,312)]
const COAT := [Rect2(46,347,291,259),Rect2(378,346,264,262),Rect2(677,339,223,268),Rect2(930,343,247,265),Rect2(1216,347,279,261)]
const LEG := Rect2(52,641,197,373)
const BOOT := Rect2(290,640,195,374)
const ARM := Rect2(509,662,154,298)
const HAND := Rect2(722,737,170,224)
const CAST := Rect2(938,696,216,254)
const SHADES := Rect2(1188,765,316,126)
const PINK := Color("ff2699")
const CYAN := Color("21eeff")
const GOLD := Color("ffbe36")
const INK := Color("100919")
const COLORS := [PINK,CYAN,GOLD]
const ECHO_OFFSETS := [Vector2(-252,-24),Vector2(252,-24),Vector2(0,-150)]
const Pace = preload("res://scripts/pace.gd")
const VINYL_FLIGHT := 1.37 / Pace.PROJECTILE
const PULSE_SPEED := 437. * Pace.PROJECTILE
const VOLLEY := .39 + (1.36-.39) / Pace.PROJECTILE
const BASS_TRAVEL := .76 / Pace.PROJECTILE
const BASS_RADIUS := 465.
const LASER_COUNT := 4
const LASER_RADIUS := 362.
const SPOT_RADIUS := 105.

static func laser_direction(index: int, seconds: float) -> Vector2:
	return Vector2.RIGHT.rotated(index*PI/LASER_COUNT + maxf(0.,seconds-.8)*.85)

const LENGTH := {"idle":0., "walk":0., "vinyl":.43+VINYL_FLIGHT, "pulse":VOLLEY, "lasers":5.8,
	"bass":1.84+BASS_TRAVEL, "spotlight":5., "mirror":3 * VOLLEY, "blackout":4., "defeat":1.4}

var facing := "s"
var action := "idle"
var elapsed := 0.
var chest: Vector2
var beat: float
var fall: float
var dark: float
var copies: Array[Node2D] = []
var spotlight_target := Vector2.INF


func _ready() -> void:
	sheet = preload("res://art/prism/prism.png")


func play_action(move: String, direction: String) -> void:
	assert(move in LENGTH and direction in VIEWS)
	for echo in copies:
		echo.queue_free()
	copies.clear()
	action = move
	facing = direction
	elapsed = 0
	if move == "mirror":
		for i in ECHO_OFFSETS.size():
			var echo = get_script().new()
			add_child(echo)
			echo.show_behind_parent = true
			echo.set_process(false)
			echo.texture_filter = texture_filter
			copies.append(echo)
	queue_redraw()


func _process(dt: float) -> void:
	clock += dt
	elapsed += dt
	if LENGTH[action] > 0 and elapsed >= LENGTH[action] and action != "defeat":
		play_action("idle",facing)
	gait = move_toward(gait,float(action == "walk"),dt*8)
	stride += dt*9*gait
	for i in copies.size():
		var echo = copies[i]
		var spread := _window(0,.46,LENGTH.mirror-.45,LENGTH.mirror)
		echo.position = ECHO_OFFSETS[i]*spread
		echo.modulate = Color([CYAN,PINK,GOLD][i],spread*(.52+.19*sin(clock*24+i)))
		echo.clock = clock
		echo.facing = facing
		echo.action = "pulse"
		echo.elapsed = fmod(elapsed,VOLLEY)
		echo.pose_blend.record(echo,POSE_TRACKS,echo.action+facing)
	pose_blend.record(self,POSE_TRACKS,action+facing)


func _window(a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,elapsed)*(1-smoothstep(c,d,elapsed))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"elapsed"]

func _draw_pose() -> void:
	_orient(self)
	beat = pow(.5+.5*cos(clock*TAU*2),3)
	fall = smoothstep(.1,.91,elapsed) if action == "defeat" else 0.
	dark = _window(.1,.6,3.65,4) if action == "blackout" else 0.
	var bob := beat*4-absf(sin(stride))*gait*8
	chest = Vector2(4*sin(clock*TAU),-124+bob+48*fall)+_weight_shift(action,elapsed,6.)
	_floor_fx()
	_oval(Vector2.ZERO,56,Color(0,0,0,.4))
	for s in [1.,-1.]:
		var step: float = s*sin(stride)*gait
		var foot := _project(side*s*28+forward*step*33)-Vector2(0,maxf(0,s*cos(stride))*gait*19)
		foot += Vector2(s*25,14)*fall
		var leg := LEG if view in [0,4] else BOOT
		_bone(leg,Vector2(83,37),Vector2(93,363),chest+Vector2(0,34)+_project(side*s*21),foot,.294,Color.WHITE)
	if view > 0:
		_arm(1.)
	if view >= 3:
		_head()
	var jacket: Rect2 = COAT[view]
	_part(jacket,jacket.size*.5,chest,.04*sin(clock*TAU),Vector2.ONE*.374)
	if view == 0:
		_arm(1.)
	_arm(-1.)
	if view < 3:
		_head()


func _head() -> void:
	var head: Rect2 = HEAD[view]
	var pivot: Vector2 = [Vector2(177,292),Vector2(205,292),Vector2(171,292),Vector2(182,292),Vector2(153,292)][view]
	var neck := chest+Vector2(0,-28+fall*21)+_project(forward*10)
	var angle := .052*sin(clock*TAU)+.055*beat+.48*fall
	_part(head,pivot,neck,angle,Vector2.ONE*.382,Color.WHITE * (1.+dark*(.26+beat*.52)))
	if view > 2:
		return
	var pos := neck+Vector2([0.,18.,28.][view],-56+dark*34).rotated(angle)
	var ratio := Vector2([.202,.17,.091][view],.217)
	_part(SHADES,SHADES.size*.5,pos,angle,ratio)
	draw_set_transform(pos*Vector2(mirror,1),angle*mirror,ratio*Vector2(mirror,1))
	for i in 10:
		var bars := 1+int((sin(clock*13+i*1.7)+1)*1.15+beat)
		for j in bars:
			draw_rect(Rect2(-121+int(i/5)*148+i%5*18,15-13*j,15,10),PINK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _arm(s: float) -> void:
	var mixing := s*mirror < 0
	var shoulder := chest+_project(side*40*s)+Vector2(0,-15)
	var deck := chest+_project(side*84*s+forward*30)+Vector2(0,31+sin(clock*4+s)*5)
	var lift := 0.
	if action == "bass":
		lift = _window(0,.4,.46,.65) + _window(.78,1.06,1.1,1.28) + _window(1.39,1.7,1.74,1.91)
	elif action in ["lasers","blackout"]:
		lift = _window(0,.4,LENGTH[action]-.35,LENGTH[action])
	var casting: bool = (not mixing or lift > .4) and fall < .4
	var wrist := deck+Vector2(9*sin(clock*7),-27)
	if not mixing:
		wrist = shoulder+Vector2(s*49,-5+sin(clock*5)*7)
		if action in ["pulse","mirror"]:
			var t := fmod(elapsed,VOLLEY)
			wrist += _project(forward)*45*smoothstep(.2,.39,t)*(1-smoothstep(.5,.89,t))
			_pulse(wrist,t)
		elif action == "spotlight":
			wrist.y -= 46*_window(0,.42,3,3.5)
		elif action == "idle":
			_crystal((wrist+Vector2(18*s,-63))*Vector2(mirror,1),12,PINK)
	elif action == "vinyl":
		wrist += _project(forward)*48*_window(.12,.35,.47,.95)
		var t := clampf((elapsed-.29)/VINYL_FLIGHT,0,1)
		deck += _project(forward)*sin(t*PI)*385+Vector2(0,-sin(t*PI)*101)
	wrist = wrist.lerp(shoulder+Vector2(s*51,-54),lift)
	wrist = wrist.lerp(shoulder+Vector2(s*54,68),fall)
	var color := CYAN if mixing else PINK
	if view >= 3:
		_record(deck,color)
	_bone(ARM,Vector2(75,61),Vector2(75,257),shoulder,wrist,.33,Color.WHITE)
	if view < 3:
		_record(deck,color)
	if casting:
		_part(CAST,Vector2(70,205),wrist,.08*sin(clock*8)*s,Vector2(.198*s,.198))
	else:
		_part(HAND,Vector2(85,36),wrist,.1*sin(clock*7),Vector2.ONE*.187)


func _oval(at: Vector2, radius: float, color: Color, width := -1.) -> void:
	draw_set_transform(at,0,Vector2(1,.48))
	draw_circle(Vector2.ZERO,radius,color,width < 0,width,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _record(at: Vector2, color: Color) -> void:
	var p := at*Vector2(mirror,1)
	_oval(p+Vector2(0,6),39,INK)
	_oval(p+Vector2(0,5),35,color)
	_oval(p,38,INK)
	_oval(p,34,Color("c79799"))
	_oval(p,31,Color("25182b"))
	draw_set_transform(p,0,Vector2(1,.46))
	var spin := clock*8+elapsed*12 if action in ["bass","vinyl"] else clock*4
	for r in [17,22,27]:
		draw_arc(Vector2.ZERO,r,spin,spin+5,28,Color("58384a"),2,true)
	draw_circle(Vector2.ZERO,12+beat*dark*6,color)
	draw_circle(Vector2.ZERO,4,INK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _crystal(at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for v in [Vector2.UP*1.5,Vector2.RIGHT,Vector2.DOWN*1.5,Vector2.LEFT]:
		points.append(at+v.rotated(.24*sin(clock*4))*size)
	for i in 4:
		draw_colored_polygon(PackedVector2Array([points[i],points[i-1],at]),color.lerp(Color.WHITE,i*.23))
	points.append(points[0])
	draw_polyline(points,INK,3,true)


func _beam(a: Vector2,b: Vector2,color: Color, strength: float) -> void:
	draw_line(a,b,Color(color,.2),16*strength,true)
	draw_line(a,b,color,5*strength,true)
	draw_line(a,b,Color.WHITE,1.6*strength,true)


func _pulse(wrist: Vector2, t: float) -> void:
	if t < .39:
		_crystal((wrist+Vector2(0,-49))*Vector2(mirror,1),7+t*22,GOLD)
		return
	var start := (wrist+Vector2(0,-49))*Vector2(mirror,1)
	for i in 3:
		var dir := _project(forward.rotated((i-1)*.48))*Vector2(mirror,1)
		var end := start+dir*(t-.39)*PULSE_SPEED
		_beam(end-dir*59,end,COLORS[i],1)
		_crystal(end,11,COLORS[i])


func _floor_fx() -> void:
	match action:
		"bass":
			for i in 3:
				var t := (elapsed-.58-i*.63)/BASS_TRAVEL
				if t > 0 and t < 1:
					_oval(Vector2.ZERO,t*BASS_RADIUS,Color(COLORS[i],1-t*t),9+i*4)
					_oval(Vector2.ZERO,t*BASS_RADIUS,Color(Color.WHITE,1-t),3)
		"lasers":
			for i in LASER_COUNT:
				var end := _project(laser_direction(i,elapsed)*LASER_RADIUS)
				var color: Color = COLORS[i] if i < COLORS.size() else Color("b277ff")
				var strength := .18 if elapsed < .8 else 1.+beat*.5
				_beam(-end,end,color,strength)
				for s in [-1,1]:
					_crystal(end*s,15,color)
		"spotlight":
			var focus := _project(forward*285)*Vector2(mirror,1)
			focus.x += 82*sin(minf(3,elapsed)*PI)
			if spotlight_target != Vector2.INF:
				focus = spotlight_target
			var intensity := _window(3.3,3.5,3.68,4.1)
			_oval(focus,SPOT_RADIUS,Color(GOLD,.14 if elapsed < 3.5 else .52))
			_oval(focus,SPOT_RADIUS,GOLD,4)
			if elapsed < 3.5:
				_oval(focus,SPOT_RADIUS*(1-elapsed/3.5),Color.WHITE,2)
			draw_colored_polygon(PackedVector2Array([focus+Vector2(-SPOT_RADIUS,0),focus+Vector2(-25,-540),
				focus+Vector2(25,-540),focus+Vector2(SPOT_RADIUS,0)]),Color(GOLD,.13+.78*intensity))
		"blackout":
			for x in range(-5,6):
				for y in range(-5,6):
					var p := Vector2((x-y)*49,(x+y)*23)
					var phase := posmod(x+y-int(elapsed*4),4)
					var tint := Color(COLORS[posmod(x-y,3)],dark*(.62 if phase == 0 else .095))
					draw_colored_polygon(PackedVector2Array([p+Vector2(-46,0),p+Vector2(0,-21),
						p+Vector2(46,0),p+Vector2(0,21)]),tint)
