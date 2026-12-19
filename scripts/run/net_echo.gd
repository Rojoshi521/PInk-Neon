extends "res://scripts/npc_wander.gd"
## Hostile rider. Read the loadout once, never spend the player's ammo, charges or continue.
const Shot = preload("res://scripts/run/net_shot.gd")
const DAMAGE_SCALE := .20
var rival := {}
var enraged := false
var warning := 0.
const RivalArt = preload("res://scripts/run/rival_art.gd")
const Entrance = preload("res://scripts/run/rival_entrance.gd")
var costume: RivalArt
var entrance: Entrance
var hero: String
var rider
var field
var index := 0
var weapons := {}
var gun := ""
var ammo := {}
var mags := {}
var reload_left := 0.
var reload_duration := 0.
@onready var motion := preload("res://scripts/rider_motion.gd").new()
var trio := preload("res://scripts/run/net_trio.gd").new()
var kit := preload("res://scripts/run/net_abilities.gd").new()
var sfx
var storm_time := 0.
var onslaught_time := 0.
var surge_amt := 0.
var current_spread := Run.CLAMP_ARC*.5
var volley := 0
var dash_left := 0.
var build := preload("res://scripts/run/net_chips.gd").new()
var dash_charges := 1
var dash_charge_timer := 0.
var dash_cooldown_timer := 0.
var dash_dir := Vector2.ZERO
var parried := false
var continued: bool:
	get: return build.extra_life_used
var invulnerable: float:
	get: return invuln
	set(value): invuln = value
var primed := false
var still := 0.
var frozen_until := 0.
var shadow := 0.
var shadow_cd := 0.
var lit := false
var focus := 0.
var hits := 0
var kills := 0
var previous := ""
var swap_time := 0.
var swap_cd := 0.
var quick := 0.
var invuln := 0.
var muzzle_dir := Vector2.RIGHT

func configure(actor,number: int,room,opponent := ""):
	rider = actor
	field = room
	hero = Run.character if opponent=="" else opponent
	index = number
	display_name = "Echo / "+Run.CHARACTERS[hero].name
	if rival.is_empty():
		weapons = actor.weapon_stats.duplicate(true)
	else:
		display_name = "Corrupted "+Run.CHARACTERS[hero].name
		for w in Run.CHARACTERS[hero].weapons:
			weapons[w] = actor.SLOT_STATS[w].merged(Run.CHARACTERS[hero].weapons[w])
	gun = weapons.keys()[number%weapons.size()]
	for w in weapons:
		mags[w] = rider.mag_size(w) if rival.is_empty() else (actor.pistol_mag if w=="pistol" else actor.rifle_mag)
		ammo[w] = mags[w]
	$Sprite.sprite_frames = actor.sprite.sprite_frames if rival.is_empty() else load(Run.CHARACTERS[hero].frames)
	$Sprite.offset = actor.sprite.offset
	$Sprite.scale = actor.base_scale
	$Sprite.modulate = Color(1.,1.,1.,.9)

func _ready():
	add_child(build)
	max_health = maxf(20.,max_health*build.mult("max_health")+(Run.harvest_health if rival.is_empty() else 0.))
	dash_charges = max_dash_charges()
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/net_echo.gdshader")
	hit_material.set_shader_parameter("phase",index*3.71)
	if not rival.is_empty():
		costume = RivalArt.new(hero)
		costume.clock = Entrance.DURATION
		entrance = Entrance.new(costume)
		nameplate_height = 225.
		nameplate.position.y = -height-nameplate_height
		nameplate.visible = warning<=0.
		sprite.visible = warning<=0.
		sprite.self_modulate = Color.WHITE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		hit_material.set_shader_parameter("corruption",1.)
		hit_material.set_shader_parameter("rival_tint",costume.tint)
		add_to_group("corrupted_rival")
	add_to_group("digital_echo")
	sfx = self
	trio.build = build
	add_child(trio)
	trio.reset()
	if entrance: trio.hide()
	sprite.add_child(motion)
	motion.use_parent_material = true
	motion.scale = Vector2.ONE*2.
	motion.configure(hero,sprite.sprite_frames)
	if costume:
		costume.attach(sprite)
	trio.signature_triggered.connect(motion.signature)
	kills = build.trio_kills
	if build.skill("nightfall"): shadow = 2.
	if hero=="highscore" and rival.is_empty():
		trio.combo = rider.trio.combo
		trio.boost = rider.trio.boost
		trio.duration = rider.trio.duration
	add_child(kit)
	kit.setup(self)
	fire_timer = .8+index*.52
	dash_cooldown_timer = 1.4+index*.53
	shield = max_shield()
	if build.skill("starter_cell"): restore_shield(20.)
	_set_state(State.CHASE)

func weapon() -> String:
	return gun

func weapon_range() -> float:
	return weapons[gun].range

func restore_shield(value: float):
	build.restore(value)

func max_shield() -> float:
	return build.shield_cap()

func max_dash_charges() -> int:
	return 1+int(build.add("dash_charges"))+int(rival.is_empty() and Run.sky_bonus)

func heal(amount: float):
	build.heal(amount)

func load_rounds(count: int):
	for w in ammo: ammo[w] = mini(mags[w],ammo[w]+count)

func dueling() -> bool:
	if hero!="volt" or not is_instance_valid(player): return false
	var nearby := int(global_position.distance_to(rider.global_position)<=500.)
	for decoy in get_tree().get_nodes_in_group("decoy"):
		if not decoy.dead and global_position.distance_to(decoy.global_position)<=500.: nearby += 1
	return nearby==1 or (nearby==2 and build.skill("twin_hunt"))

func _dash_interval() -> float:
	return rider.dash_cooldown_length() if rival.is_empty() else rider.dash_cooldown*build.mult("dash_cd")

func _start_dash():
	build.dash()
	if build.skill("rolling_draw"): quick = maxf(quick,2.)
	if build.skill("fast_feed"): load_rounds(2)
	if build.skill("blade_rush"): crescent(dash_dir)
	if build.skill("emergency_net"): trio.barrier = maxf(0.,trio.barrier-1.)
	if build.skill("pit_stop"): trio.cooling = 2.*build.mult("mag")
	dash_left = rider.dash_time
	dash_cooldown_timer = dash_left+.15
	if not build.timers.has("phantom"):
		dash_charges -= 1
		if dash_charge_timer<=0: dash_charge_timer = _dash_interval()

func light_hit(colour: String, light: Node) -> Variant:
	if dead or emp_timer>0 or frozen_time>0: return null
	var before := shield
	var result = super.light_hit(colour,light)
	shield = maxf(shield,before) if max_shield()>0 else 0.
	build.light(colour)
	return result

func cue(id: String, gap := .16, pitch := 1.):
	EnemyAudio.play(self,"echo/"+id,EnemyAudio.Lane.SPECIAL,gap,pitch)

func _use_ability(_strength: float) -> void:
	# Purple lamps accelerate the copied kit instead of triggering guard fire.
	kit.next = 0.

func _physics_process(delta: float):
	# The alert and the world animation share one clock. Freeze and time
	# dilation affect it together, while adrenaline cannot skip the warning.
	if entrance and not dead:
		if frozen_time<=0.:
			warning = maxf(0.,warning-delta*Run.enemy_time)
		if warning<=0.:
			sprite.show()
			nameplate.show()
			trio.visible = trio.specialized()
			entrance = null
		queue_redraw()
	super._physics_process(delta)

func _chase(delta: float):
	if not is_instance_valid(player) or player.dead or not is_instance_valid(field): return
	if warning>0:
		_face(player.global_position-global_position)
		return
	if not rival.is_empty() and not enraged and health<=max_health*.5:
		enraged = true
		kit.next = 0.
		_say("OVERLOAD","red")
		cue("overclock")
	var to := player.global_position-global_position
	var dist := to.length()
	var visible_target := _can_see_player(true)
	if visible_target or (not rival.is_empty() and not player.get("invisible")): _see_player_at()
	fire_timer -= delta*(1.25 if enraged else 1.)
	build.tick(delta)
	dash_cooldown_timer -= delta
	if dash_charges<max_dash_charges():
		dash_charge_timer -= delta
		if dash_charge_timer<=0:
			dash_charges += 1
			dash_charge_timer = _dash_interval() if dash_charges<max_dash_charges() else 0.
	swap_cd -= delta
	swap_time -= delta
	quick -= delta
	shadow_cd -= delta
	shadow = maxf(0.,shadow-delta)
	storm_time = maxf(0.,storm_time-delta)
	invuln = maxf(0.,invuln-delta)
	if reload_left>0:
		reload_left -= delta
		if reload_left<=0: ammo[gun] = mags[gun]
	trio.recover(delta)
	trio.tick(delta)
	kit.tick(delta,visible_target)
	if hero=="photographer":
		still = still+delta if velocity.length()<10 else 0.
		focus = minf(8. if build.skill("sharp_eye") else 5.,focus+delta) if visible_target else 0.
		if focus>=(.25 if build.skill("fast_shutter") else .5) and shadow_cd<=0 and player==rider and _framed_count()>=build.passive_value("freeze_frame"):
			var duration := .75 if build.skill("stop_motion") else .5
			frozen_until = build.clock+duration
			rider._start_debuff("slow",duration,.8)
			if build.skill("ice_pack"): restore_shield(10.)
			if build.skill("film_roll"):
				ammo[gun] = mags[gun]
				reload_left = 0.
			if build.skill("flash_point"): kit.hurt(20.,"flash",0.,false)
			shadow_cd = build.flash_cooldown(build.copies("passive_1"))
			cue("freeze_frame")
	if hero=="volt":
		var now: bool = build.lit
		if lit and not now and shadow_cd<=0:
			shadow = build.passive_value("shadow_walker")
			shadow_cd = 5. if build.skill("fade") else 8.
			cue("shadow_walker")
		lit = now
		if dash_charges>0 and dash_cooldown_timer<=0 and visible_target and dist<760 and root_timer<=0 and kit.windup<=0:
			dash_dir = to.normalized().orthogonal()*(1 if index%2 else -1)
			_start_dash()
			parried = false
	elif dash_charges>0 and dash_cooldown_timer<=0 and visible_target and root_timer<=0 and kit.windup<=0 and (dist<215 or (hero=="hotwire" and dist>470)):
		dash_dir = to.normalized() if hero=="hotwire" else -to.normalized()
		_start_dash()
	if dash_left>0:
		dash_left -= delta
		build.dash_step()
		velocity = dash_dir*rider.dash_speed*build.mult("dash_dist")
		if dash_dir.dot(to)<0: velocity *= 1.+build.power("retreat")
		_keep_off_ledges(delta)
		move_and_slide()
		_update_height()
		return
	var desired := minf(weapon_range()*.65,720. if hero=="photographer" else 520.)
	if not visible_target or dist>desired or absf(player.height-height)>45:
		_move_to(last_seen,chase_speed*kit.speed_mult()*build.speed(),delta,last_seen_piece)
	else:
		_stop()
		velocity = Vector2.ZERO
	if visible_target:
		_face(to)
		muzzle_dir = to.normalized()
		if fire_timer<=0 and reload_left<=0 and dist<=weapon_range() and kit.windup<=0 and trio.ready_to_attack():
			if hero!="hotwire" or absf(player.height-height)<45: _shoot()
	nameplate.name_text = kit.caption() if kit.windup>0 else display_name
	nameplate.name_color = Color("ffce5e") if kit.windup>0 else (Color("92eaff") if rival.is_empty() else Color("ff5368"))
	nameplate.status = "!" if kit.windup>0 else ""
	queue_redraw()

func _framed_count() -> int:
	var count := 1
	for decoy in get_tree().get_nodes_in_group("decoy"):
		var offset: Vector2 = decoy.global_position-global_position
		if not decoy.dead and offset.length()<=weapon_range() and absf(muzzle_dir.angle_to(offset))<.32:
			count += 1
	return count

func _muzzle() -> Vector2:
	if not trio.specialized():
		var anim := "aim_"+gun+"_"+facing
		if sprite.sprite_frames.has_animation(anim):
			var tex := sprite.sprite_frames.get_frame_texture(anim,0)
			if tex.has_meta("effect_origin"):
				return tex.get_meta("effect_origin")*sprite.scale+sprite.position
	return Vector2(muzzle_dir.x*45,-104-height)

func _shoot():
	var stats: Dictionary = weapons[gun]
	fire_timer = 1./(stats.shots_per_second*trio.rate()*build.rate()*(1.75 if storm_time>0 else 1.))
	var damage: float = stats.damage*build.damage()*(1.+surge_amt)*((1.+_damage_boost) if buffs.has("gun") else 1.)
	if quick>0 and gun=="rifle" and build.skill("fast_cycle"): fire_timer /= 1.25
	if shadow>0 and build.skill("night_blade"): fire_timer /= 1.2
	motion.fire(fire_timer,stats.recoil)
	if quick>0: damage *= 1.+build.passive_value("quickdraw")*.01
	var chance: float = rider.crit_chance+build.add("crit")
	var guaranteed := (primed and build.skill("snap_shot")) or (shadow>0 and build.skill("ambush"))
	if ammo[gun]==mags[gun] and build.skill("twin_aces"): guaranteed = true
	if dueling() and build.skill("stalker"): chance += .15
	if hero=="photographer":
		var cap := .4 if build.skill("sharp_eye") else .25
		var bonus := minf(cap,focus*build.passive_value("perfect_focus")*.01)
		chance += bonus
		guaranteed = (still>=1. and build.skill("still_life")) or (bonus>=cap and build.skill("deep_focus"))
		if frozen_until>build.clock and build.skill("cold_snap"): damage *= 1.25
		still = 0.
	var critical := guaranteed or randf()<chance
	if critical: damage *= rider.crit_multiplier*build.mult("crit_dmg")
	if dueling(): damage *= 1.+build.passive_value("lone_wolf")*.01
	if hero=="highscore": damage *= (1.+trio.bonus()*.01)*(1.35 if trio.boost=="DAMAGE" else 1.)
	if trio.specialized():
		damage *= trio.spend()
		trio.attack(muzzle_dir)
		if trio.heat>=10 and build.skill("redline"): damage *= 1.3
	else:
		if ammo[gun]==mags[gun]: damage *= 1.+build.power("first_impression")
		if storm_time<=0 and onslaught_time<=0: ammo[gun] -= 1
		if ammo[gun]==0 and build.skill("last_call"): damage *= 2.
	build.attack(damage)
	var shots := 2 if randf()<build.power("double_tap") else 1
	EnemyAudio.play(self,"echo/"+(gun if hero=="protagonist" else hero),EnemyAudio.Lane.ATTACK,.04,1.+trio.heat*.021)
	if hero=="hotwire":
		var offset := player.global_position-global_position
		if offset.length()<=weapon_range() and absf(muzzle_dir.angle_to(offset))<=deg_to_rad(current_spread) and _can_see_player(true):
			if build.skill("magnet"): restore_shield(2.)
			for i in shots:
				if player.get("health")==null: break
				var before: float = player.health+player.shield
				kit.hurt(damage,"melee",0.,false)
				if player.health+player.shield<before: build.on_hit(critical)
	else:
		var data := {"weapon":gun,"crit":critical,"pixel":hero=="highscore","stinger":hero=="swarm","launch":trio.launch}
		var muzzle := _muzzle()
		for i in shots: launch_shot(player.global_position,damage,data,muzzle,hero=="swarm")
		if (primed and build.skill("showdown")) or (trio.combo>=5 and build.skill("multiball")):
			for angle in [-.14,.14]:
				var extra = launch_shot(player.global_position,damage*.6,data,muzzle)
				extra.direction = extra.direction.rotated(angle)
		primed = false
		if not trio.specialized():
			var spark := MuzzleFlash.new()
			spark.color = Run.CHARACTERS[hero].accent
			spark.position = muzzle
			spark.rotation = muzzle_dir.angle()
			spark.size = .7
			add_child(spark)
	volley += 1
	var length: int = {"protagonist":4 if gun=="pistol" else 7,"volt":9,"photographer":2,"swarm":Run.HIVE_SIZE,"hotwire":5,"highscore":10}[hero]
	if volley>=length:
		volley = 0
		fire_timer += .55 if hero!="highscore" else .25
		if hero=="protagonist":
			gun = "pistol" if gun=="rifle" else "rifle"
			primed = true
			quick = 3. if build.skill("flash_draw") else 2.
			cue("quickdraw")
	if not trio.specialized() and ammo[gun]<=0:
		reload_duration = (rider.pistol_reload if gun=="pistol" else rider.rifle_reload)/build.mult("reload")/(1.+surge_amt)
		reload_left = reload_duration

func launch_shot(point: Vector2, base: float, data: Dictionary, muzzle := Vector2(0,-100), homing := false):
	var b := Shot.new()
	b.echo = self
	b.z_as_relative = false
	b.z_index = 6
	b.storm = storm_time>0
	b.info = data.duplicate()
	b.info.attacker = self
	b.info.kind = data.get("kind","bullet")
	var line := point-global_position-Vector2(muzzle.x,0)
	var spread := 1. if hero=="photographer" else 4.
	if data.has("weapon"):
		spread *= build.mult("spread")
		if build.skill("zoom_lens"): spread *= .5
		if (quick>0 and gun=="pistol" and build.skill("fan_fire")) or build.skill("long_shot") or (dueling() and build.skill("last_stand")) or build.skill("piercing_sting"):
			b.pierce = 1
		if onslaught_time>0: b.pierce = 99
	b.direction = line.normalized().rotated(deg_to_rad(randf_range(-spread,spread)))
	b.height = -muzzle.y
	b.height_rate = (player.height-height)/maxf(60.,line.length())
	b.max_distance = weapon_range() if data.has("weapon") else 1750.
	b.speed = 1900. if homing else weapons[gun].bullet_speed
	b.color = Run.CHARACTERS[hero].accent
	b.damage = kit.scaled(base)
	b.ricochet_left = data.get("pixel",false) or (data.has("weapon") and randf()<build.power("ricochet"))
	if homing: b.seeking = player
	if data.get("heavy",false): b.width = 3.
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc==player: continue
		b.exclude.append(npc.get_rid())
		for key in ["Hitbox","FeetHitbox"]:
			var sensor = npc.get_node_or_null(key)
			if sensor: b.exclude.append(sensor.get_rid())
	field.add_child(b)
	b.global_position = global_position+muzzle
	return b

func elimination():
	kills += 1
	build.elimination()
	match hero:
		"protagonist":
			var spare := "rifle" if gun=="pistol" else "pistol"
			if build.skill("pocket_ace"): ammo[gun] = mini(mags[gun],ammo[gun]+1)
			if build.skill("house_credit") and ammo[spare]>=mags[spare]: restore_shield(5.)
			if build.skill("jackpot") and kills%5==0: load_rounds(999)
			ammo[spare] = mini(mags[spare],ammo[spare]+maxi(1,roundi(mags[spare]*build.passive_value("encore")*.01)))
			cue("encore")
		"volt":
			if dueling() and build.skill("pressure"): heal(6.)
			if shadow>0 and build.skill("phantom"): shadow = minf(6.,shadow+1.)
		"swarm","hotwire","highscore":
			trio.killed(player)

func connected(target,info: Dictionary,amount: float):
	if target.dead: elimination()
	if info.get("stinger",false): trio.mark(target,amount,info)
	if info.get("rupture",false): kit._effect("rupture",6.,target.global_position)
	if kit.has("mutation"): restore_shield(amount*.4)
	if not info.has("weapon"): return
	build.on_hit(info.get("crit",false))
	if hero=="protagonist" and swap_cd<=0:
		if swap_time>0 and previous!=info.weapon:
			var radius := 240. if build.skill("blast_zone") else 160.
			var power := build.passive_value("hot_swap")*build.mult("dmg")
			kit.pulse(target.global_position,radius,power,Color.HOT_PINK)
			if build.skill("aftershock"):
				get_tree().create_timer(.4,false,true).timeout.connect(_aftershock.bind(target.global_position,radius,power*.5))
			if build.skill("live_ammo"): load_rounds(3)
			if build.skill("blast_guard"): restore_shield(8.)
			swap_cd = 2. if build.skill("chain_fuse") else 5.
			swap_time = 0.
			previous = ""
			cue("hot_swap")
			return
		previous = info.weapon
		swap_time = 6. if build.skill("long_fuse") else 3.
	if hero=="photographer":
		if info.get("crit",false) and build.skill("trip_wire"): shadow_cd = maxf(0.,shadow_cd-.5)
		hits += 1
		if hits>=build.trigger_interval("double_exposure"):
			hits = 0
			cue("double_exposure")
			var delay := .05 if build.skill("time_lapse") else .15
			var repeat_damage := amount*(build.passive_value("double_exposure")*.01+(.25 if build.skill("burn_in") else 0.))
			get_tree().create_timer(delay,false,true).timeout.connect(_print_hit.bind(target,repeat_damage))
			if build.skill("triple_print"):
				get_tree().create_timer(delay+.25,false,true).timeout.connect(_print_hit.bind(target,repeat_damage))
			if build.skill("backup_film"): load_rounds(2)
			if build.skill("light_leak"): kit.pulse(target.global_position,175.,25.,Color.ORANGE)

func _aftershock(at: Vector2,radius: float,power: float):
	if not dead and is_instance_valid(player) and is_instance_valid(field):
		kit.pulse(at,radius,power,Color.HOT_PINK)

func _print_hit(target,amount: float):
	if not dead and is_instance_valid(target) and not target.dead:
		target.hit(amount,target.global_position-Vector2(0,95),muzzle_dir,{"attacker":self,"kind":"echo"})

func crescent(dir: Vector2):
	var damage := (build.passive_value("perfect_step")+(20. if build.skill("sharpen") else 0.))*build.mult("dmg")
	var b = launch_shot(global_position+dir*460.,damage,{"heavy":true,"kind":"melee","crescent":true})
	b.direction = dir
	b.max_distance = 460.
	b.speed = 460./.36

func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	if dead or invuln>0: return
	if dash_left>0:
		if hero=="volt" and not parried and info.get("weapon","")!="":
			parried = true
			cue("perfect_step")
			crescent(-direction)
			if build.skill("edge_dance"): restore_shield(10.)
			if build.skill("quick_feet"): dash_charge_timer = maxf(0.,dash_charge_timer-1.)
			if build.skill("smoke_step"): shadow = maxf(shadow,1.)
			if build.skill("cross_cut"): crescent(direction)
			if build.skill("petal_storm"):
				for angle in [-.48,.48]: crescent((-direction).rotated(angle))
		return
	if trio.block() or kit.defend(info): return
	var before := health
	damage = build.incoming(damage,info)
	if damage<=0: return
	trio.combo = trio.combo/2 if build.skill("save_state") else 0
	super.hit(damage,point,direction,info)
	if dead: return
	if not build.second_used and build.has("second_skin") and before>=max_health*.3 and health<max_health*.3:
		build.reserves.add_timed(build.power("second_skin"),8.)
		build.second_used = true
	build.survive()

func _absorb_damage(damage: float, point: Vector2) -> float:
	var extra_shield: float = build.reserves.absorb(damage)
	damage -= extra_shield
	if extra_shield>0. and is_instance_valid(_impact_fx):
		_impact_fx.shield(self,point,impact_direction,extra_shield,shield<=0. and build.reserves.total()<=0.)
	var before := shield
	damage = super._absorb_damage(damage,point)
	if before>shield: damage = build.shield_hit(before-shield,damage)
	var extra := minf(damage,build.overheal)
	build.overheal -= extra
	return damage-extra

func stagger(seconds: float, push := Vector2.ZERO) -> void:
	if not build.timers.has("aegis"): super.stagger(seconds,push)

func _go_down():
	if build.survive(): return
	if hero=="highscore" and not continued and trio.revive():
		nameplate.health = health
		return
	if kit.has("life_support"):
		kit.effects.erase("life_support")
		health = max_health*.15
		nameplate.health = health
		invuln = 1.
		_say("1 UP","purple")
		return
	super._go_down()
	remove_from_group("digital_echo")
	create_tween().tween_interval(.65).finished.connect(queue_free)

func _update_animation(delta: float):
	_update_hit_feedback(delta)
	if entrance: return
	hit_material.set_shader_parameter("phase",build.clock+index*3.71)
	sprite.modulate.a = .17 if shadow>0 else (.55 if invuln>0 else .9)
	var direction := Vector2.DOWN.rotated(-["s","se","e","ne","n","nw","w","sw"].find(facing)*PI/4.)
	var reload_t := 1.-reload_left/reload_duration if reload_left>0 and reload_duration>0 else -1.
	motion.step(self,delta,"dash" if dash_left>0 else "walk",direction,reload_t)
	if costume:
		costume.update(self,delta,direction)
	var moving := velocity.length()>5.
	var aim := "aim_"+gun
	var poses := [aim+"_walk" if moving else aim,aim,"walk" if moving else "idle","idle"]
	if trio.attack_time>0: poses.push_front("attack_walk" if moving else "attack")
	if dash_left>0: poses = ["dash_"+gun,"dash","run"]+poses
	for pose in poses:
		var anim: String = pose+"_"+facing
		if sprite.sprite_frames.has_animation(anim):
			if sprite.animation!=anim or not sprite.is_playing(): sprite.play(anim)
			break

func _draw():
	super._draw()
	if dead or not is_instance_valid(player): return
	if entrance:
		entrance.draw(self,Vector2(0,-height),sprite.scale.x*2.,Entrance.DURATION-warning)
		return
	if not rival.is_empty():
		var radius := 63.
		draw_set_transform(Vector2(0,-height),0,Vector2(1,.5))
		for i in 4:
			var a := i*PI*.5+build.clock*(2. if enraged else .65)
			draw_arc(Vector2.ZERO,radius,a,a+1.1,12,Color("ff375c"),8. if enraged else 4.)
		draw_set_transform(Vector2.ZERO)
	var meters_y := -height-nameplate_height+10.
	if shield>0 or build.reserves.total()>0:
		draw_rect(Rect2(-41,meters_y,82*minf(1.,(shield+build.reserves.total())/maxf(1.,max_shield())),4),Color.CYAN)
	for spot in build.trail: draw_circle(to_local(spot.pos),24.,Color(1,.5,.1,.36))
	if hero=="photographer" and fire_timer<.32 and reload_left<=0:
		draw_dashed_line(Vector2(0,-100-height),to_local(player.global_position)-Vector2(0,100+player.height),Color("ffb634"),3,16)
	if reload_left>0:
		draw_rect(Rect2(-41,meters_y+7.,82.*(1.-reload_left/reload_duration),5),Color.GOLD)
	if hero=="hotwire" and fire_timer<.23:
		draw_arc(Vector2(0,-100-height),weapon_range(),muzzle_dir.angle()-deg_to_rad(current_spread),muzzle_dir.angle()+deg_to_rad(current_spread),32,Color(1,.22,.24,.7),3)

