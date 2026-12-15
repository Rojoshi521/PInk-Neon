extends "res://scripts/elite_rig.gd"

const SHELL := [Rect2(7,100,295,316),Rect2(306,100,304,316),Rect2(616,100,307,316),
	Rect2(933,100,294,316),Rect2(1233,100,296,316)]
const PINK := Color("ff319c")
var center := Vector2.ZERO
var lead := 1.0
var snap := 0.0
var wind := 0.0
var closed := false
var fall := 0.0
var aim := Vector2.RIGHT
var charge := 0.0
var end := Vector2.ZERO
var touching := false


func _init() -> void:
	sheet = preload("res://art/crab/crab.png")


func pose(actor: Node, dt: float) -> void:
	_orient(actor)
	clock += dt
	var t: float = actor.elapsed
	var speed: float = actor.velocity.length()
	gait = move_toward(gait,1 if speed>1 and actor.action=="" and not actor.dead else 0,dt*13)
	stride = fmod(stride+speed*dt*.11,TAU)
	fall = move_toward(fall,1 if actor.dead else 0,dt*3)
	lead = actor.lead
	wind = smoothstep(0,.19,t)*(1-smoothstep(.19,.3,t))
	snap = smoothstep(.17,actor.CONTACT,t)*(1-smoothstep(.4,.71,t))
	closed = t>=actor.CONTACT and t<.63
	center = Vector2(0,-48+gait*3*sin(stride*2)+fall*33)
	charge = actor.charge/actor.CHARGE
	aim = actor.aim if charge>0 else forward*Vector2(mirror,1)
	end = actor.beam_end-actor.sprite.position-Vector2.DOWN*actor.height
	touching = actor.touching
	pose_blend.record(self,POSE_TRACKS,actor.facing)


func _leg(s: float, index: int) -> void:
	var cycle := stride+(PI if s>0 else 0.0)+PI*index
	var along := (index-1)*23.0
	var joint := center+_project(side*s*27+forward*along)+Vector2(0,10)
	var foot := _project(side*s*(58-absf(along)*.28)+forward*(along*1.7+cos(cycle)*gait*13))
	foot.y -= maxf(0,sin(cycle))*gait*11
	_bone(Rect2(43,575,237,364),Vector2(195,65),Vector2(39,345),joint,foot,.127,
		Color(.71,.69,.77) if s>0 else Color.WHITE)


func _claw(s: float) -> void:
	var strike := snap if s==lead else 0.0
	var prep := wind if s==lead else 0.0
	var joint := center+_project(side*s*29+forward*9)+Vector2(0,11)
	var grip := center+_project(side*s*(42-27*strike+7*prep)+forward*(39+36*strike-21*prep))
	grip.y += 16-27*strike-25*prep+gait*s*4*cos(stride)
	var tint := Color(.82,.79,.9) if s>0 and view>0 else Color.WHITE
	var link := grip-joint
	var ratio := Vector2(sqrt(maxf(1,link.length_squared()-64))/184,.16)
	_part(Rect2(281,671,260,170),Vector2(38,68),joint,link.angle()-(Vector2(184,49)*ratio).angle(),ratio,tint)
	var rect := Rect2(928,647,310,218) if s==lead and closed else Rect2(571,606,319,291)
	var angle := _project(forward-side*s*.29).angle()+.35-prep*.8-strike*.35
	_part(rect,Vector2(55,rect.size.y*.52),grip,angle,Vector2(.176,.156),tint)


func _turret() -> void:
	var base := center*Vector2(mirror,1)+Vector2(5,-25)
	var sign_x := -1.0 if aim.x<0 else 1.0
	var turn := atan2(aim.y*.5,absf(aim.x)+.45)
	var socket := base+Vector2(0,-20)
	var lens := socket+Vector2(15*sign_x*cos(turn),15*sin(turn))
	draw_set_transform(socket,turn*sign_x,Vector2(.207*sign_x,.207))
	draw_texture_rect_region(sheet,Rect2(-95,-73,231,221),Rect2(1259,649,231,221))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if charge<=0:
		return
	draw_circle(lens,6+charge*7,Color(PINK,.4))
	if charge<1:
		draw_dashed_line(lens,end,Color(1,.5,.75,.65),1.5,9)
		return
	draw_line(lens,end,Color(PINK,.24),13+2*sin(clock*44),true)
	draw_line(lens,end,PINK,6,true)
	draw_line(lens,end,Color("fff2eb"),2,true)
	if touching:
		draw_circle(end,10,Color(PINK,.5))
		for i in 6:
			var dir := Vector2.from_angle(clock*11+i*TAU/6)
			draw_line(end+dir*4,end+dir*(12+4*sin(i+clock*30)),Color("ffd8ad"),2,true)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"center",&"snap",&"wind",&"fall",&"charge",&"end"]

func _draw_pose() -> void:
	for i in 3:
		_leg(1,i)
	if view>0:
		_claw(1)
	if view>=3:
		_claw(-1)
	var body: Rect2 = SHELL[view]
	_part(body,Vector2(body.size.x*.5,209),center,fall*.72,Vector2(.303,.272))
	for i in 3:
		_leg(-1,i)
	if view==0:
		_claw(1)
	if view<3:
		_claw(-1)
	_turret()
