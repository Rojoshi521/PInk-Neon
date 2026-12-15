extends RefCounted
## Interpolate explicitly registered visual channels. During drawing only,
## sample the last two physics poses, then restore authoritative joint locations
## so that AI, attack origins and collision checks always see the current tick.
var channels: Array
var older := []
var has_history := false
var previous := []
var current := []
var saved := []
var tick := -2
var key: Variant
var continuous := false


# Carry joint positions across enemy actions. Leave clocks, attack markers,
# recoil and contact progress on their own timelines.
const JOINTS := [&"hips",&"hip",&"neck",&"lean",&"center",&"tilt",&"hand",&"elbow",&"grip",&"palm",&"head_at",&"mouth",&"barrel",&"throw_hand",&"aim",&"guard",&"raise",&"brace",&"crouch",&"tuck",&"lift",&"panels",&"coat",&"run"]
var action := ""
var transition_left := 0.
var transition_length := .1
var capture := false
var source := []


func transition(next: String, delta: float) -> void:
	if next!=action:
		transition_length = .125 if next in ["idle","walk","run"] else .083
		capture = action!="" and next!="down"
		transition_left = transition_length if capture else 0.
		action = next
	transition_left = maxf(0.,transition_left-delta)


func record(rig: CanvasItem, tracks: Array, pose_key: Variant) -> void:
	rig.queue_redraw()
	if not Engine.is_in_physics_frame():
		continuous = false
		tick = -2
		return
	var now := Engine.get_physics_frames()
	if tick != now:
		has_history = continuous
		continuous = now==tick+1 and key==pose_key
		var reuse := older
		older = previous
		previous = current
		current = reuse
		tick = now
	elif key != pose_key:
		continuous = false
	key = pose_key
	channels = tracks
	current.resize(tracks.size())
	for i in tracks.size():
		current[i] = rig[tracks[i]]
	if transition_left<=0.: return
	if not continuous:
		transition_left = 0.
		return
	if capture:
		source.assign(previous)
		capture = false
	var t := 1.-transition_left/transition_length
	var bend := 4.*sin(PI*t)**2
	for i in tracks.size():
		var joint: StringName = tracks[i]
		if joint not in JOINTS: continue
		var progress := ease_pose(t/.87 if joint in [&"hip",&"hips",&"center"] else t)
		current[i] = lerp(source[i],current[i],progress)
		if joint in [&"hip",&"hips",&"neck",&"center"] and current[i] is Vector2:
			current[i].y += bend


# Zero velocity and acceleration at the ends of a pose handoff.
static func ease_pose(t: float) -> float:
	t = clampf(t,0.,1.)
	return t*t*t*(10.+t*(6.*t-15.))


# Fit the last three samples without waiting another tick. Limit curvature
# per axis so a foot or hand cannot overshoot either end of the interval.
static func between(p: float, a: float, b: float, f: float) -> float:
	var step := b-a
	var bound := absf(step)
	var curve := clampf(.5*(a-p-step),-bound,bound)
	return a+f*(step+(1.-f)*curve)


func sample(i: int, fraction: float) -> Variant:
	var a = previous[i]
	var b = current[i]
	match channels[i]:
		&"stride", &"blade_angle", &"angle":
			var arc := angle_difference(a,b)
			if has_history:
				return a+between(-angle_difference(older[i],a),0.,arc,fraction)
			return a+arc*fraction
		&"phase":
			# Rider gait wraps at one cycle.
			var step := wrapf(b-a,-.5,.5)
			var prev := wrapf(older[i]-a,-.5,.5) if has_history else -step
			return fposmod(a+between(prev,0.,step,fraction),1.)
		&"elapsed", &"shot", &"cast_time", &"special", &"skid", &"reload_phase":
			# A new action should never play the previous one backwards.
			if absf(b-a)>.065 or minf(a,b)<0.: return b
			return lerp(a,b,fraction)
		&"clock", &"illustration_time":
			return lerpf(a,b,fraction)
	if has_history:
		if a is Vector2:
			var p: Vector2 = older[i]
			return Vector2(between(p.x,a.x,b.x,fraction),between(p.y,a.y,b.y,fraction))
		if a is float:
			return between(older[i],a,b,fraction)
	return lerp(a,b,fraction)


func paint(rig: CanvasItem, draw_pose: Callable) -> void:
	if not continuous or tick!=Engine.get_physics_frames() or not rig.can_process():
		draw_pose.call()
		return
	var f := clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
	# A hit or a queued input may have arrived after record().
	saved.resize(channels.size())
	for i in channels.size():
		saved[i] = rig[channels[i]]
		rig[channels[i]] = sample(i,f)
	draw_pose.call()
	for i in channels.size():
		rig[channels[i]] = saved[i]

