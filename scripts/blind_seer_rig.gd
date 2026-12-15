extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(33,7,252,317),Rect2(313,6,290,310),Rect2(609,5,281,319),Rect2(918,2,287,324),Rect2(1228,3,271,324)]
const BODY := [Rect2(37,369,219,216),Rect2(286,368,199,220),Rect2(520,368,182,220),Rect2(739,366,186,222),Rect2(963,368,209,221)]
const EYES := [Vector2(144,187),Vector2(210,187),Vector2(242,189),Vector2(212,210),Vector2(136,208)]
const BELT := [4,39,57,49,-7]
var rise := 0.
var focus := 0.
var reach := 0.
var fall := 0.
var cast_color := Color.WHITE
var glow := 0.
var command := 0.


func _init():
	sheet = preload("res://art/blind_seer/blind_seer_rig.png")


func pose(actor, delta: float):
	_orient(actor)
	clock += delta
	gait = move_toward(gait,clampf(actor.velocity.length()/215.,0.,1.) if not actor.dead else 0.,delta*8.)
	stride += delta*10.*gait
	fall = minf(1.,fall+delta/.6) if actor.dead else 0.
	rise = move_toward(rise,float(actor.action == "reveal"),delta*3.5)
	focus = move_toward(focus,float(actor.action == "predict"),delta*5.)
	reach = move_toward(reach,float(actor.blind() and not actor.dead),delta*4.)
	cast_color = Color("ff398d") if actor.dead else actor.LIGHT_COLORS[actor.hue]
	glow = maxf(rise,maxf(fall,minf(1.,actor.radiance)*.65))
	command = actor.gesture
	pose_blend.record(self,POSE_TRACKS,actor.facing)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"rise",&"focus",&"reach",&"fall",&"glow",&"command"]

func _draw_pose() -> void:
	var breath := sin(clock*3.)
	var hip := Vector2(0,-HIP_HEIGHT-absf(cos(stride))*3*gait-rise*23+fall*41)
	var neck := hip+Vector2(0,-TORSO_LENGTH+breath*1.4+reach*6+fall*20)+_project(forward)*(reach*11+gait*5)
	var swing := sin(stride)*gait
	var back := view >= 3
	var scarf := neck-_project(forward)*16
	if not back:
		_tail(scarf)
	_leg(hip,1,swing)
	_leg(hip,-1,-swing)
	_arm(neck,1,swing)
	var belt := hip+Vector2(BELT[view]*.25,0)
	_part(BODY[view],Vector2(BODY[view].size.x*.5,173),hip,(hip-neck).angle()-PI/2,Vector2(.25,.25))
	if not back:
		_part(Rect2(1050,655,104,337),Vector2(50,11),belt+Vector2(0,7),swing*.14+rise*.16,Vector2(.18,.16))
		if glow > 0:
			_light(belt,6.)
	else:
		_tail(scarf)
	var pivot := Vector2(HEAD[view].size.x*.5,264)
	var head := neck+Vector2(0,-1+breath+reach*3)
	var tilt := .035*swing+reach*.13*sin(clock*8)-.12*rise+.32*fall
	_part(HEAD[view],pivot,head,tilt,Vector2.ONE*.277)
	if glow > 0:
		var eye: Vector2 = head+((EYES[view]-pivot)*.277).rotated(tilt)
		if view < 3:
			_light(eye,12.)
			for s in [-1,1]:
				var path := PackedVector2Array()
				for k in 16:
					path.append((eye+Vector2(s*k*(1.1+fall*4.),sin(clock*7+k*.45)*k*.45*fall-k*fall))*Vector2(mirror,1))
				draw_polyline(path,Color(cast_color,glow),4.,true)
		for ear in [[71,201],[137,242],[178],[206],[70,200]][view]:
			_light(head+Vector2((ear-pivot.x)*.277,0).rotated(tilt),4.)
	_arm(neck,-1,-swing)


func _tail(p: Vector2):
	_part(Rect2(1260,646,166,351),Vector2(85,27),p,.24+.12*sin(clock*3)+forward.x*(.5*gait+.35*rise),Vector2(.19,.27))


func _light(p: Vector2,r: float):
	p.x *= mirror
	draw_circle(p,r*1.7,Color(cast_color,.23*glow))
	draw_circle(p,r*.65,Color(cast_color.lightened(.4),glow))


func _leg(hip: Vector2,s: float,step: float):
	var a := hip+_project(side)*s*13.
	var foot := Vector2(0,-15.-rise*21.)+_project(side*s*16+forward*(step*24+s*3))
	foot.y -= maxf(0.,s*cos(stride))*gait*12
	var knee := a.lerp(foot,.51)+_project(forward)*(3.+fall*15+absf(step)*5)
	var profile := view in [1,2,3]
	var x := 764 if profile else 490
	var w := 180 if profile else 156
	var j := 65 if profile else 73
	var tint := Color("d8ccd9") if s > 0 else Color.WHITE
	_bone(Rect2(x,650,w,177),Vector2(w*.5,26),Vector2(j,156),a,knee,.21,tint)
	_bone(Rect2(x,784,w,207),Vector2(j,22),Vector2(j+1,116),knee,foot,.21,tint)


func _arm(neck: Vector2,s: float,step: float):
	var a := neck+Vector2(0,14)+_project(side)*s*20.
	var out := Vector2(s,0)
	var b := a+Vector2(0,23)+out*5-_project(forward)*step*10
	var c := b+Vector2(0,23)-_project(forward)*step*12
	b = b.lerp(a+out*24+Vector2(0,4),rise)
	c = c.lerp(a+out*46+Vector2(0,-11),rise)
	var gesture := maxf(reach,maxf(command,focus))
	b = b.lerp(a+_project(forward)*14+out*9+Vector2(0,12),gesture)
	c = c.lerp(a+_project(forward)*39+out*24+Vector2(0,6*sin(clock*8+s)),gesture)
	if s < 0:
		c = c.lerp(neck+Vector2(-6+forward.x*20,-15),focus)
		b = b.lerp(a+Vector2(-13,4),focus)
	var tint := Color("dfcccf") if s > 0 else Color.WHITE
	if c.distance_to(b) < 15.:
		c = b+(c-b).normalized()*15.
	_bone(Rect2(68,654,106,166),Vector2(63,27),Vector2(43,146),a,b,.205,tint)
	_bone(Rect2(68,775,106,221),Vector2(43,25),Vector2(51,189),b,c,.215,tint)
	if rise > 0:
		_light(c,8.)
