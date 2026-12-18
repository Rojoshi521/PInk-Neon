extends Node2D
## Rider poses use the original sheets above the belt. Legs are articulated in
## half-resolution sheet coordinates, with +Y down and the floor at zero.
const INK := Color("100b18")
const SKID := .26
const CAST := .42
# Cloth, seam shadow, highlight, stride length, heel recovery, forward lean.
const STYLE := {
	"protagonist": ["795044","432933","ad7662", 72.,52.,.10],
	"photographer": ["51313c","291925","815366", 68.,46.,.08],
	"volt": ["372740","1a1127","63436e", 78.,58.,.17],
	"swarm": ["183c88","0d1a49","3971bf", 65.,49.,.12],
	"hotwire": ["bb1b27","591126","ff4242", 69.,42.,.15],
	"highscore": ["35203f","190f2d","6e457a", 63.,57.,.08],
}
# Boot crops from the front, three-quarter and rear drawings.
const BOOTS := {
	"protagonist":[[349,407,45,26],[768,184,54,26],[344,185,47,28]],
	"photographer":[[128,186,43,30],[558,184,45,31],[127,407,42,30]],
	"volt":[[128,182,42,28],[554,181,44,29],[122,404,43,26]],
	"swarm":[[83,119,29,18],[221,118,31,19],[624,118,27,19]],
	"hotwire":[[83,117,30,20],[222,117,31,20],[625,117,26,20]],
	"highscore":[[87,122,27,19],[223,121,31,20],[626,122,25,19]],
}
var costume
const IllustratedRider = preload("res://scripts/illustrated_rider.gd")
const Deadeye = preload("res://scripts/deadeye_sprite.gd")
const Bulletstorm = preload("res://scripts/bulletstorm_sprite.gd")
const Oracle = preload("res://scripts/oracle_sprite.gd")
const ILLUSTRATIONS := {"deadeye":Deadeye,"bulletstorm":Bulletstorm,"phantom":preload("res://scripts/phantom_sprite.gd"),"oracle":Oracle,"paparazzi":preload("res://scripts/paparazzi_sprite.gd"),"negative":preload("res://scripts/negative_sprite.gd"),"shinobi":preload("res://scripts/shinobi_sprite.gd"),"shogun":preload("res://scripts/shogun_sprite.gd"),"dragon":preload("res://scripts/dragon_sprite.gd"),"queen":preload("res://scripts/queen_sprite.gd"),"plague":preload("res://scripts/plague_sprite.gd"),"warden":preload("res://scripts/warden_sprite.gd"),"meltdown":preload("res://scripts/meltdown_sprite.gd"),"juggernaut":preload("res://scripts/juggernaut_sprite.gd"),"tesla":preload("res://scripts/tesla_sprite.gd"),"jackpot":preload("res://scripts/jackpot_sprite.gd"),"glitch":preload("res://scripts/glitch_sprite.gd"),"master":preload("res://scripts/master_sprite.gd")}
var illustration: IllustratedRider
var draw_weight := 0.
var hero: String
var style: Array
var accent: Color
var cloth: Color
var shade: Color
var seam: Color
var sole_sheet: Texture2D
var trio: bool
const Hem = preload("res://scripts/rider_hems.gd")
var edge := []
var face_parts := []
var face_pose := -1
var origin := Vector2.ZERO
var planted := false
@export var gunslinger_motion := true
var gunslinger := false
var breath := 0.
var momentum := Vector2.ZERO
var drive := Vector2.ZERO
var phase := 0.
var stride := 0.
var travel := Vector2.RIGHT
var look := Vector2.RIGHT
var sprint := false
var pace := 0.
var low := 0.
var skid := 0.
var shot := 0.
var shot_length := .15
var flash: Node2D
var barrel := Vector2.ZERO
var parity := 1.
var reload_phase := -1.
var special := 0.
var cast_time := 0.
var gesture := ""
var tint: Color
var recoil := 1.
var sheet: Texture2D
var cut: Rect2
var pivot: Vector2
var art_scale := 1.
var mirror := 1.
var hip := Vector2.ZERO
var pitch := 0.
var reach := Vector2.ZERO
var kick := 0.
var weight := 0.
var sweep := 0.
var side := 1.
var stance := 0.
var weapon := ""
# Offsets from the incoming pose. Capture the already blended pose on
# interruption so we never have to finish an old action before responding.
var action := ""
var equipped := ""
var panel_weapon := ""
var panel_run := false
var remaining := 0.
var duration := .1
var hip_gap := Vector2.ZERO
var hand_gap := Vector2.ZERO
var extension_gap := 0.
var dash_extension := 0.
var dash := preload("res://scripts/rider_dash.gd").new()
var dash_progress := 0.
var dash_length := .16
var dash_restart := false
var launch_dir := Vector2.RIGHT
var angle_gap := 0.
var stance_gap := 0.
var passing := Vector2.ZERO
var hand_arc := Vector2.ZERO
var lean_arc := 0.
var ankle_positions := [Vector2.ZERO,Vector2.ZERO]


func configure(id: String, frames: SpriteFrames) -> void:
	momentum = Vector2.ZERO
	drive = Vector2.ZERO
	gunslinger = false
	visible = false
	action = ""
	panel_weapon = ""
	panel_run = false
	dash_extension = 0.
	dash_progress = 0.
	dash_restart = false
	remaining = 0.
	face_parts = []
	face_pose = -1
	hero = id
	style = STYLE[id]
	cloth = Color(style[0])
	shade = Color(style[1])
	seam = Color(style[2])
	accent = Run.CHARACTERS[id].accent
	trio = id in ["swarm","hotwire","highscore"]
	sole_sheet = frames.get_frame_texture("aim_rifle_s",0).base_texture
	shot = 0.
	cast_time = 0.
	special = 0.
	skid = 0.
	stride = 0.
	sprint = false
	pace = 0.
	low = 0.
	phase = 0.
	parity = 1.
	flash = null


func brake(input_dir: Vector2, velocity: Vector2, top_speed: float) -> void:
	if input_dir!=Vector2.ZERO:
		skid = 0.
	elif sprint and velocity.length()>=top_speed*.75:
		skid = SKID


func fire(interval: float, strength := 5.) -> void:
	if illustration and illustration.has_method("next_swing"): illustration.next_swing()
	recoil = strength/5.
	parity *= -1.
	shot_length = clampf(interval*1.09,.085,.21)
	if hero=="photographer": shot_length = .32
	if hero=="hotwire": shot_length = clampf(interval,.16,.29)
	shot = shot_length


func attach_flash(node: Node2D, local_tip: Vector2) -> void:
	flash = node
	barrel = local_tip - Vector2(0,-66.)


func signature() -> void:
	special = .38


func cast(id: String, color: Color, equipment := false) -> void:
	tint = color
	cast_time = CAST
	if equipment:
		gesture = "deploy"
	elif id in ["hardlight_dome","mirror_field","shield_surge","cellular_repair","mutation","adrenal_surge","reboot_aug","overdrive"]:
		gesture = "guard"
	elif id in ["phase_dash","blink","velocity","afterimage_aug","deja_vu"]:
		gesture = "rush"
	elif id in ["rupture","landing","blackout","repulsion","spectral_pulse","time_fracture"]:
		gesture = "slam"
	else:
		gesture = "strike"


var illustration_time := 0.
const TRACKS := [&"phase",&"pace",&"travel",&"stride",&"hip",&"dash_extension",&"dash_progress",&"pitch",&"reach",&"kick",&"weight",&"sweep",&"stance",&"shot",&"cast_time",&"special",&"skid",&"reload_phase",&"illustration_time",&"low"]
var blend := preload("res://scripts/pose_blend.gd").new()


func advance(p, delta: float) -> void:
	var reload_t: float = 1.-p.reload_timer/p.reload_length if p.reload_timer>0 and p.reload_length>0 else -1.
	if p.wall_direction!=Vector2.ZERO:
		phase = fposmod(p.wall_distance/(210.*p.base_scale.x*scale.x),1.)
		var aim: Vector2 = p.facing_vector() if p.weapon()!="" else p.wall_direction
		step(p,delta,"wall",aim,reload_t)
	elif p.grind_direction!=Vector2.ZERO:
		step(p,delta,"grind",p.grind_direction,reload_t)
	else:
		step(p,delta,p.state,p.facing_vector(),reload_t,p._vaulting)
	# The idle sprite pivots at the soles. Keep the shift visual only.
	if gunslinger and not visible and action=="idle":
		breath = fposmod(breath+delta*TAU/2.6,TAU)
		p.sprite.scale.y = p.base_scale.y*(1.+.016*sin(breath))
		p.sprite.skew = .015*sin(breath*.5)*sin(breath*.5)*side
	elif breath!=0.:
		p.sprite.scale.y = p.base_scale.y
		p.sprite.skew = 0.
		breath = 0.


func step(p, delta: float, state: String, direction: Vector2, reload_t: float, vaulting := false) -> void:
	var speed: float = p.velocity.length()
	var moving := speed > 10.
	weapon = p.weapon()
	look = direction
	side = -1. if look.x < -.1 else 1.
	skid = maxf(0,skid-delta)
	shot = maxf(0,shot-delta)
	special = maxf(0,special-delta)
	cast_time = maxf(0,cast_time-delta)
	reload_phase = reload_t
	sprint = (state=="sprint" and moving) or (state=="wall" and weapon=="")
	# Blend the stride geometry as the rider accelerates and brakes.
	var target_pace := 1. if sprint else 0.
	pace = lerpf(pace,target_pace,1.-exp(-19.*delta)) if delta>0 else target_pace
	low = move_toward(low,1. if state=="crouch" else 0.,delta*10.)
	if sprint or state in ["dash","crouch","slide"] or shot>0 or vaulting:
		skid = 0.
	if state=="grind":
		phase = fposmod(phase+delta*2.6,1.)
	elif moving and skid<=0 and state!="dash":
		var desired: Vector2 = p.velocity.normalized()
		if delta<=0. or stride<.05 or travel.dot(desired)<-.95:
			travel = desired
		else:
			travel = travel.slerp(desired,1.-exp(-24.*delta))
		# One stance traverses the full fore-to-aft reach at ground speed.
		var distance := lerpf(40.,style[3],pace)*1.6*lerpf(.725,.60,pace)/lerpf(.5,.36,pace)
		phase = fposmod(phase + delta*minf(3.7,speed/distance),1.)
	stride = move_toward(stride,1. if moving and skid<=0 else 0.,delta*9.)
	var next := "sprint" if sprint else ("walk" if moving else "idle")
	if skid>0: next = "brake"
	if reload_phase>=0: next = "reload"
	if special>0: next = "signature"
	if cast_time>0: next = gesture
	if shot>0: next = "fire"
	if state in ["crouch","dash"]: next = state
	if vaulting: next = "vault"
	if state=="wall":
		next = "wall"
		travel = p.wall_direction
		stride = 1.
		pace = 1.
	if state=="grind":
		next = "grind"
		travel = look
		stride = 0.
		skid = 0.
	if state=="slide":
		next = "slide"
		travel = look
		stride = 0.
	if next=="dash":
		if action!="dash" or dash_restart:
			# A collision may already have removed the launch velocity.
			launch_dir = p.velocity.normalized() if moving else look
			if "dash_time" in p:
				if dash_restart: launch_dir = p.dash_direction
				dash_length = maxf(p.dash_time,p.dash_timer+delta)
			else:
				launch_dir = p.dash_dir
				dash_length = p.rider.dash_time
			dash_progress = 0.
			dash_restart = false
		elif delta>0:
			# The first physics tick displays the compression key.
			dash_progress = minf(1.,dash_progress+delta/maxf(delta,dash_length-delta))
	var build = Run if p.is_in_group("player") else p.get("build")
	var path: String = build.prestige if build and "prestige" in build else ""
	gunslinger = gunslinger_motion and hero=="protagonist" and path=="" and p.is_in_group("player")
	if gunslinger:
		# A short lag behind velocity gives starts and reversals a weight shift.
		var target: Vector2 = p.velocity.limit_length(p.sprint_speed)/p.sprint_speed
		if next in ["dash","vault","crouch"]:
			target = Vector2.ZERO
			momentum = target
		momentum = momentum.lerp(target,1.-exp(-10.*delta))
		drive = (target-momentum).limit_length()
	_transition(next,delta)
	var baked := state=="crouch" and not trio
	visible = not vaulting and (next in ["dash","grind","slide"] or remaining>0 or (not baked and (stride>0 or skid>0 or shot>0 or reload_phase>=0 or cast_time>0 or special>0 or low>0)))
	p.sprite.self_modulate.a = 0. if visible else 1.
	if path in ILLUSTRATIONS:
		var renderer = ILLUSTRATIONS[path]
		if not illustration or illustration.get_script()!=renderer:
			illustration = renderer.new()
			illustration.c = self
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		illustration.time += delta
		illustration_time = illustration.time
		illustration.ascended = build.transcendent
		if path=="glitch" and "hurt_flash" in p:
			illustration.damage_flash = p.hurt_flash
		if path=="meltdown" and "trio" in p and p.trio:
			illustration.heat = p.trio.heat
		var armed := weapon!="" and (shot>0 or state not in ["dash","crouch","sprint","slide"])
		draw_weight = move_toward(draw_weight,float(armed),1. if delta<=0 or shot>0 else delta*9.)
		visible = true
		p.sprite.self_modulate.a = 0.
		queue_redraw()
	elif illustration:
		illustration = null
		texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		draw_weight = 0.
		queue_redraw()
	if path == "":
		costume = null
	else:
		if not costume or costume.form != path:
			costume = preload("res://scripts/prestige_sprite.gd").new(path)
		costume.ascent = build.transcendent
	# Keep the flash at the moving barrel without changing projectile physics.
	if shot>0 and is_instance_valid(flash):
		var tip := barrel+reach
		tip.y -= barrel.x*side*kick*.086
		flash.position = p.sprite.position+(hip+tip.rotated(pitch))*p.base_scale*scale
		if illustration:
			flash.position = p.sprite.position+illustration.mount(true)*p.base_scale*scale
			flash.color = illustration.flash_color
	_panel(p.sprite.sprite_frames,p.facing)
	blend.record(self,TRACKS,hero+p.facing+weapon+path)


# Freeze the actual articulated pose for the mastery trail. The copy draws
# once and only its opacity changes while the rider moves away.
func dash_ghost() -> Node2D:
	var ghost = get_script().new()
	ghost.gunslinger = gunslinger
	if illustration:
		ghost.illustration = illustration.get_script().new()
		ghost.illustration.c = ghost
		ghost.illustration.time = illustration.time
		ghost.illustration.ascended = illustration.ascended
		ghost.draw_weight = draw_weight
	for prop in TRACKS:
		ghost[prop] = self[prop]
	for prop in [&"hero",&"style",&"accent",&"cloth",&"shade",&"seam",&"sole_sheet",&"trio",
			&"edge",&"face_parts",&"origin",&"look",&"sprint",&"sheet",&"cut",&"pivot",&"art_scale",&"mirror",
			&"side",&"weapon",&"action",&"launch_dir"]:
		ghost[prop] = self[prop]
	ghost.set_process(false)
	return ghost


func _process(_delta: float) -> void:
	if visible and blend.continuous and blend.tick==Engine.get_physics_frames():
		queue_redraw()


func _transition(next: String, dt: float) -> void:
	var old_hip := hip
	var old_pitch := pitch
	var old_reach := reach
	var old_stance := stance
	var old_extension := dash_extension
	dash_extension = float(next=="dash")
	_pose()
	if next=="slide":
		hip = Vector2(-travel.x*13.,-26.)
		pitch = -travel.x*.38
		reach = Vector2(travel.x*17.,9.)
		stance = .15
	if next=="wall":
		# Boots follow the wall while the armed torso keeps its aim and recoil.
		hip = Vector2(-travel.x*9.,-55.+5.*cos(phase*TAU*2.))
		if weapon=="":
			pitch = travel.x*(.35+.045*sin(phase*TAU))
			reach = Vector2(travel.x*11.*sin(phase*TAU),-5.)
	if next=="grind":
		# Balance over planted boots, with knees absorbing the rail vibration.
		var sway := sin(phase*TAU)
		hip = Vector2(-look.x*8.,-50.+3.*sway)
		pitch = look.x*(.24+.04*sway)
		stance = .35
	if next=="dash":
		dash.sample(hero,dash_progress)
		hip = Vector2(launch_dir.x*5.,-dash.body.x)
		pitch = launch_dir.x*deg_to_rad(dash.body.y)
		reach = Vector2(launch_dir.x*dash.body.z,-dash.body.w)
		stance = 0.
	if dt<=0 or action=="" or next=="vault":
		remaining = 0.
	elif action!=next or equipped!=weapon:
		var swap := equipped!=weapon
		duration = .13 if next in ["idle","walk","sprint"] else .095
		var drive := travel.x if next in ["walk","sprint","brake"] else look.x
		passing = Vector2(-drive*3.,4.)
		lean_arc = drive*.047
		hand_arc = Vector2(-look.x*5.,4.)
		if swap:
			duration = .16
			hand_arc = Vector2(-look.x*14.,14.)
		if next=="fire":
			# Preserve the very first kick and flash even during a sprint.
			duration = .055
			hand_arc = Vector2.ZERO
			passing *= .35
			lean_arc = 0.
		elif next=="dash":
			duration = .042
			passing = Vector2.ZERO
			hand_arc = Vector2.ZERO
			lean_arc = 0.
		elif action=="dash":
			duration = .16
			passing = Vector2(launch_dir.x*4.,4.)
			lean_arc = launch_dir.x*.055
		elif next=="brake":
			duration = .075
			lean_arc = -drive*.09
		elif action=="vault":
			passing = Vector2(drive*6.,9.)
			lean_arc = -drive*.085
		elif next=="sprint":
			passing = Vector2(-drive*5.,7.)
			hand_arc.y = 10.
		elif next=="crouch" or action=="crouch":
			# Knee bend is already driven by low.
			passing.y = 0.
		remaining = duration
		hip_gap = old_hip-hip
		angle_gap = old_pitch-pitch
		hand_gap = old_reach-reach
		extension_gap = old_extension-dash_extension
		stance_gap = old_stance-stance
		if next=="fire":
			hand_gap = Vector2.ZERO
			angle_gap *= .4
	action = next
	equipped = weapon
	remaining = maxf(0.,remaining-dt)
	if remaining<=0.: return
	var t := 1.-remaining/duration
	var carry := 1.-blend.ease_pose(t)
	var arc := 16.*t*t*(1.-t)*(1.-t)
	dash_extension += extension_gap*carry
	hip += hip_gap*carry+passing*arc
	pitch += angle_gap*carry+lean_arc*arc
	reach += hand_gap*carry+hand_arc*arc
	stance += stance_gap*carry+.13*arc


func _pose() -> void:
	var beat := TAU*phase
	var plant := sin(beat+.42)
	var flex := sin(beat*2+.15)
	var brake := 1.-skid/SKID
	weight = smoothstep(0,.22,brake)*(1.-smoothstep(.38,1.,brake))
	var u := 1.-shot/shot_length
	kick = smoothstep(0,.18,u)*(1.-smoothstep(.18,1.,u))
	sweep = sin(TAU*u)*parity if hero=="hotwire" else 0.
	var power := 1.-cast_time/CAST
	var load_up := sin(PI*minf(1.,power/.32))
	var release := smoothstep(.20,.42,power)*(1.-smoothstep(.47,1.,power))
	var tuck := smoothstep(.02,.24,reload_phase)*(1.-smoothstep(.72,.98,reload_phase))
	var seat := sin(PI*clampf((reload_phase-.62)/.14,0,1))
	var bob := lerpf(flex*3.,flex*6.-3.,pace)*stride
	hip = Vector2(plant*4.*travel.y*stride,-66.+bob+low*24.+weight*15.+tuck*4.)
	hip.x -= travel.x*13.*weight
	pitch = lerpf(.035,style[5],pace)*travel.x*stride + .17*look.x*low - travel.x*weight*.22
	stance = weight
	reach = Vector2.ZERO
	pitch += .025*flex*travel.x*pace
	reach.x = plant*6.*travel.x*pace
	if not gunslinger and stride>0.:
		# Transfer weight toward each supporting foot. The shoulder follows
		# a little later, with less roll when the rider is aiming.
		var support := stride*(1.-weight)*(1.-low*.65)
		hip.x += 3.*travel.y*support*sin(beat+.18)
		pitch += support*travel.y*sin(beat-.32)*lerpf(.018,.048,pace)
		if sprint and shot<=0:
			reach.y -= support*3.*cos(2.*beat-.45)
	if gunslinger:
		# Compress over the planted foot, rise through flight, and let the
		# shoulders counter-rotate while the hips transfer weight.
		var load := cos(2.*beat-lerpf(PI,.72*PI,pace))
		hip.y += (load*lerpf(3.5,7.,pace)-3.*pace)*stride-bob
		hip.x += 6.*plant*stride*travel.y-5.*drive.x
		pitch += .105*drive.x+.09*travel.x*pace*stride
		if sprint and shot<=0:
			reach.x += 9.*plant*travel.x*stride
			reach.y -= 4.*load*stride
	if shot>0:
		var force := recoil*(1.3 if hero=="photographer" else (.62 if hero=="volt" else 1.))
		if hero=="hotwire":
			pitch += look.x*kick*.19+sweep*.14
			reach = Vector2(look.x*kick*16.+sweep*18.,sweep*10.-kick*4.)
			hip.y += kick*7.
		elif hero=="swarm":
			reach = Vector2(look.x*kick*15.,-kick*7.)
			pitch += .08*kick*look.x
		elif hero=="highscore":
			reach = Vector2(parity*kick*4.,kick*7.)
			hip.y -= kick*5.
		else:
			pitch -= look.x*kick*.075*force
			reach = Vector2(-look.x*10.,-8.-look.y*3.)*kick*force
			hip.y += kick*2.
	if reload_phase>=0:
		pitch += look.x*(.10*tuck-.06*seat)
		reach += Vector2(-look.x*12.*tuck,5.*tuck-8.*seat)
	if special>0:
		var snap := sin(PI*special/.38)
		match hero:
			"protagonist": reach += Vector2(-look.x*7.,-12.)*snap
			"photographer": pitch -= look.x*.065*snap
			"volt": pitch += look.x*.14*snap
			"hotwire","swarm": hip.y += 6.*snap
			"highscore": hip.y -= 12.*snap
	if cast_time>0:
		match gesture:
			"guard":
				hip.y += 10.*load_up-5.*release
				reach.y -= 15.*release
				pitch -= look.x*release*.13
			"slam","deploy":
				hip.y += 19.*release-6.*load_up
				pitch += look.x*(.26*release-.09*load_up)
				reach.y += 14.*release-12.*load_up
			"rush":
				pitch += .29*release*look.x
				hip.y += 10.*release
			"strike":
				pitch += look.x*(.18*release-.13*load_up)
				reach.x += look.x*(23.*release-12.*load_up)
		stance += release*.42

# Registration in the original sheets. Each pivot is on the belt, not the
# center of the cell (especially important for the outstretched clamps).
func _panel(frames: SpriteFrames, facing: String) -> void:
	var view := ["s","se","e","ne","n","nw","w","sw"].find(facing)
	var d := mini(view,8-view)
	var run := action=="dash" or (sprint or ((weapon=="" or trio) and stride>0 and skid<=0)) and shot<=0 and reload_phase<0
	# Exchange art at the low point of the hand arc. Shots always use the
	# incoming art immediately so the flash lines up with the new weapon.
	if remaining<=duration*.5 or action not in ["idle","walk","sprint","brake","reload"]:
		panel_run = run
		panel_weapon = weapon
	run = panel_run
	var clip := "idle" if panel_weapon=="" else "aim_"+panel_weapon
	if run:
		clip = "run_unarmed" if panel_weapon=="" else ("run" if panel_weapon=="pistol" else "run_rifle")
	sheet = frames.get_frame_texture(clip+"_"+facing,0).base_texture
	edge = []
	planted = dash_extension<=0 and low<=0 and action not in ["dash","grind","slide"] and stride<=0 and skid<=0 and cast_time<=0 and not run
	mirror = 1.
	art_scale = 1.
	if trio:
		mirror = side
		var attacking := action!="dash" and (shot>0 or (cast_time>0 and gesture in ["strike","deploy"]))
		var row := 3 if attacking else (1 if run else 0)
		if hero=="swarm" and face_pose!=row*5+d:
			face_pose = row*5+d
			face_parts = preload("res://scripts/swarm_face.gd").quads(row,d)
		var centers := [80,217,350,485,621]
		var top: int = [0,140,280,419][row]
		var belt: int = [91,227,368,505][row]
		var left: int = centers[d]-65
		var right: int = centers[d]+65
		if hero=="hotwire" and attacking:
			centers = [80,207,332,477,620]
			left = [10,148,285,419,552][d]
			right = [143,282,414,550,691][d]
		if hero=="highscore": belt += 9
		if hero=="swarm": belt += 3
		if run and d in [1,2,3]:
			centers[d] += -6 if d<3 else -11
		cut = Rect2(left,top,right-left,belt-top)
		pivot = Vector2(centers[d],belt)
		art_scale = 1.52
	elif hero=="protagonist":
		var idx: int = [5,6,3,2,1,0,7,4][view]
		var starts := [0,222,444,665,887]
		if clip=="aim_rifle" and idx>=4: starts[3]=644
		var top := 222 if idx>=4 else 0
		var x: int = [124,325,532,750,125,327,528,786][idx]
		var belt := 151
		if run:
			x = [117,331,536,757,131,331,536,781][idx]
			belt = [144,135,144,149,141,139,143,148][idx]
		elif clip=="idle":
			x = [116,335,548,770,111,332,550,767][idx]
			belt = 159
		if run and idx in [3,7]:
			# Keep the painted rear boot out of the articulated leg pass.
			origin = Vector2(0,top)
			edge = [1450,280,1474,294,1582,294,1620,272] if idx==3 else [1450,274,1517,294,1585,294,1620,279]
		cut = Rect2(starts[idx%4],top,starts[idx%4+1]-starts[idx%4],belt)
		pivot = Vector2(x,top+belt)
	else:
		var photo := hero=="photographer"
		var base := Vector2(887,443.5)
		var x: int = [113,324,543,760,111,325,554,776][view] if photo else [115,335,554,771,110,333,550,770][view]
		var belt := 143 if photo else 140
		if run:
			base = Vector2(887,887) if panel_weapon!="" else Vector2(1774,443.5)
			x = [111,325,541,771,113,326,549,771][view]
			belt = 141
		elif clip=="idle":
			base = Vector2.ZERO
			x = [130,339,558,771,125,331,546,772][view] if photo else [117,337,557,775,113,329,541,771][view]
			belt = 151
		if view>=4: base.y += 222
		cut = Rect2(base+Vector2(221.75*(view%4)+1,1),Vector2(219.75,belt-1))
		pivot = base+Vector2(x,belt)
		art_scale = 1.04
		var hems := Hem.PHOTOGRAPHER if photo else Hem.VOLT
		if not planted and clip in hems:
			edge = hems[clip][view]
			origin = base


func _draw() -> void:
	blend.paint(self,_render_pose)


func _render_pose() -> void:
	if illustration:
		var simulation_time := illustration.time
		illustration.time = illustration_time
		illustration.paint()
		illustration.time = simulation_time
	elif planted:
		_still_legs()
	else:
		_stride()
	if not illustration: _torso()
	if action=="dash": return
	if shot>0 and trio: _launch()
	if reload_phase>=0: _reload()
	if skid>0: _scrape()
	if cast_time>0: _cast_fx()
	if special>0: _signature_fx()


func _still_legs() -> void:
	var bottom := 221. if not trio else (139. if cut.position.y==0 else 560.)
	var src := Rect2(cut.position.x,cut.end.y,cut.size.x,bottom-cut.size.y if not trio else bottom-cut.end.y)
	draw_set_transform(hip,0.,Vector2(mirror,1.))
	draw_texture_rect_region(sheet,Rect2((cut.position.x-pivot.x)*art_scale,0.,cut.size.x*art_scale,-hip.y),Rect2(src.position*2.,src.size*2.))
	draw_set_transform(Vector2.ZERO,0.)


func _stride() -> void:
	var near := 1 if travel.x>=0 else -1
	if absf(travel.x)<.3:
		near = 1 if cos(TAU*phase)*travel.y>0 else -1
	if dash_extension>0.:
		dash.sample(hero,dash_progress)
		if dash_extension>.5:
			near = -1 if launch_dir.x<0 else 1
			if launch_dir.y<-.7: near *= -1
	_leg(-near,false)
	draw_circle(hip+Vector2.DOWN*4,25,INK)
	draw_circle(hip+Vector2.DOWN*4,22,illustration.cloth if illustration else cloth)
	_leg(near,true)


func _leg(which: int, near: bool) -> void:
	var t := fposmod(phase+(.5 if which<0 else 0.),1.)
	var contact := lerpf(.5,.36,pace)
	var swing := maxf(0.,(t-contact)/(1.-contact))
	var ground := 1.-2.*minf(1.,t/contact)
	# Toe-off, folded recovery, knee drive, extension, then heel strike.
	var span := lerpf(40.,style[3],pace)
	var z := sin(PI*swing)
	var extension := lerpf(.725,.60,pace)
	var along := span*extension*ground if t<contact else -span*cos(PI*swing)*(extension+.58*z)
	var lift := z*lerpf(22.,style[4],pace)*(1.+.23*cos(PI*swing))
	# Match both ends of the swing to the planted boot angle.
	var roll := lerpf(-.18,.26,t/contact) if t<contact else lerpf(.26,-.18,swing)+.91*sin(TAU*swing)*z+.44*z
	var toe := lerpf(.34*sin(TAU*swing),roll,pace)
	var front := absf(travel.y)
	var rest := Vector2(which*(29.+absf(look.y)*6.),-11.-which*look.x*3.)
	if illustration:
		rest.x = which*(19.+absf(look.y)*5.)
	var active := Vector2(travel.x*along+which*front*25.,-11.-lift*(1.-.25*front)+travel.y*along*.32)
	var ankle := rest.lerp(active,stride*(1.-weight))
	ankle.x += which*stance*14.+travel.x*weight*10.
	ankle.y -= weight*which*travel.y*8.
	var socket := hip+Vector2(which*lerpf(16.,front*16.+2.,stride),-3.)
	var knee := socket.lerp(ankle,.48)
	var dir := lerpf(look.x,travel.x,stride)
	# Flex toward the movement direction while the heel kicks back.
	knee += Vector2(dir*(10.+z*stride*25.+stance*9.)+which*(6.+z*front*5.), -lift*stride*.35)
	knee.y += along*travel.x*dir*stride*-.17
	var turn := toe*stride*travel.x-weight*which*.22
	if gunslinger:
		# Recover heel first, then drive the knee forward before landing.
		# The ankle follows the original ground speed throughout stance.
		var swing_weight := z*stride*(1.-weight)
		var fold := swing_weight*(1.-smoothstep(.2,.65,swing))
		var thrust := swing_weight*smoothstep(.15,.6,swing)
		ankle.y += swing_weight*pace*16.-fold*4.
		ankle.x -= (fold*14.+swing_weight*pace*9.)*travel.x
		knee += Vector2(dir*(thrust*10.-fold*7.),-thrust*8.)
		knee.y = maxf(knee.y,socket.y+lerpf(9.,3.,pace)*stride)
		turn += travel.x*(fold*.17-thrust*.22)
	if dash_extension>0.:
		var leading := which==(-1 if launch_dir.x<0 else 1)
		var leg := dash.lead if leading else dash.rear
		var spread := which*absf(launch_dir.y)
		var depth := launch_dir.y*.31
		var target := Vector2(leg.z*launch_dir.x+spread*29.,-leg.w+depth*leg.z)
		var bend_at := Vector2(leg.x*launch_dir.x+spread*25.,-leg.y+depth*leg.x)
		ankle = ankle.lerp(target,dash_extension)
		knee = knee.lerp(bend_at,dash_extension)
		socket = socket.lerp(hip+Vector2(spread*16.,-3.),dash_extension)
		dir = lerpf(dir,launch_dir.x,dash_extension)
		turn = lerpf(turn,deg_to_rad(dash.toes.x if leading else dash.toes.y)*launch_dir.x,dash_extension)
	if action=="wall":
		# The planted boot travels backward relative to the hips at the
		# runner's speed. The other leg lifts and reaches for the next step.
		var u := maxf(0.,(t-.4)/.6)
		var reach_along := 42.-210.*t if t<.4 else lerpf(-42.,42.,smoothstep(0.,1.,u))
		var fold := sin(PI*u)
		ankle = travel*reach_along-Vector2(0,11.+fold*36.)
		knee = socket.lerp(ankle,.46)+Vector2(travel.x*(20.+fold*14.),-9.-fold*9.)
		turn = atan2(travel.y*signf(travel.x),absf(travel.x))+travel.x*fold*.5
	if action=="grind":
		var deck := Vector2(travel.x,travel.y*.52).normalized()
		ankle = deck*which*31.-Vector2(0,11)
		knee = socket.lerp(ankle,.45)+Vector2(look.x*17.+deck.x*which*7.,-6.)
		turn = atan2(deck.y*signf(deck.x),absf(deck.x))
	if action=="slide":
		# Leading heel out, trailing knee folded beneath the hips.
		var front_leg := which==(-1 if travel.x<0 else 1)
		var advance := 60. if front_leg else -24.
		ankle = Vector2(travel.x*advance+which*absf(travel.y)*18.,travel.y*advance*.30-10.)
		knee = socket.lerp(ankle,.48)+Vector2(travel.x*(3. if front_leg else 34.),-10. if front_leg else 6.)
		turn = travel.x*(-.55 if front_leg else .38)
	var shadow := Color.WHITE if near or front>.9 else Color(.70,.67,.79)
	var width := 19. if hero in ["hotwire","protagonist","photographer"] else 17.
	if hero=="highscore": width = 20.
	if illustration:
		ankle_positions[(which+1)/2] = ankle
		illustration.leg(socket,knee,ankle,turn,dir,which,shadow)
		return
	_segment(knee,ankle,width-3.,shade*shadow)
	_segment(socket,knee,width,cloth*shadow)
	# Pants pocket, piping and a bevelled knee. The patch follows the thigh
	# rather than spinning with the foot as it leaves the ground.
	var seam_dir := socket.direction_to(knee)
	var bend := clampf(seam_dir.x*.85,-.75,.75)
	var panel := knee.lerp(socket,.30)
	draw_set_transform(panel,-bend)
	var patch := PackedVector2Array([Vector2(-14,-11),Vector2(10,-11),Vector2(15,-5),Vector2(12,11),Vector2(-9,13),Vector2(-14,7)])
	draw_colored_polygon(patch,shade*shadow)
	draw_polyline(patch+PackedVector2Array([patch[0]]),INK,2.)
	draw_line(Vector2(-12,-7),Vector2(11,-7),seam*shadow,4.)
	draw_line(Vector2(-9,9),Vector2(8,7),cloth*shadow,3.)
	if hero=="protagonist":
		draw_line(Vector2(-5,3),Vector2(0,-3),Color("f7b787")*shadow,3.)
		draw_line(Vector2(0,-3),Vector2(6,2),Color("f7b787")*shadow,3.)
	elif hero=="photographer":
		draw_line(Vector2(-10,0),Vector2(12,0),cloth*shadow,5.)
		draw_circle(Vector2(2,1),2.,seam*shadow)
	else:
		draw_line(Vector2(-7,-1),Vector2(6,-1),accent*shadow,3.)
	draw_set_transform(Vector2.ZERO,0.)
	ankle_positions[(which+1)/2] = ankle
	_boot(ankle,turn,dir,which,shadow)


func _segment(a: Vector2,b: Vector2,r: float,color: Color) -> void:
	draw_line(a,b,INK,2.*r)
	draw_circle(a,r,INK)
	draw_circle(b,r,INK)
	draw_line(a,b,color,2.*r-6.)
	draw_circle(a,r-3.,color)
	draw_circle(b,r-3.,color)
	var edge_dir := a.direction_to(b).orthogonal()*(r-5.)
	if edge_dir.y>0: edge_dir *= -1.
	draw_line(a+edge_dir,b+edge_dir,color.lightened(.16),2.)


func _boot(at: Vector2,angle: float,dir: float,which: int,color: Color) -> void:
	var vertical := lerpf(travel.y if stride>.5 else look.y,launch_dir.y,dash_extension)
	var view := 1 if absf(dir)>.35 else (2 if vertical<0 else 0)
	var a: Array = BOOTS[hero][view]
	var src := Rect2(a[0],a[1],a[2],a[3])
	if hero in ["volt","photographer"]: src.position += Vector2(887,443.5)
	var flip := signf(dir) if view==1 else float(which)
	var size := src.size * (1.52 if trio else 1.02)
	draw_set_transform(at,angle,Vector2(flip,1.))
	draw_texture_rect_region(sole_sheet,Rect2(Vector2(-size.x*(.37 if view==1 else .5),11.-size.y),size),Rect2(src.position*2.,src.size*2.),color)
	draw_set_transform(Vector2.ZERO,0.)

# A linked shoulder, hand and head rig. Adjacent bands share their seam;
# elbows move with the held item while the face follows with less travel.
func _torso() -> void:
	var t := TAU*phase
	var pump := cos(t-.35)*stride if sprint or weapon=="" or (trio and shot<=0) else 0.
	var tuck := smoothstep(.02,.24,reload_phase)*(1.-smoothstep(.72,.98,reload_phase))
	pump *= 1.-dash_extension
	var cant := (-kick*.086 if not trio else sweep*.27)+tuck*.16
	cant *= 1.-dash_extension
	var contour := [Vector2(cut.position.x,cut.end.y)]
	if not edge.is_empty():
		contour[0].y = origin.y+edge[1]*.5
		for k in range(0,edge.size(),2):
			contour.append(origin+Vector2(edge[k],edge[k+1])*.5)
	contour.append(Vector2(cut.end.x,contour[-1].y))
	var last := PackedVector2Array()
	var prev := PackedVector2Array()
	for point in contour:
		var line := PackedVector2Array()
		var tex := PackedVector2Array()
		var x: float = (point.x-pivot.x)*mirror*art_scale
		var tip: float = (point.y-pivot.y)*art_scale
		for y in [-cut.size.y*art_scale,-85.,-54.,-22.,tip]:
			# Constrain the pitch at the ends of the barrel. The bands must
			# stay ordered even with recoil and a cast on the same tick.
			var hands := clampf(-y/49.,0.,1.)
			var head := 1.-smoothstep(-115.,-56.,y)
			var tail := smoothstep(1.,38.,y)
			var local := Vector2(x,y)
			local += Vector2(reach.x,clampf(reach.y+x*(side*cant+pump*.08),-29.,29.))*hands*(1.-head*.67)
			if weapon=="" or (trio and hero!="highscore" and shot<=0):
				local.x += pump*travel.x*10.*(1.-head)*hands
				local.y += pump*clampf(x*.13,-9.,9.)*(1.-head)*hands
			local.x += (sin(t-.5)*stride*4.+sweep*7.)*head
			local.y += sin(2.*t-1.)*tail*stride*5.
			line.append(hip+local.rotated(pitch))
			tex.append(Vector2(point.x,pivot.y+y/art_scale)*2./sheet.get_size())
		if not last.is_empty():
			for j in range(1,line.size()):
				draw_primitive(PackedVector2Array([last[j-1],line[j-1],line[j],last[j]]),PackedColorArray([Color.WHITE]),PackedVector2Array([prev[j-1],tex[j-1],tex[j],prev[j]]),sheet)
			if not face_parts.is_empty():
				_draw_face(last,line,prev,tex)
		last = line
		prev = tex


# Follow the exact two triangles of the face band, including the hand
# and head offsets during a shot, dash or skid.
func _draw_face(left: PackedVector2Array, right: PackedVector2Array, uv: PackedVector2Array, end: PackedVector2Array) -> void:
	var size := sheet.get_size()
	for part in face_parts:
		var points := PackedVector2Array()
		var coords := PackedVector2Array()
		for at in part[0]:
			var source: Vector2 = at/size
			var j := 1 if source.y<=uv[1].y else 2
			var t := (source-uv[j-1])/(end[j]-uv[j-1])
			var corner := right[j-1] if t.x>t.y else left[j]
			var point := left[j-1]*(1.-maxf(t.x,t.y))+right[j]*minf(t.x,t.y)
			points.append(point+corner*absf(t.x-t.y))
			coords.append(part[1]/size)
		draw_primitive(points,PackedColorArray([Color.WHITE]),coords,sheet)


func _launch() -> void:
	var t := 1.-shot/shot_length
	var hand := hip+Vector2(look.x*60.,-33.+look.y*15.)+reach
	var dir := Vector2(look.x,look.y*.6).normalized()
	if hero=="swarm":
		if illustration: hand = illustration.mount(true)
		var ring := hand+dir*(12.+t*19.)
		var tint: Color = illustration.flash_color if illustration else accent
		draw_arc(ring,6.+t*19.,t*PI,t*PI+TAU,6,Color(tint.lightened(.3),1.-t),3.)
		for i in [-1,1]:
			var wing: Vector2 = ring+dir.orthogonal()*i*8.
			draw_line(ring,wing-dir*(7.+sin(t*TAU)*5.),Color(Color("9efaff"),1.-t),4.)
	elif hero=="highscore":
		if illustration: return
		# The illuminated key travels down with the tapping hand.
		var key := hip+Vector2(look.x*32.+parity*7.,-10.+kick*4.)
		if look.y>-.5:
			draw_rect(Rect2(key-Vector2(6,4),Vector2(12,7)),Color.WHITE)
		for i in 5:
			var at := key+dir.rotated((i-2)*.39)*(13.+t*(28.+i*3.))
			draw_rect(Rect2(at,Vector2.ONE*(8.-t*4.)),Color(accent.lightened(.35),1.-t))


func _mag(at: Vector2,angle: float,alpha: float) -> void:
	draw_set_transform(at,angle)
	draw_rect(Rect2(-9,-15,18,32),Color(INK,alpha))
	draw_rect(Rect2(-6,-13,12,25),Color(Color("453752"),alpha))
	draw_rect(Rect2(-4,-9,4,14),Color(accent,alpha))
	draw_rect(Rect2(-11,11,22,7),Color(INK,alpha))
	draw_set_transform(Vector2.ZERO,0.)


func _reload() -> void:
	var t := reload_phase
	var mount := hip+Vector2(look.x*(38. if weapon=="pistol" else 24.),-12.+look.y*7.)
	if illustration: mount = illustration.mount(false)
	var drop := clampf((t-.16)/.43,0.,1.)
	if drop>0 and drop<1:
		_mag(mount+Vector2(-side*32.*drop,90.*drop*drop),side*(.3-2.4*drop),1.-smoothstep(.7,1.,drop))
	var insert := smoothstep(.40,.69,t)
	# The illustrated grip already contains the incoming magazine.
	if not illustration and t>.28 and t<.78:
		var palm := mount+Vector2(side*22.*sin(PI*insert),35.-38.*insert)
		var alpha := smoothstep(.28,.4,t)*(1.-smoothstep(.69,.78,t))
		_mag(palm,side*(.56-.36*insert),alpha)
		draw_line(palm+Vector2(-9,8),palm+Vector2(9,5),Color(INK,alpha),12.)
		draw_line(palm+Vector2(-7,7),palm+Vector2(7,4),Color(seam,alpha),6.)
	if t>.67 and t<.84:
		var click := (t-.67)/.17
		for i in [-1,1]:
			var ray := Vector2(i,-.5)
			draw_line(mount+ray*(10.+16.*click),mount+ray*29.,Color(accent,1.-click),3.)


func _scrape() -> void:
	var progress := 1.-skid/SKID
	for i in 7:
		var t := fposmod(progress*1.55+i*.37,1.)
		var trail := Vector2(travel.x,travel.y*.45)
		var point: Vector2 = ankle_positions[i%2]+Vector2(0,10)-trail*t*(46.+i*9.)-Vector2(0,(7.+i*3.)*sin(PI*t))
		draw_line(point,point+trail*(5.+i*1.7),Color(accent,(1.-progress)*(1.-t)),3.)
		draw_circle(point,1.8,Color(Color.WHITE,1.-progress))


func _signature_fx() -> void:
	var t := 1.-special/.38
	var center := hip-Vector2(0,35)
	var color := Color(accent,1.-t*t)
	var bearing := look.angle()
	match hero:
		"protagonist","volt":
			var tip := bearing+side*(1.-2.*t)
			for i in 2:
				draw_arc(center,72.+i*9.,tip-.57,tip+.57,16,color,4.-2.*i)
		"photographer":
			var lens := center+look*56.
			if illustration and illustration.has_method("lens"):
				if illustration.pose()!="camera" or illustration.view()==4: return
				lens = illustration.lens()
				color = Color(illustration.flash_color,1.-t*t)
			var radius := 9.+absf(t-.22)*76.
			for i in 4:
				var angle := i*PI*.5+t*.6
				draw_arc(lens,radius,angle,angle+1.2,8,color,4.)
			draw_circle(lens,16.*(1.-smoothstep(.18,.42,t)),Color.WHITE)
		"swarm":
			if illustration: color = Color(illustration.flash_color,color.a)
			for i in 6:
				var at := center+Vector2.from_angle(i*TAU/6.)*(75.+40.*t)
				draw_arc(at,19.*(1.-t),t,t+TAU,6,color,4.)
		"hotwire":
			if illustration and illustration.get_script()==ILLUSTRATIONS.tesla:
				color = Color(Color("a076ff"),color.a)
			for i in 12:
				var dir := Vector2.from_angle(i*TAU/12.+.2)
				draw_line(center+dir*(42.+80.*t),center+dir*(72.+70.*t),color,4.)
		"highscore":
			for i in 18:
				var at := center+Vector2((i%6-2.5)*23.,40.-(i/6)*31.-t*(80.+(i%5)*12.))
				draw_rect(Rect2(at,Vector2.ONE*(12.-7.*t)),color)


func _cast_fx() -> void:
	var t := 1.-cast_time/CAST
	var hand := hip+Vector2(look.x*53.,-32.+look.y*10.)+reach
	var fade := 1.-smoothstep(.45,1.,t)
	match gesture:
		"guard":
			for i in 3:
				var angle := t*3.+TAU*i/3.
				draw_arc(hip-Vector2(0,20),69.+10.*sin(PI*t),angle,angle+1.6,16,Color(tint,fade),4.)
		"slam","deploy":
			for i in [-1,1]:
				var toe := Vector2(i*25.,0.)
				draw_line(toe,toe+Vector2(i*23.,-70.)*(1.-t),Color(tint,fade),4.)
		"rush":
			for i in 3:
				var end := hip-Vector2(0,i*23.)
				draw_line(end,end-look*(40.+70.*t),Color(tint,fade*.72),5.)
		"strike":
			for i in 6:
				var ray := Vector2.from_angle(TAU*i/6.+t)
				var r := 12.+absf(t-.32)*83.
				draw_line(hand+ray*r,hand+ray*(r+10.),Color(tint,fade),3.)
			draw_circle(hand,12.*sin(PI*t),Color(Color.WHITE,fade))
