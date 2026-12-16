extends Node2D
## Separate cast state for each echo. Player-only effects use the game's opponent debuffs.
const FX = preload("res://scripts/effects/cast_fx.gd")
const CYAN := Color("55e1ff")
var e
var slots := []
var cursor := 0
var next := 0.
var windup := 0.
var pending := {}
var point := Vector2.ZERO
var effects := {}
var previous := ""
var memory := []
var sample := 0.

func setup(actor):
	e = actor
	if not actor.rival.is_empty():
		for id in actor.rival.casts:
			var data = preload("res://scripts/run/augment_db.gd").get_aug(id)
			slots.append({"id":id,"label":data.name,"duration":data.cd,"left":0.,"charges":1,"cap":1,"equip":false})
		next = 1.5
		z_index = 5
		return
	var source = actor.rider.abilities
	var ids: Array = source.filled()
	ids.append(source.EQ)
	for i in ids:
		var data: Dictionary = source.aug(i)
		if data.is_empty(): continue
		slots.append({"id":data.id,"label":data.name,"duration":source.length(i),"left":0.,"charges":source.max_charges(i),"cap":source.max_charges(i),"equip":i==source.EQ})
	cursor = e.index%maxi(1,slots.size())
	next = 1.6+e.index*1.15
	z_index = 5

func has(id: String) -> bool:
	return effects.has(id)

func caption() -> String:
	return pending.get("label","")

func speed_mult() -> float:
	return (1.35 if e.trio.boost=="SPEED" else 1.)*(1.+e.surge_amt)*(1.6 if has("velocity") else 1.)*(1.5 if has("thruster_pack") else 1.)

func scaled(amount: float) -> float:
	var mult: float = e.DAMAGE_SCALE*Run.enemy_damage_mult()
	if has("deathmark"): mult *= 1.35
	if has("rupture"): mult *= 1.3
	if e.trio.pollen.has(e.player): mult *= 1.+e.build.passive_value("pollination")*.01
	return amount*mult

func hurt(amount: float, kind: String, push := 0., ability := true):
	var target = e.player
	if not is_instance_valid(target) or target.dead or not target.has_method("hit"): return
	if target.get("health")==null: return
	var hp: float = target.health
	target.hit(scaled(amount),target.global_position-Vector2(0,100+target.height),e.global_position.direction_to(target.global_position),{"attacker":e,"kind":kind,"knockback":push})
	if target.health<hp: e.build.dealt(hp-target.health,ability)
	if target.dead:
		if ability and e.build.syn("purple",2): e.build.reduce(1.)
		e.elimination()

func pulse(at: Vector2, radius: float, damage: float, tint: Color, push := 0.):
	FX.play(e.field,"spectral_pulse",at,radius,tint)
	if e.player.global_position.distance_to(at)<=radius: hurt(damage,"explosive",push)

func _heal(value: float):
	e.build.heal(value)

func bullet_speed_at(ground: Vector2) -> float:
	if has("time_fracture"): return .3
	if has("stasis_projector") and ground.distance_to(effects.stasis_projector.at)<=effects.stasis_projector.radius: return .25
	return 1.

func defend(info: Dictionary) -> bool:
	if not info.has("weapon") and info.get("kind")!="bullet": return false
	if info.get("weapon","")!="" and e.hero=="hotwire": return false
	if has("mirror_field") or has("magnetic_barrier"):
		if is_instance_valid(e.player) and not e.player.dead:
			e.launch_shot(e.player.global_position,25.,{"reflected":true})
		return true
	if has("hardlight_dome") and e.rider.global_position.distance_to(effects.hardlight_dome.at)>170 and e.global_position.distance_to(effects.hardlight_dome.at)<=170:
		return true
	for id in ["guardian_drone","interceptor_array"]:
		if has(id) and effects[id].tick<=0:
			effects[id].tick = .55
			return true
	return false

func tick(delta: float, sight: bool):
	sample -= delta
	if sample<=0:
		sample = .1
		memory.append([e.global_position,e.health,e.shield,e.ammo.duplicate(),e.trio.snapshot()])
		if memory.size()>31: memory.pop_front()
	for s in slots:
		if s.charges<s.cap:
			s.left -= delta*e.build.recharge()*(3. if not s.equip and e.build.timers.has("overdrive") else 1.)
			if s.left<=0:
				s.charges += 1
				s.left = s.duration if s.charges<s.cap else 0.
	for id in effects.keys():
		_tick_effect(id,delta)
	e.surge_amt = (.4 if e.health<e.max_health*.3 else .2) if has("adrenal_surge") else 0.
	queue_redraw()
	if windup>0:
		windup -= delta
		if windup<=0:
			if e.emp_timer<=0 and sight and e.player==e.rider:
				var selected := pending
				selected.charges -= 1
				if selected.left<=0: selected.left = selected.duration
				cast(selected.id)
				e.build.committed(selected)
				if not selected.equip and selected.id!="neural_echo": previous = selected.id
			pending = {}
			next = .5 if e.build.timers.has("overdrive") else 3.15
		return
	next -= delta
	if not sight or next>0 or e.emp_timer>0 or e.player!=e.rider: return
	for i in slots.size():
		var s = slots[cursor]
		cursor = (cursor+1)%slots.size()
		if s.charges<=0 or (s.id=="neural_echo" and previous==""): continue
		if s.id in ["cellular_repair","deja_vu","medical_station"] and e.health>=e.max_health*.9: continue
		var reach: float = {"repulsion":260.,"spectral_pulse":210.,"execution":420.}.get(s.id,INF)
		if e.global_position.distance_to(e.player.global_position)>reach*area(): continue
		pending = s
		point = e.player.global_position
		windup = .62 if e.rival.is_empty() else .95
		break

func _effect(id: String, seconds: float, at: Vector2, radius := 0.):
	if id not in ["satellite","black_hole"]:
		seconds *= e.build.mult("ability_dur")
		radius *= area()
	effects[id] = {"left":seconds,"at":at,"radius":radius,"tick":0.,"shots":0}

func _move(dest: Vector2, reach: float):
	var want: Vector2 = e.global_position.move_toward(dest,reach)
	var nav: RID = e.get_world_2d().navigation_map
	var spot := NavigationServer2D.map_get_closest_point(nav,want)
	if spot.distance_to(want)>110: return
	FX.play(e.field,"exit",e.global_position)
	e.global_position = spot
	e.on_piece = null
	e._update_height()
	FX.play(e.field,"blink",spot)

func ability_damage(id: String) -> float:
	if id=="rupture": return e.weapons[e.gun].damage*2.5*e.build.mult("dmg")
	var base: float = e.rider.abilities.DAMAGE.get(id,0.)
	if Run.equipment_level>=3 and id in ["sentry_turret","seeker_drone","rail_cannon"]: base *= 1.35
	return base*e.build.mult("ability_dmg")*(1.3 if e.build.timers.has("overdrive") else 1.)

func area() -> float:
	return e.build.mult("ability_area")*(1.25 if e.build.timers.has("overdrive") else 1.)

func cast(id: String, factor := 1.):
	var here: Vector2 = e.global_position
	var actor = e.rider
	var damage: float = ability_damage(id)*factor
	var dir := here.direction_to(point)
	e.cue(id)
	match id:
		"blackout","chromatic_override","lumen_transmitter":
			for lamp in e.field.lamps:
				if not is_instance_valid(lamp) or here.distance_to(lamp.global_position)>900: continue
				if id=="blackout": lamp.switch_off(8.*factor)
				else: lamp.force_colour("red",10.*factor)
			FX.play(e.field,id,here,900)
			if id!="blackout": _effect(id,10.*factor,here,330)
		"refraction": _effect(id,6.*factor,here,135)
		"spectral_pulse","repulsion":
			pulse(here,(260 if id=="repulsion" else 210)*area(),damage,CYAN,520. if id=="repulsion" else 260.)
			if id=="repulsion":
				actor.fire_timer = maxf(actor.fire_timer,.35)
				for shot in get_tree().get_nodes_in_group("net_player_shot"):
					if here.distance_to(shot.global_position+Vector2.DOWN*shot.height)<312: shot.queue_free()
		"false_reality","signal_scrambler":
			_effect(id,6.*factor,point,340)
		"cellular_repair": _effect(id,6.*factor,here)
		"life_drain": _effect(id,5.*factor,here)
		"contagion": actor._add_status("poison",scaled(damage),5.*factor,e.display_name)
		"adrenal_surge","velocity": _effect(id,6.*factor,here)
		"mutation":
			_effect(id,8.*factor,here)
			e.restore_shield(e.max_health*.4)
		"hardlight_dome": _effect(id,6.*factor,here,170)
		"mirror_field": _effect(id,3.*factor,here,130)
		"shield_surge":
			e.restore_shield(e.max_shield()*.5*factor)
			_effect(id,5.*factor,here)
		"singularity": _effect(id,2.*factor,here.move_toward(point,550.*e.build.mult("ability_range")),300)
		"time_fracture":
			actor._start_debuff("slow",2.5*factor,.7)
			_effect(id,2.5*factor,point,420)
		"neural_echo":
			if previous!="" and previous!=id: cast(previous,.75)
		"reboot_aug":
			for s in slots:
				if not s.equip and s.id!=id:
					s.charges = s.cap
					s.left = 0.
		"neural_hijack":
			actor.abilities.disrupt_augments(1.5*factor)
			actor._start_debuff("slow",.65,.8)
		"deja_vu":
			if not memory.is_empty():
				var old = memory.front()
				_move(old[0],3000.)
				e.health = old[1]
				e.nameplate.health = e.health
				e.shield = old[2]
				e.ammo = old[3].duplicate()
				e.trio.restore(old[4])
		"phase_dash","blink","kinetic_slam","kinetic_launchpad":
			e.invuln = .35
			_move(point+dir*120.,760.*e.build.mult("ability_range"))
			if id=="phase_dash" and Geometry2D.get_closest_point_to_segment(actor.global_position,here,e.global_position).distance_to(actor.global_position)<100: hurt(50.*factor,"melee")
			if id=="kinetic_slam": pulse(e.global_position,270*area(),damage,Color.ORANGE,500)
		"afterimage_aug":
			_effect(id,4.*factor,here,255)
			_move(here-dir*330.,330.)
		"rupture":
			e.launch_shot(point,damage,{"ability":true,"heavy":true,"rupture":true})
		"bullet_storm": e.storm_time = 5.*factor*e.build.mult("ability_dur")
		"deathmark": _effect(id,8.*factor,point)
		"ricochet_array":
			for i in 6:
				e.launch_shot(point,damage,{"ability":true,"bolt":true},Vector2.from_angle(TAU*i/6.)*98+Vector2.UP*110,true)
		"execution":
			if here.distance_to(actor.global_position)<420*e.build.mult("ability_range"): hurt(damage*(2. if actor.health<actor.max_health*.2 else 1.),"melee")
		"sentry_turret","medical_station","interference_drone": _effect(id,15.,here,400.)
		"seeker_drone": _effect(id,4./Run.Pace.PROJECTILE,here,105.)
		"rail_cannon": _effect(id,6.,here,110.)
		"thruster_pack": _effect(id,5.,here)
		"extraction_beacon": _effect(id,5.,here,100)
		"stasis_projector","nanite_canister": _effect(id,8.,point,320.)
		"guardian_drone","interceptor_array","portable_emitter": _effect(id,12.,here,175.)
		"magnetic_barrier": _effect(id,8.,here,145.)
		"life_support": _effect(id,10.,here)
		"spectrum_drone": _effect(id,15.,here,175.)
		_: push_error("Unknown echo ability "+id)

func _tick_effect(id: String,delta: float):
	var f = effects[id]
	f.left -= delta
	f.tick -= delta
	var actor = e.rider
	if id in ["guardian_drone","mirror_field","spectrum_drone","interference_drone","refraction","magnetic_barrier"]:
		f.at = e.global_position
	var dist: float = actor.global_position.distance_to(f.at)
	match id:
		"cellular_repair": _heal(e.max_health*.05*delta)
		"shield_surge": e.restore_shield(delta*actor.shield_regen*e.build.mult("shield_regen"))
		"mutation":
			if f.left<=0: e.shield = maxf(0,e.shield-e.max_health*.4)
		"life_drain":
			if f.tick<=0 and e.global_position.distance_to(actor.global_position)<850:
				f.tick = .5
				var before: float = actor.health+actor.shield
				hurt(ability_damage(id)*.5,"beam")
				_heal(maxf(0,before-actor.health-actor.shield))
		"false_reality","signal_scrambler":
			if dist<f.radius: actor._start_debuff("short_range",.25,.45)
		"interference_drone":
			if dist<f.radius and f.tick<=0:
				actor.abilities.disrupt_augments(.65)
				f.tick = 2.
		"stasis_projector":
			if dist<f.radius: actor._start_debuff("slow",.25,.65)
		"satellite":
			if f.left<=0: pulse(f.at,f.radius,175.,Color.GOLD)
		"singularity","black_hole":
			if dist<f.radius and actor.dash_timer<=0:
				actor.move_and_collide(actor.global_position.direction_to(f.at)*minf(dist,170.*delta))
			if f.left<=0: pulse(f.at,f.radius,80. if id=="black_hole" else ability_damage(id),CYAN)
		"afterimage_aug":
			if f.left<=0: pulse(f.at,f.radius,ability_damage(id),Color.ORANGE)
		"extraction_beacon":
			if f.left<=0: _move(f.at,3000)
		"velocity":
			if f.tick<=0:
				f.tick = .4
				pulse(e.global_position,125,12,Color.ORANGE)
		"sentry_turret","rail_cannon":
			if f.tick<=0 and f.shots<(3 if id=="rail_cannon" else 30):
				f.shots += 1
				f.tick = 2. if id=="rail_cannon" else .5
				var origin: Vector2 = f.at-e.global_position
				var b = e.launch_shot(actor.global_position,ability_damage(id),{"ability":true,"heavy":id=="rail_cannon"},Vector2(origin.x,-92))
				b.global_position.y += origin.y
				b.direction = f.at.direction_to(actor.global_position)
		"seeker_drone":
			f.at = f.at.move_toward(actor.global_position,delta*420*Run.Pace.PROJECTILE)
			if dist<100 or f.left<=0:
				pulse(f.at,200*area(),ability_damage(id),Color.RED)
				f.left = 0
		"medical_station","nanite_canister":
			if e.global_position.distance_to(f.at)<f.radius: _heal(6.*delta)
			if id=="nanite_canister" and dist<f.radius and f.tick<=0:
				f.tick = .5
				hurt(ability_damage(id)*.5,"hazard")
		"portable_emitter","spectrum_drone","chromatic_override","lumen_transmitter","refraction":
			if f.tick<=0 and e.global_position.distance_to(f.at)<f.radius:
				f.tick = 2.
				e.restore_shield(5.)
	if f.left<=0: effects.erase(id)

func _draw():
	if not is_instance_valid(e) or e.dead: return
	var copies: Array = e.build.images.duplicate()
	if "digital_twin" in e.build.gold: copies.append({"pos":e.global_position+Vector2(-88,30)})
	for copy in copies:
		var tex: Texture2D = e.sprite.sprite_frames.get_frame_texture(e.sprite.animation,e.sprite.frame)
		draw_set_transform(to_local(copy.pos)+e.sprite.position,0,e.sprite.scale)
		draw_texture(tex,e.sprite.offset-tex.get_size()*.5,Color(.95,.78,.24,.46))
		draw_set_transform(Vector2.ZERO)
	if windup>0:
		var at := to_local(point)
		draw_dashed_line(Vector2.UP*100,at,CYAN,3.,18.)
		draw_arc(at,90.,0,TAU*clampf(windup/(.62 if e.rival.is_empty() else .95),0.,1.),32,CYAN,6.)
	for id in effects:
		var f = effects[id]
		var at := to_local(f.at)
		if id=="life_drain": draw_line(Vector2.UP*95,to_local(e.rider.global_position)+Vector2.UP*95,Color.LIME,5.)
		if id=="afterimage_aug" or id=="false_reality":
			var frame: Texture2D = e.sprite.sprite_frames.get_frame_texture(e.sprite.animation,e.sprite.frame)
			draw_set_transform(at,0,e.sprite.scale)
			draw_texture(frame,e.sprite.offset-frame.get_size()*.5,Color(.4,.8,1.,.5))
			draw_set_transform(Vector2.ZERO)
		if id=="deathmark": draw_arc(to_local(e.rider.global_position)+Vector2.UP*185,24,0,TAU,4,Color.RED,5.)
		if f.radius>0:
			draw_set_transform(at,0,Vector2(1,.5))
			draw_circle(Vector2.ZERO,f.radius,Color(CYAN,.09))
			draw_arc(Vector2.ZERO,f.radius,0,TAU,40,CYAN,4)
			draw_set_transform(Vector2.ZERO)
			if id in ["rail_cannon","sentry_turret","seeker_drone","guardian_drone","spectrum_drone","interference_drone"]:
				draw_rect(Rect2(at-Vector2(32,92),Vector2(64,38)),Color("11263d"))
				draw_rect(Rect2(at-Vector2(32,92),Vector2(64,38)),CYAN,false,4)
				draw_circle(at-Vector2(0,72),8,Color.WHITE)

