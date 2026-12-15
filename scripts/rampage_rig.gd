extends "res://scripts/elite_rig.gd"
## Visual scene. The caller controls world movement and ability timing.
const HEAD := [Rect2(40,4,275,304),Rect2(355,6,265,302),Rect2(640,5,271,299),Rect2(936,7,269,293),Rect2(1239,4,267,292)]
const BODY := [Rect2(12,331,330,329),Rect2(348,327,298,332),Rect2(659,325,223,334),Rect2(902,325,288,334),Rect2(1206,326,323,334)]
const UPPER := Rect2(42,671,232,337)
const FIST := Rect2(305,672,235,345)
const PORT := Rect2(601,662,288,351)
const LEG := Rect2(954,682,197,324)
const BOOT := Rect2(1224,687,240,317)
const INK := Color("130915")
const BLUE := Color("00cfff")
const ORANGE := Color("ff9307")
const RED := Color("ff163d")
const LENGTH := {"idle":0., "walk":0., "slam":1.48, "shield":2.4, "overdrive":2., "punch":2.16, "defeat":1.2}

var action := "idle"
var facing := "s"
var elapsed := 0.0
var chest: Vector2
var impact: float
var charge: float
var boost: float
var fall: float


func _ready() -> void:
	sheet = preload("res://art/rampage/rampage.png")


func play_action(move: String, direction: String) -> void:
	assert(move in LENGTH and direction in VIEWS)
	action = move
	facing = direction
	elapsed = 0
	queue_redraw()


func _process(dt: float) -> void:
	clock += dt
	elapsed += dt
	var duration: float = LENGTH[action]
	if duration > 0 and elapsed >= duration and action != "defeat":
		play_action("idle",facing)
	gait = move_toward(gait, float(action in ["walk","overdrive"]),dt*7)
	stride += dt * (14 if action == "overdrive" else 7) * gait
	pose_blend.record(self,POSE_TRACKS,action+facing)


func _pulse(start: float, peak: float, release: float, end: float) -> float:
	return smoothstep(start,peak,elapsed)*(1-smoothstep(release,end,elapsed))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"elapsed"]

func _draw_pose() -> void:
	_orient(self)
	fall = smoothstep(.12,.78,elapsed) if action == "defeat" else 0.
	boost = _pulse(0,.28,1.73,2) if action == "overdrive" else 0.
	impact = _pulse(.55,.72,.86,1.42) if action == "slam" else 0.
	charge = _pulse(.05,1.06,1.08,1.28) if action == "punch" else 0.
	var wind := _pulse(0,.48,.55,.72) if action == "slam" else 0.
	var thrust := _pulse(1.05,1.24,1.4,2.04) if action == "punch" else 0.
	var guard := _pulse(0,.27,2,2.4) if action == "shield" else 0.
	var rise := sin(clock*3)*3 + absf(sin(stride))*gait*11 + 15*wind - 32*impact - 12*boost
	chest = Vector2(0,-159-rise+83*fall)+_weight_shift(action,elapsed,11.)+_project(forward)*(impact*37+boost*28+thrust*40-charge*14)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.31))
	draw_circle(Vector2.ZERO,113,Color(0,0,0,.42))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if impact > 0:
		_wave(_project(forward*145+side*mirror*57),elapsed-.72,Color("ff42ae"))
	if boost > 0:
		for j in 9:
			var tip := chest + Vector2(0,j*17-78) - _project(forward)*(62+fmod(clock*320+j*31,90))
			draw_line(tip*Vector2(mirror,1),(tip-_project(forward)*80*boost)*Vector2(mirror,1),Color(ORANGE,boost*.7),3,true)
	if view > 2:
		_barrier(guard)
	for s in [1.,-1.]:
		var step: float = sin(stride)*s*gait
		var foot := _project(side*42*s+forward*step*45) + Vector2(0,-maxf(0,cos(stride)*s)*gait*22)
		var leg := LEG if view in [0,4] else BOOT
		_part(leg,Vector2(leg.size.x*.46,leg.size.y-9),foot,-step*.15,Vector2(.39,.4-.17*fall),Color.WHITE)
	if view < 3:
		_pack(guard)
	if view > 2:
		_head()
	if view in [1,2,3]:
		_arm(1.,wind,thrust)
	var body: Rect2 = BODY[view]
	_part(body,body.size*Vector2(.5,.41),chest,.08*charge-.12*thrust,Vector2(.61,.57-.19*fall))
	if view >= 3:
		_pack(guard)
	if view in [0,4]:
		_arm(1.,wind,thrust)
	_arm(-1.,wind,thrust)
	if view < 3:
		_head()
	if view <= 2:
		_barrier(guard)


func _head() -> void:
	var head: Rect2 = HEAD[view]
	var neck := chest+_project(forward*65)+Vector2(0,-79+impact*14+fall*45)
	_part(head,head.size*.5,neck,.08*sin(stride)*gait+.3*fall-.12*charge,Vector2.ONE*.41)


func _arm(s: float, wind: float, thrust: float) -> void:
	var mech := s*mirror < 0
	var swing := -sin(stride)*s*gait
	var joint := chest+_project(side*79*s)+Vector2(0,-22)
	var elbow := joint+_project(side*32*s+forward*swing*37)+Vector2(0,70)
	var hand := elbow+_project(forward*(30+40*swing)+side*s*8)+Vector2(0,99-27*absf(swing))
	var angle := .14*s-.29*swing
	if mech:
		elbow += _project(forward)*(-63*charge+101*thrust)+Vector2(0,-38*charge-50*thrust)
		hand += _project(forward)*(-45*charge+254*thrust)+Vector2(0,-119*charge-216*thrust)
		angle -= forward.x*(1.12*charge+1.48*thrust)
	else:
		elbow += Vector2(27*s,-119)*wind+_project(forward)*53*impact
		hand += Vector2(68*s,-254)*wind
		hand = hand.lerp(_project(forward*145+side*s*57),impact)
		angle += -s*2.54*wind-.64*impact*forward.x
	elbow.y = minf(elbow.y,-52.)
	hand.y = minf(hand.y,24.)
	var size := .463 if mech else .406
	var piece := PORT if mech else FIST
	var anchor := Vector2(147,318) if mech else Vector2(122,324)
	var wrist := hand-Vector2(0,99 if mech else 92).rotated(angle)
	elbow = wrist + (elbow-wrist).limit_length(18)
	_bone(UPPER,Vector2(130,85),Vector2(71,275),joint,elbow,.46,Color.WHITE)
	_part(piece,anchor,hand,angle,Vector2.ONE*size)
	if mech and action == "punch":
		var port := (hand+Vector2(17,-207).rotated(angle)*size)*Vector2(mirror,1)
		_light(port,RED,charge+thrust,77)
		draw_circle(port,15*charge,Color.WHITE)
		_wave(port,elapsed-1.22,RED,false)


func _light(at: Vector2, color: Color, power: float, radius: float) -> void:
	if power <= 0:
		return
	for i in range(32,0,-1):
		draw_circle(at,radius*i/32.,Color(color,.055*power))


func _pack(guard: float) -> void:
	var base := chest-_project(forward*64)+Vector2(0,-22+25*fall)
	for s in [1.,-1.]:
		var blue: bool = s*mirror < 0
		var liquid := BLUE if blue else ORANGE
		var power := guard if blue else boost
		var at := (base+_project(side*43*s))*Vector2(mirror,1)
		draw_set_transform(at,.21*s*mirror*side.x-.13*forward.x*mirror,Vector2(1,.76))
		draw_rect(Rect2(-28,-10,56,54),INK)
		draw_rect(Rect2(-22,-7,44,44),Color("503145"))
		_light(Vector2(0,-72),liquid,power,92)
		draw_rect(Rect2(-29,-95,58,94),INK)
		draw_rect(Rect2(-24,-94,48,88),Color("0061ed") if blue else Color("ea5000"))
		draw_rect(Rect2(-20,-89,38,77),liquid)
		for j in 4:
			draw_circle(Vector2(8*sin(j*4.),-19-fmod(clock*(17+power*40)+j*17,64)),4+j%2,Color(1,1,1,.55))
		draw_line(Vector2(16,-89),Vector2(16,-20),Color.WHITE,4)
		for y in [-100,-8]:
			draw_line(Vector2(-34,y),Vector2(34,y),INK,27)
			draw_line(Vector2(-29,y),Vector2(29,y),Color("583548"),17)
			draw_line(Vector2(-27,y-7),Vector2(23,y-7),Color("b47787"),3)
			draw_circle(Vector2(19,y),5,INK)
			draw_circle(Vector2(19,y),3,Color("956070"))
		_light(Vector2(0,-55),liquid,power,63)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _barrier(amount: float) -> void:
	if amount <= 0:
		return
	var edge := PackedVector2Array()
	for j in 25:
		var v := forward.rotated((j-12)*.102*amount)
		edge.append((_project(v*193)+Vector2(0,-130))*Vector2(mirror,1))
	var h := Vector2(0,106*amount)
	for j in 24:
		var a := edge[j]
		var b := edge[j+1]
		# Edge-on panels collapse to a vertical line in the isometric view.
		if absf(a.x-b.x) > .01 and h.y > .01:
			draw_colored_polygon(PackedVector2Array([a-h,b-h,b+h,a+h]),Color(BLUE,.21))
		for d in [-1,1]:
			draw_line(a+h*d,b+h*d,BLUE,6,true)
			draw_line(a+h*d,b+h*d,Color.WHITE,2,true)
		if j%4 == 0:
			draw_line(a-h,a+h,Color(BLUE,.7),2,true)
	draw_line(edge[-1]-h,edge[-1]+h,BLUE,4,true)


func _wave(at: Vector2, age: float, color: Color, ground := true) -> void:
	if age < 0 or age > .46:
		return
	var t := age/.46
	draw_set_transform(at*Vector2(mirror if ground else 1.,1),0,Vector2(1,.48 if ground else 1.))
	for i in 2:
		draw_arc(Vector2.ZERO,(18+131*t)*(1-i*.23),0,TAU,64,Color(color,1-t),8*(1-t),true)
	for j in 15:
		var v := Vector2.RIGHT.rotated(j*TAU/15)
		draw_line(v*(32+t*112),v*(62+t*117),Color(1,.85,.92,1-t),3,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
