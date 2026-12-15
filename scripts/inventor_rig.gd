extends "res://scripts/elite_rig.gd"

const HEAD := [Rect2(25,4,294,280),Rect2(338,3,295,274),Rect2(638,4,265,273),Rect2(924,3,282,273),Rect2(1220,4,294,276)]
const BODY := [Rect2(41,305,259,293),Rect2(356,305,257,293),Rect2(672,305,193,293),Rect2(933,305,224,292),Rect2(1214,305,276,292)]
const Serum = preload("res://scripts/effects/experimental_serum.gd")
const PINK := Color("ff3198")
var action := ""
var progress := 0.
var collapse := 0.
var hip := Vector2.ZERO
var neck := Vector2.ZERO
var hand := Vector2.ZERO
var formula := 0
var adjust := 0.
var backwards := false


func _init():
	sheet = preload("res://art/inventor/inventor_rig.png")


func pose(actor,dt: float):
	_orient(actor)
	clock += dt
	gait = move_toward(gait,minf(1.,actor.velocity.length()/210.),dt*9.)
	backwards = actor.velocity.dot(forward*Vector2(mirror,1)) < 0
	stride += dt*gait*10.*(-1. if backwards else 1.)
	action = actor.action
	formula = actor.formula
	progress = actor.elapsed
	collapse = minf(1.,collapse+dt/.58) if actor.dead else 0.
	adjust = move_toward(adjust,float(action == "" and not actor.dead and fmod(clock,4.5)>3.85),dt*5.)
	var bend := sin(progress*PI) if action == "reactor" else 0.
	hip = Vector2(0,-HIP_HEIGHT-gait*absf(sin(stride))*3+collapse*43+bend*14.)
	neck = hip+Vector2(0,-TORSO_LENGTH+sin(clock*3)*1.6+collapse*22+bend*9.)+_project(forward)*(4.+bend*16.)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"progress",&"collapse",&"hip",&"neck",&"hand",&"adjust"]

func _draw_pose() -> void:
	var step := sin(stride)*gait
	var rear := view >= 3
	if not rear:
		_tails()
	_leg(1,step)
	_leg(-1,-step)
	_arm(1,step)
	if rear:
		_tails()
	if view < 3:
		_part(Rect2(862,633,204,371),Vector2(153,16),hip+Vector2(-19+view*4,0),.14*step,Vector2(.17,.165))
	var body: Rect2 = BODY[view]
	_part(body,Vector2(body.size.x*.5,255),hip,(hip-neck).angle()-PI/2,Vector2(.25,.202))
	var h: Rect2 = HEAD[view]
	var tilt := .04*step+.16*adjust+.55*collapse
	_part(h,Vector2(h.size.x*.5,232),neck+Vector2(0,-1+adjust*3),tilt,Vector2.ONE*.288)
	if action != "" and view < 4:
		var eye := neck+Vector2([3,23,29,30][view],-36.)
		var tint: Color = Serum.COLORS[formula] if action == "serum" else PINK
		for x in ([-12,12] if view < 2 else [0]):
			draw_circle((eye+Vector2(x,0))*Vector2(mirror,1),10,Color(tint,.35))
	_arm(-1,-step)


func _tails():
	_part(Rect2(1152,632,350,376),Vector2(175,15),hip-Vector2(6*forward.x,2),.09*sin(clock*4)*gait+.16*forward.x*gait,Vector2(.19,.165))


func _leg(s: float,step: float):
	var a := hip+_project(side)*s*12.
	var ankle := Vector2(0,-13)+_project(side*s*16+forward*(step*25+s*3))
	ankle.y -= maxf(0.,s*cos(stride))*gait*10
	var knee := a.lerp(ankle,.52)+_project(forward)*(3.+collapse*16+absf(step)*6.)
	var x := 612 if view in [1,2,3] else 344
	var tint := Color("d1b6c1") if s>0 else Color.WHITE
	_bone(Rect2(x,635,180,203),Vector2(87,19),Vector2(69,170),a,knee,.218,tint)
	_bone(Rect2(x,784,180,223),Vector2(69,21),Vector2(62,133),knee,ankle,.219,tint)


func _arm(s: float,step: float):
	var a := neck+_project(side)*s*22.+Vector2(0,13)
	var b := a+Vector2(s*6,21)-_project(forward)*step*9
	var c := b+Vector2(0,23)-_project(forward)*step*12
	var cast := sin(progress*PI)
	var out := Vector2(s,0)
	if action == "reactor":
		b = b.lerp(a+out*17+Vector2.DOWN*11,cast)
		c = c.lerp(a+_project(forward)*24+Vector2.DOWN*40,cast)
	elif s < 0:
		if action != "":
			var wind := sin(minf(progress/.55,1.)*PI)
			var push := smoothstep(.25,.55,progress)*(1.-smoothstep(.6,1.,progress))
			b = b.lerp(a+out*19+Vector2(0,-6),wind)
			c = c.lerp(a+out*27+Vector2(0,-28),wind)
			b = b.lerp(a+out*11+_project(forward)*17,push)
			c = c.lerp(a+out*21+_project(forward)*39-Vector2(0,8),push)
		b = b.lerp(a+out*18+Vector2(0,-10),adjust)
		c = c.lerp(neck+Vector2(-14+forward.x*27,-31),adjust)
	if b.distance_to(c)<15:
		b += out*12
	var tint := Color("dcc2c5") if s>0 else Color.WHITE
	_bone(Rect2(76,635,153,201),Vector2(85,43),Vector2(72,174),a,b,.203,tint)
	_bone(Rect2(100,792,126,201),Vector2(49,17),Vector2(69,155),b,c,.202,tint)
	if s<0:
		hand = c*Vector2(mirror,1)
		if action != "" and progress < .56:
			if action == "serum":
				Serum.flask(self,hand-Vector2(0,10),Serum.COLORS[formula],progress*2.-1.)
			else:
				draw_circle(hand,13,Color("321f26"))
				draw_circle(hand,10,Color("e5b69f"))
				for j in 3:
					draw_line(hand+Vector2(j*5-5,-5),hand+Vector2(j*5-5,5),PINK,3.)
