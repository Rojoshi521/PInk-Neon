extends Node2D
## One unshaded canvas per live rider. Nothing in the presentation queue owns
## a kill, a pickup, a hitbox or a damage calculation.
const Rules = preload("res://scripts/effects/impact_rules.gd")
const Paint = preload("res://scripts/effects/impact_art.gd")
const Flair = preload("res://scripts/effects/mastery_fx.gd")
const Numbers = preload("res://scripts/effects/damage_number.gd")
const Graphics = preload("res://scripts/graphics.gd")
const MAX_BURSTS := 48
const MAX_NUMBERS := 48
const MAX_BODIES := 14
const HOLD := .045
const SLOW := .42
const HIT_CUES := {"highscore":"pixel","hotwire":"clamp","photographer":"glass","swarm":"sting"}

class Burst:
	var pos := Vector2.ZERO
	var dir := Vector2.RIGHT
	var tint := Color.WHITE
	var age := 0.
	var duration := 0.
	var kind := ""
	var rider := ""
	var critical := false
	var weak := false
	var lethal := false
	var tier := 0
	var seed := 0
	var size := 1.
	var boss := ""
	var quality := 0
	var reward := 0
	var level := 0
	var silhouette: Texture2D
	var region: Rect2
	var silhouette_scale := Vector2.ONE

var active: Array[Burst] = []
var reserve: Array[Burst] = []
var sequence := 0
var number_count := 0
var bodies: Array[Tween] = []
var finale: Burst
var boss_name := ""
var burst_frame := -1
var used := 0
var camera: Camera2D
var hold_left := 0.
var slow_left := 0.
var owned_scale := 0.
var last_stop := -100
var stop_frame := -1
var last_rank := 0
var last_sound := -100
var sound_layers := 0
var last_kick := -100
var rider


func _ready():
	rider = get_parent()
	top_level = true
	global_position = Vector2.ZERO
	z_as_relative = false
	# Keep health bars (20) and the floating totals (21/22) above the sparks.
	z_index = 19
	material = preload("res://scripts/effects/effect_pool.gd").shared_material(true)
	Paint.prepare()
	for i in MAX_BURSTS: reserve.append(Burst.new())
	set_process(false)


func _exit_tree():
	release_clock()


func reset():
	# A fast chest selection can leave the arena before the title expires.
	release_clock()
	if is_instance_valid(camera) and camera.has_method("reset_impact"): camera.reset_impact()
	camera = null
	finale = null
	last_stop = -100
	last_kick = -100
	for f in active:
		f.silhouette = null
		reserve.append(f)
	active.clear()
	set_process(false)
	queue_redraw()


func _notification(what):
	if what==NOTIFICATION_PAUSED: release_clock()


func release_clock():
	if owned_scale and is_equal_approx(Engine.time_scale,owned_scale): Engine.time_scale = 1.
	owned_scale = 0.
	slow_left = 0.
	hold_left = 0.


func stop(ms: int):
	if not ms or not Settings.hitstop or get_tree().paused: return
	# A color wheel, scripted sequence or external slowdown keeps its clock.
	if not is_equal_approx(Engine.time_scale,1.) and (not owned_scale or not is_equal_approx(Engine.time_scale,owned_scale)): return
	var frame := Engine.get_physics_frames()
	if frame-last_stop<16 and ms<=last_rank: return
	if frame-last_stop<4 and ms<60: return
	last_rank = ms
	last_stop = frame
	stop_frame = Engine.get_process_frames()
	hold_left = ms*.001*Settings.hitstop*.01
	if ms>=150: slow_left = .49*Settings.hitstop*.01
	owned_scale = HOLD
	Engine.time_scale = owned_scale
	set_process(true)


func _process(delta: float):
	if owned_scale:
		if not is_equal_approx(Engine.time_scale,owned_scale) or not Settings.hitstop:
			release_clock()
		elif Engine.get_process_frames()==stop_frame:
			# The first delta was computed before the hit changed the clock.
			pass
		elif hold_left>0.:
			hold_left -= delta/owned_scale
			if hold_left<=0.:
				if slow_left>0.:
					owned_scale = SLOW
					Engine.time_scale = SLOW
				else: release_clock()
		else:
			slow_left -= delta/owned_scale
			if slow_left<=0.: release_clock()
	for i in range(active.size()-1,-1,-1):
		var f := active[i]
		f.age += delta
		if f.age<f.duration: continue
		if f==finale: finale = null
		f.silhouette = null
		reserve.append(f)
		active.remove_at(i)
	queue_redraw()
	if not active and not owned_scale: set_process(false)


func _draw():
	for f in active:
		if f.kind!="mastery": Paint.burst(self,f)
		if f.reward: Flair.paint(self,f.reward,f.rider,f.pos,f.dir,f.age/f.duration)


func show_reward(slot: int,at: Vector2,dir := Vector2.RIGHT,span := .58):
	var id := Run.mastery.worn(Run.character,slot)
	if not id or (slot!=Run.mastery.Slot.ENTRY and not visible_hit(at)): return
	var f := burst(at,dir,"mastery",Color.WHITE,span,slot in [Run.mastery.Slot.VICTORY,Run.mastery.Slot.ENTRY] or slot>=Run.mastery.Slot.AUG1)
	if f:
		f.rider = Run.character
		f.reward = id


func spell(id: String,target = null):
	var i: int = Run.mastery.Augments.BY_RIDER[Run.character].find(id)
	if i<0 or not Run.mastery.worn(Run.character,Run.mastery.Slot.AUG1+i): return
	var at: Vector2 = rider.global_position-Vector2(0,rider.height+84.)
	if typeof(target)==TYPE_OBJECT and is_instance_valid(target) and target is Node2D:
		at = target.global_position-Vector2(0,84.+float(target.get("height") if "height" in target else 0.))
	elif id in ["singularity","false_reality"]: at = rider.aim_point()
	show_reward(Run.mastery.Slot.AUG1+i,at,rider.facing_vector(),.68)


func visible_hit(at: Vector2) -> bool:
	return get_viewport_rect().grow(120.).has_point(get_canvas_transform()*at)


func burst(at: Vector2,dir: Vector2,kind: String,tint: Color,duration: float,priority := false) -> Burst:
	var frame := Engine.get_process_frames()
	if burst_frame!=frame:
		burst_frame = frame
		used = 0
	var cap := 12+Graphics.particles*14
	if not priority and (used>=3+Graphics.effects*2 or active.size()>=cap): return null
	if not reserve or active.size()>=cap+6: return null
	var f: Burst = reserve.pop_back()
	sequence += 1
	used += 1
	f.seed = sequence
	f.pos = at
	f.dir = dir
	f.kind = kind
	f.tint = tint
	f.duration = duration
	f.age = 0.
	f.rider = ""
	f.reward = 0
	f.boss = ""
	f.critical = false
	f.weak = false
	f.lethal = false
	f.tier = 0
	f.size = 1.
	f.quality = Graphics.particles
	f.level = Graphics.effects
	active.append(f)
	set_process(true)
	queue_redraw()
	return f


func sound(at: Vector2,id: String,gap := .06,pitch := 1.):
	if EnemyAudio.silent_simulation or not Settings.enemy_volume: return
	var frame := Engine.get_physics_frames()
	if last_sound!=frame:
		last_sound = frame
		sound_layers = 0
	if sound_layers>=4 and id!="kill_boss": return
	sound_layers += 1
	EnemyAudio.at(self,at,id,EnemyAudio.Lane.CONTACT,gap,pitch)


func _number_done():
	number_count -= 1


func number(n,at: Vector2,value: float,channel: String):
	var amount := roundi(value)
	if amount<=0: return
	var prior = n.hit_numbers.get(channel)
	if is_instance_valid(prior) and prior.target_id==n.get_instance_id() and prior.hit_channel==channel and prior.combine(amount): return
	var critical := channel=="crit"
	if number_count>=MAX_NUMBERS or (number_count>=32 and not critical): return
	var label := Numbers.take(Numbers) as Numbers
	label.target_id = n.get_instance_id()
	label.hit_channel = channel
	label.amount = amount
	label.critical = critical
	if channel!="shield":
		label.style = Run.mastery.worn(Run.character,Run.mastery.Slot.NUMBER)
		if label.style: label.rider = Run.character
	if channel=="shield": label.color = Color("6cc9ff")
	if channel=="ability": label.color = Color("c889ff")
	label.tree_exiting.connect(_number_done,CONNECT_ONE_SHOT)
	number_count += 1
	n.hit_numbers[channel] = label
	n.get_parent().add_child(label)
	label.global_position = at+Vector2(-30 if channel=="shield" else 20,-40 if critical else -9)


func shield(n,at: Vector2,push: Vector2,amount: float,broken: bool):
	if amount<=0. or not visible_hit(at): return
	var kind := "shatter" if broken else "shield"
	number(n,at,amount,"shield")
	burst(at,push.normalized(),kind,Rules.PALETTE[kind],.4 if broken else .16,broken)
	sound(at,kind,.085)


func hit(n,at: Vector2,direction: Vector2,info: Dictionary,damage: float,before: float,armored: bool,cracked: bool):
	var lethal: bool = n.health<=0.
	var on_screen := visible_hit(at)
	if not on_screen and not lethal: return
	var critical: bool = info.get("crit",false)
	var weak: bool = info.get("weak_point",false)
	var frame := Engine.get_physics_frames()
	if on_screen:
		number(n,at,damage,"crit" if critical else "ability" if info.get("ability",false) else "normal")
		if frame<n.next_fx and not (lethal or critical or weak or cracked): return
		# Automatic fire still accumulates every hit. Leave room to read the
		# last contact before layering another flash on the same target.
		n.next_fx = frame+(9 if critical else 6)
	var hero: String = Run.character if info.has("weapon") else ""
	var kind := Rules.impact(info,n.frozen_time>0.)
	var heavy := hero=="hotwire" or kind=="melee"
	var dir := direction.normalized()
	if dir==Vector2.ZERO: dir = rider.global_position.direction_to(n.global_position)
	if dir==Vector2.ZERO: dir = Vector2.RIGHT
	n.impact_direction = dir
	n.impact_style = kind
	n.impact_tier = Rules.overkill(damage,before) if lethal else 0
	n.impact_critical = critical
	if not on_screen: return
	var power := 1.25 if critical else .7
	if heavy or hero=="photographer" or kind in ["blast","crash","dash"]: power += .65
	elif hero=="volt": power *= .64
	elif info.get("weapon","")=="pistol": power += .23
	var color := Rules.hue(kind,hero,critical)
	n.flash_tint(color,dir,power)
	if not lethal:
		var f := burst(at,dir,kind,color,.22 if critical else .145,weak)
		if f:
			f.rider = hero
			f.size = power
			f.critical = critical
			f.weak = weak
			if critical and info.get("player",false) and Run.mastery.worn(Run.character,Run.mastery.Slot.CRIT):
				f.reward = 17
				f.rider = Run.character
			if critical and (weak or damage>n.max_health*.28): silhouette(n,f)
		if info.get("player",false): stop(Rules.stop_ms(critical,heavy,false,false))
	if cracked or armored:
		var metal := "plate" if cracked else "armor"
		burst(at,dir,metal,Rules.PALETTE[metal],.35 if cracked else .13,cracked)
		sound(at,metal,.08)
	else:
		var cue: String = HIT_CUES.get(hero,n.impact_material)
		sound(at,"zap" if kind=="shock" else "slam" if kind=="crash" else cue,.052)
	if weak or critical: sound(at,"weak" if weak else "crit",.09)
	if (weak or critical or heavy or kind=="crash") and frame-last_kick>=5:
		last_kick = frame
		camera = get_viewport().get_camera_2d()
		if camera and camera.has_method("impact"): camera.impact(dir,8. if weak else 4.5)


func silhouette(n,f: Burst):
	if f.level==0: return
	var frames = n.sprite.sprite_frames
	if frames and frames.has_animation(n.sprite.animation) and frames.get_frame_count(n.sprite.animation):
		f.silhouette = frames.get_frame_texture(n.sprite.animation,n.sprite.frame)
		if not f.silhouette: return
		f.region = Rect2(Vector2.ZERO,f.silhouette.get_size())
		f.silhouette_scale = n.sprite.scale
	elif "poses" in n.sprite and "atlas" in n.sprite and n.sprite.poses:
		f.silhouette = n.sprite.atlas
		f.region = n.sprite.poses[n.sprite.pose_index]
		f.silhouette_scale = Vector2(n.sprite.side,1.)*n.sprite.pixel_height/n.sprite.poses[0].size.y


func worn(n):
	var point: Vector2 = n.global_position-Vector2.DOWN*(n.height+n.nameplate_height*.52)
	if not visible_hit(point): return
	var mechanical: bool = n.impact_material in ["machine","boss"] or n.armor>0.
	burst(point,Vector2.UP,"smoke" if mechanical else "wound",Color("ffb852") if mechanical else Color("ff568b"),.34)


func finish(n,tween: Tween):
	var center: Vector2 = n.global_position-Vector2.DOWN*(n.height+n.nameplate_height*.42)
	var boss: bool = n.impact_material=="boss"
	var on_screen := visible_hit(center)
	if not boss and not on_screen:
		n.modulate.a = 0.
		tween.tween_interval(.6)
		return
	var tier: int = n.impact_tier
	var style := Rules.finish_style(n.impact_style,n.impact_critical,tier)
	var hero: String = Run.character if n._death_info.has("weapon") else ""
	var dir: Vector2 = n.impact_direction
	var tint: Color = Rules.FINALS[n.impact_id] if boss else Rules.hue(style,hero,n.impact_critical)
	stop(Rules.stop_ms(n.impact_critical,hero=="hotwire" or style=="melee",n.is_elite,boss))
	sound(center,"kill_"+n.impact_material,.075)
	if tier>=2 and not boss: sound(center,"overkill",.14,.98+.05*tier)
	if boss:
		# A chain reaction must never crowd the boss finale out of the pool.
		while active.size()>=18+Graphics.particles*14:
			var retired: Burst = active.pop_front()
			retired.silhouette = null
			reserve.append(retired)
	var f := burst(center,dir,style,tint,1.28 if boss else .55 if tier>0 else .41,true)
	if f:
		f.lethal = true
		f.tier = tier
		f.rider = hero
		f.critical = n.impact_critical
		f.weak = n._death_info.get("weak_point",false)
		if not boss and n._death_info.get("player",false):
			f.reward = Run.mastery.worn(Run.character,Run.mastery.Slot.FINISH)
			if not f.reward and f.critical: f.reward = Run.mastery.worn(Run.character,Run.mastery.Slot.CRIT)
			if f.reward: f.rider = Run.character
		f.size = 1.+tier*.24
		if f.critical or tier>=3 or style=="laser": silhouette(n,f)
		if boss:
			f.boss = n.impact_id
			finale = f
			boss_name = n.display_name.to_upper()
			camera = get_viewport().get_camera_2d()
			if camera and camera.has_method("finish_boss"): camera.finish_boss(center)
			var director = get_tree().get_first_node_in_group("run_director")
			if director and director.get("music") and director.music.has_method("impact_cut"): director.music.impact_cut()
	# Scene changes and despawns can kill a tween without a finished signal.
	for i in range(bodies.size()-1,-1,-1):
		if not bodies[i].is_valid(): bodies.remove_at(i)
	if bodies.size()>=MAX_BODIES and not boss:
		tween.tween_property(n,"modulate:a",0.,.13)
		return
	bodies.append(tween)
	var span := .62 if boss else .5
	tween.tween_method(Paint.fall.bind(n,style,dir,tier,n.sprite.scale,n.sprite.rotation,tint),0.,1.,span)
