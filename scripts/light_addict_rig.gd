extends "res://scripts/elite_rig.gd"
## Articulated in local game pixels. The actor moves the root with elevation and hit shake.
const ATLAS := preload("res://art/light_addict/prism_rig.png")
const HEADS := [Rect2(23,4,325,263),Rect2(350,4,300,263),Rect2(655,4,278,263),
	Rect2(948,4,272,263),Rect2(1226,4,296,263)]
const BODY := [Rect2(76,293,230,276),Rect2(397,293,212,276),Rect2(710,293,157,276),
	Rect2(969,293,195,276),Rect2(1258,293,236,276)]
const VISOR := [Vector2(0,7),Vector2(16,7),Vector2(30,5),Vector2(29,-3),Vector2(0,-17)]
const TUBES := [Color("ff438d"),Color("ff5342"),Color("ffbb3c"),Color("92ff46"),Color("49efff"),Color("b974ff")]
const INK := Color("150f19")
var hips := Vector2.ZERO
var neck := Vector2.ZERO
var helmet := Vector2(0,-179)
var tilt := 0.0
var brace := 0.0
var kick := 0.0
var summon := 0.0
var charge := 0.0
var collapse := 0.0
var flares := []
var emitter := Vector2(0,-175)


func _init() -> void:
	sheet = ATLAS


func pulse(colour: Color) -> void:
	flares.append([colour,0.0])


func pose(actor: Node, dt: float) -> void:
	clock += dt
	for f in flares:
		f[1] += dt
	while not flares.is_empty() and flares.front()[1] > .5:
		flares.pop_front()
	_orient(actor)
	var speed: float = actor.velocity.length()
	var moving: bool = actor.anim_action in ["walk","run"] and speed > 1 and not actor.dead
	gait = move_toward(gait,1.0 if moving else 0.0,dt*9)
	if moving:
		stride = fmod(stride + dt * clampf(speed / 124.0, .9, 3.1) * TAU, TAU)
	var t: float = actor._move_t
	var attack: bool = actor._move == "attack"
	var cast: bool = actor._move == "ability"
	var after: float = t - actor.fire_time
	brace = smoothstep(0,.4,t) * (1.0-smoothstep(.28,.93,after)) if attack else 0.0
	kick = (1.0-smoothstep(0,.32,after)) if attack and after >= 0 else 0.0
	charge = smoothstep(0,actor.fire_time,t) if attack and after < 0 else 0.0
	summon = smoothstep(.04,actor.buffs_time,t) * (1.0-smoothstep(actor._move_len-.4,actor._move_len,t)) if cast else 0.0
	collapse = minf(1,collapse + dt*2.5) if actor.dead else 0.0
	var breath := sin(clock*3.3)
	var sway := sin(stride)*gait
	var lean := gait*13 + brace*14 - kick*21 - summon*5
	hips = Vector2(side.x*sway*3, -92 + gait*(7+5*cos(stride*2)) + brace*12 - summon*3 + collapse*62)
	neck = hips + Vector2(forward.x*lean - collapse*43,-56 + breath*1.9 + forward.y*lean*.32 + collapse*49)
	tilt = forward.x*(.14*brace-.24*kick+.07*gait-.14*summon) - collapse*1.4
	helmet = neck + Vector2(0,-28).rotated(tilt) + Vector2(0,breath + 3*brace - kick*5)
	emitter = (helmet + VISOR[view].rotated(tilt)) * Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float, far: bool) -> void:
	var phase := stride + (PI if s < 0 else 0.0)
	var swing := maxf(0,-sin(phase))*gait
	var reach := (cos(phase)*gait*30 + (1-gait)*(s*5 - brace*s*14))
	var hip := hips + _project(side*s*10)
	var foot := _project(side*s*(13+brace*6)+forward*reach) + Vector2(0,-18-swing*25)
	var knee := hip.lerp(foot,.52) + _project(forward*(6 + swing*27 + brace*11)+side*s*3)
	knee.y -= swing*10
	var tint := Color(.73,.71,.84) if far else Color.WHITE
	# Individual front and rear pant legs and the near-side profile boot.
	var x := 640 if s < 0 else 730
	var w := 90 if s < 0 else 88
	var cx := 54 if s < 0 else 33
	if view in [1,2,3]:
		x = 1112
		w = 159
		cx = 58
	elif view == 4:
		x = 1329 if s > 0 else 1416
		w = 87
		cx = 50 if s > 0 else 34
	var width := .306 if w < 100 else .224
	_bone(Rect2(x,653,w,182),Vector2(cx,40),Vector2(cx-6,154),hip,knee,width,tint)
	_bone(Rect2(x,772,w,146),Vector2(cx-6,35),Vector2(cx,132),knee,foot,width,tint)
	_part(Rect2(x,881,w,126),Vector2(cx,23),foot,forward.x*swing*.45,Vector2(width,.19),tint)


func _arm(s: float, far: bool) -> void:
	var swing := -s*cos(stride)*gait
	var shoulder := neck + _project(side*s*18) + Vector2(0,10)
	# Rotate the upper arm and forearm separately. Keep the hands sweeping
	# outside the body as the elbows bend on the way up to the halo.
	var spread := .26 + brace*.42 + summon*.96
	var sweep := swing*.88 - brace*.38 - gait*.24
	var elbow := shoulder + _project(side*s*sin(spread)*31 + forward*sin(sweep)*cos(spread)*31)
	elbow.y += cos(spread)*cos(sweep)*31
	# In end-on views the fist moves toward the camera. Keep enough of the
	# cuff visible instead of letting it project through the elbow.
	var curl := gait*(1.0+swing*.58)*lerpf(.47,1.0,forward.x) + brace*.32
	var raise := .08 + summon*2.48
	var hand := elbow + _project(side*s*sin(raise)*36 + forward*sin(curl)*cos(raise)*36)
	hand += _project(forward * (18 * sin(PI*summon)))
	hand.y += cos(raise)*cos(curl)*36 + sin(clock*3.3+s)*1.5
	var tint := Color(.75,.72,.85) if far else Color.WHITE
	var back := view >= 3
	var x := 485 if back else 32
	var source := 57 if back else 52
	_bone(Rect2(x,615,104,205),Vector2(source+8,41),Vector2(source,178),shoulder,elbow,.225,tint)
	_bone(Rect2(x,767,104,237),Vector2(source,26),Vector2(source,181),elbow,hand,.225,tint)
	if summon > 0:
		var point := hand*Vector2(mirror,1)
		draw_circle(point,21,Color(1,.17,.66,.2*summon))
		draw_circle(point,9*summon,Color(1,.68,.94,summon))
		for j in 3:
			var t := fmod(clock*1.5+j/3.0,1)
			var spark := point.lerp(emitter,t) + Vector2(0,-33*sin(t*PI))
			draw_circle(spark,3* sin(t*PI), Color(TUBES[j+(3 if s>0 else 0)],summon))


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"hips",&"neck",&"tilt",&"brace",&"kick",&"summon",&"charge",&"collapse"]

func _draw_pose() -> void:
	var near_side := -1.0 if view != 4 else 1.0
	_arm(-near_side,true)
	_leg(-near_side,true)
	_leg(near_side,false)
	if view < 2:
		# Ragged center panel suspended from the buckle.
		var hem := hips + Vector2(forward.x*7,0)
		draw_set_transform(hem*Vector2(mirror,1),mirror*(.16*sin(stride)*gait+.13*brace),Vector2(mirror,1))
		var cloth := PackedVector2Array([Vector2(-7,0),Vector2(6,0),Vector2(10,29),Vector2(5,26),Vector2(0,40),Vector2(-3,30),Vector2(-8,32),Vector2(-7,0)])
		draw_colored_polygon(cloth,Color("865056"))
		draw_polyline(cloth,INK,2,true)
		draw_line(Vector2(-4,4),Vector2(-5,23),Color("b77a71"),2,true)
	var region: Rect2 = BODY[view]
	var angle := (neck-hips).angle()+PI*.5
	_part(region,Vector2(region.size.x*.5,247),hips,angle,Vector2(.226,.248))
	_arm(near_side,false)
	# Flexible hoses join the helmet and the chest sockets as the head bobs.
	for s in [-1,1]:
		var port := (neck + _project(side*s*9) + Vector2(0,9))*Vector2(mirror,1)
		var cable := PackedVector2Array([helmet*Vector2(mirror,1),port+Vector2(3*s,-6),port])
		draw_polyline(cable,INK,5,true)
		draw_polyline(cable,Color("a84060"),2,true)
	var head: Rect2 = HEADS[view]
	_part(head,head.size*.5,helmet,tilt,Vector2(.27,.27))
	_light_show()


func _light_show() -> void:
	var center := helmet * Vector2(mirror,1)
	var power := maxf(charge,summon)
	if power > 0:
		for i in 6:
			var a := TAU*i/6.0 + clock*2.6
			var radius := 41 + 20*summon + (1-charge)*9
			var arc := .76*power
			draw_arc(center,radius,a,a+arc,14,Color(TUBES[i],power*.27),9,true)
			draw_arc(center,radius,a,a+arc,14,Color(TUBES[i],power),2.5,true)
			draw_circle(center+Vector2.from_angle(a)*radius,3*power,TUBES[i])
	if charge+kick > 0:
		var k := charge+kick
		draw_circle(emitter,30*k,Color(1,.19,.66,.23))
		draw_circle(emitter,14*k,Color(1,.48,.85,.65))
		draw_circle(emitter,8*k,Color.WHITE)
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var ray: Vector2 = axis*(22*charge+44*kick)
			draw_line(emitter-ray,emitter+ray,Color(1,.94,1,k),2,true)
	for f in flares:
		var k: float = f[1]*2
		draw_arc(center,28+55*k,0,TAU,48,Color(f[0],1.0-k),5.0*(1.0-k),true)
		draw_circle(center,34,Color(f[0],.35*(1.0-k)))
