extends AnimatedSprite2D
## Mutants use five cropped animation frames per row. Keep the idle drawing's pixel
## scale for all poses: crouches get shorter, extended weapons get wider.
@export var atlas: Texture2D
@export var pixel_height := 170.
@export var poses: Array[Rect2]

var clock := 0.
var step := 0.
var pose_index := 0
var side := 1.
var anchor := Vector2.ZERO
var tilt := 0.
var tint := Color.WHITE
var ground := 0.


func pose(a, delta: float):
	clock += delta
	if a.facing in ["e","se","ne"]: side = 1.
	if a.facing in ["w","sw","nw"]: side = -1.
	var floating: bool = a.kind in ["jellyfish","anglerfish"]
	var moving: bool = a.velocity.length() > 10 and a.stagger_timer <= 0.
	pose_index = 0
	tilt = 0.
	ground = 0.
	tint = Color.WHITE
	if floating:
		ground = 23.+sin(clock*4.)*7.
	var shift := 0.
	if a.dead:
		var k := clampf(a.state_timer/.48,0.,1.)
		tilt = -k*k*1.5
		ground = 18.*sin(k*PI)
		pose_index = 3
	elif a.action=="windup":
		pose_index = 3
		var k: float = a.elapsed/a.windup
		tilt = -.09*k
		shift = -7.*k
		tint = Color.WHITE.lerp(Color("ffb2bd"),k*k)
	elif a.action=="active":
		var t: float = a.elapsed
		var u: float = minf(1.,t/a.duration)
		pose_index = 4
		shift = 9.*sin(PI*minf(1.,t/.32))
		match a.kind:
			"armadillo":
				tilt = t*13.
			"kangaroo":
				ground = 42.*absf(sin(TAU*u))
				tilt = .14*sin(TAU*u)
			"spider":
				if t<.4: pose_index = 3
				else: ground = 36.*sin(PI*(t-.4)/(a.duration-.4))
	elif a.stagger_timer>0:
		tilt = -.21
	elif moving or floating:
		step = fmod(step+delta*(1.5 if floating else clampf(a.velocity.length()/93.,1.,4.)),1.)
		pose_index = [1,1,0,2,2,0][int(step*6.)]
		ground += 6.*absf(sin(step*TAU))
		tilt = .035*sin(step*TAU)
	else:
		ground += 1.5*sin(clock*4.)
	if a.kind=="chameleon" and a.camouflage>0 and not a.dead:
		tint = Color(a.camouflage_color,.22+.09*sin(clock*8.))
	elif a.kind=="anglerfish" and a.action=="" and not moving and not a.dead:
		tint.a = .23
	if a.wall_lift>0. and not a.dead:
		ground += a.wall_lift
		tilt += a.wall_normal.x*side*.45
	if a.shake_timer>0: tilt -= .1*a.shake_timer/a.hit_shake_time
	anchor = Vector2(shift*side,-ground)
	queue_redraw()


func _draw():
	if poses.is_empty(): return
	var src := poses[pose_index]
	var size := src.size*(pixel_height/poses[0].size.y)
	# Roll about the hub instead of swinging the shell around the soles.
	var rolling: bool = get_parent().kind=="armadillo" and pose_index==4
	var pivot := Vector2(0,-size.y*.5 if rolling else 0.)
	draw_set_transform(anchor+pivot,tilt*side,Vector2(side,1))
	draw_texture_rect_region(atlas,Rect2(Vector2(-size.x*.5,-size.y)-pivot,size),src,tint)
