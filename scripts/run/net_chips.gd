extends "res://scripts/run/run.gd"
## A private loadout per hostile rider. Reuse Run's stack limits, powers, corrupted
## penalties and cumulative tier calculations without initializing a second profile.
var e
var reserves := preload("res://scripts/player_shields.gd").new()
var timers := {}
var reactive := []
var overheal := 0.
var reserve := 0.
var shield_bank := 0.
var reservoir := 0.
var aegis_charge := 0.
var absorbed := 0.
var second_used := false
var quiet := 0.
var moving := 0.
var engine := 0.
var lit := false
var exposure := 0.
var spectrum := 0.
var phantom := 0.
var crossed := false
var rush := 0
var momentum := 0
var hits := 0
var crits := 0
var attacks := 0
var casts := 0
var used := {}
var clock := 0.
var trail := []
var images := []
var history := []
var repeats := []

func _ready() -> void:
	e = get_parent()
	if e.rival.is_empty():
		character = Run.character
		prestige = Run.prestige
		augments = Run.augments.duplicate()
		equipment = Run.equipment
		loadout_done = Run.loadout_done
		chips.assign(Run.chips)
		gold.assign(Run.gold)
		capacitor_slots.assign(Run.capacitor_slots)
		grid_bonus = Run.grid_bonus
		trio_kills = Run.trio_kills
		extra_life_used = Run.extra_life_used
		skills.learned[character] = Run.skills.learned.get(character,[]).duplicate()
		_skill_mods = skills.modifiers(character,CHARACTERS[character].passives)
	else:
		character = e.hero
		chips.append(e.rival.chip)
		for key in e.rival.skills: _skill_mods["skill_"+key] = true
	_rebuild()
	reserves.build = self
	reserves.hostile = true
	timers.satellite = 12.

func shield_cap() -> float:
	if drawback("system_failure"): return 0.
	return e.rider.starting_shield(character)*mult("max_shield")*(2. if timers.has("aegis") else 1.)

func restore(amount: float):
	var before: float = e.shield
	if before>=shield_cap(): return
	e.shield = minf(shield_cap(),before+amount)
	reserves.check_rearm(e)
	if e.shield>=shield_cap(): reserves.on_refill(e)
	if has("symbiosis"):
		shield_bank += e.shield-before
		while shield_bank>=10:
			shield_bank -= 10.
			heal(power("symbiosis"))

func heal(amount: float, vampire := false):
	if amount<=0 or e.dead: return
	amount *= mult("heal_recv")*(.5 if drawback("black_heart") else 1.)
	var extra := maxf(0.,amount+e.health-e.max_health)
	e.health = minf(e.max_health,e.health+amount)
	e.nameplate.health = e.health
	if syn("green",3): overheal = minf(e.max_health*.5,overheal+extra)
	if vampire and extra>0: reserves.add_timed(extra,5.)
	if syn("green",4) and not timers.has("rebirth"):
		reserve = minf(1.,reserve+amount/(e.max_health*.75))

func survive() -> bool:
	if e.health>=e.max_health*.25: return false
	if reserve>=1.:
		reserve = 0.
		timers.rebirth = 8.
		e.health += e.max_health*(.2 if drawback("black_heart") else .4)
		e._say("REBIRTH","green")
	if timers.has("rebirth"):
		e.health = maxf(1.,e.health)
	elif e.health<=0 and "time_debt" in gold and not timers.has("debt") and not history.is_empty():
		var old = history.front()
		e.global_position = old[0]
		e.health = old[1]
		e.shield = old[2]
		e.ammo = old[3].duplicate()
		e.trio.restore(old[4])
		e.invuln = 1.
		timers.debt = 90.
		e._say("TIME DEBT","blue")
	else: return false
	e.nameplate.health = e.health
	return true

func incoming(amount: float, info: Dictionary) -> float:
	var kind = info.get("kind","bullet")
	if kind in ["bullet","beam"]:
		var mirror := "mirror_universe" in gold and randf()<.5
		if mirror or (timers.has("aegis") and randf()<.5):
			e.launch_shot(e.player.global_position,amount*(3. if mirror else 1.),{"reflected":true})
			return 0.
		amount *= mult("proj_taken")
	elif kind=="explosive": amount *= mult("expl_taken")
	if kind in ["bullet","explosive","melee"]: amount *= 100./(100.+add("armor"))
	if e.dueling() and skill("duel_guard"): amount *= .8
	if e.trio.heat>=5 and skill("grounded"): amount *= .85
	quiet = 0.
	amount *= mult("dmg_taken")*(1.-.03*reactive.size())
	if syn("blue",2):
		if reactive.size()>=10: reactive.pop_front()
		reactive.append(5.)
	return amount

func shield_hit(amount: float, spill: float) -> float:
	spill = reserves.on_damage(e,spill)
	if syn("blue",3):
		reservoir += amount
		if reservoir>=100:
			reservoir = 0.
			e.kit.pulse(e.global_position,220.,shield_cap()*.6,Color.CYAN)
	if syn("blue",4):
		if timers.has("aegis"): absorbed += amount
		else:
			aegis_charge += amount
			if aegis_charge>=300:
				aegis_charge = 0.
				timers.aegis = 8.
				e.shield = shield_cap()
				e._say("AEGIS","blue")
	return spill

func tick(dt: float):
	clock += dt
	quiet += dt
	for key in timers.keys():
		timers[key] -= dt
		if timers[key]<=0:
			timers.erase(key)
			if key=="aegis":
				absorbed = 0.
				e.shield = minf(e.shield,shield_cap())
			if key=="rush": rush = 0
			if key=="momentum": momentum = 0
	for i in range(reactive.size()-1,-1,-1):
		reactive[i] -= dt
		if reactive[i]<=0: reactive.remove_at(i)
	reserves.tick(e,dt)
	overheal = maxf(0.,overheal-3.*dt)
	e.onslaught_time = maxf(0.,e.onslaught_time-dt)
	var active: bool = e.velocity.length()>5
	moving = moving+dt if active else 0.
	if syn("orange",2): engine = clampf(engine+(dt/4. if active else -dt/3.),0.,1.)
	if syn("orange",4) and not timers.has("phantom"): phantom += e.velocity.length()*dt/6000.
	var was := lit
	lit = e._in_light()
	if was and not lit: reserves.leave_light(e)
	exposure = clampf(exposure+dt*(e.rider.exposure_rate*mult("exposure_gain") if lit else -20.),0.,100.)
	if lit and syn("pink",4) and not timers.has("sovereign"):
		spectrum += dt
		if spectrum>=8:
			spectrum = 0.
			timers.sovereign = 8.
			light("all")
			e._say("SOVEREIGN","pink")
	var regen := power("regenerator")
	if lit: regen += power("photosynthesis")
	if quiet>=6: regen += power("pacemaker")
	if syn("green",2) and e.health<e.max_health*.3: regen *= 2.
	if timers.has("rebirth"): regen += e.max_health*.05
	if regen>0 and e.health<e.max_health: heal(regen*dt)
	var rate := 0. if active else power("static_shield")
	if quiet>=e.rider.shield_delay-power("jumpstart"): rate += e.rider.shield_regen*mult("shield_regen")
	if rate>0: restore(dt*rate)
	for copy in repeats.duplicate():
		if clock>=copy.at:
			repeats.erase(copy)
			e.kit.cast(copy.id,copy.factor)
	for list in [images,trail]:
		while not list.is_empty() and list.front().until<=clock: list.pop_front()
	if not timers.has("burn"):
		for spot in trail:
			if spot.pos.distance_to(e.player.global_position)<80:
				timers.burn = .25
				e.kit.hurt(4.5*mult("dmg"),"melee")
				break
	if "time_debt" in gold and not timers.has("sample"):
		timers.sample = .1
		history.append([e.global_position,e.health,e.shield,e.ammo.duplicate(),e.trio.snapshot()])
		if history.size()>51: history.pop_front()
	if "satellite" in gold and not timers.has("satellite"):
		timers.satellite = 12.
		e.kit._effect("satellite",.85,e.player.global_position,290.)

func light(colour: String):
	var all := colour=="all" or "neon_god" in gold
	if not all and not syn("pink",2): return
	var duration := (8. if syn("pink",3) else 4.)*mult("buff_time")
	if all or colour=="red": timers.gun = duration
	if all or colour=="orange": timers.speed = duration
	if all or colour=="green": heal(10.)
	if all or colour=="blue": reserves.add_timed(20.,duration+2.)
	if all or colour=="purple": reduce(2.)

func speed() -> float:
	var m := mult("move")*(1.+engine*.25)*(1.+minf(1.,moving/5.)*power("momentum_drive"))
	if not lit: m *= 1.+power("nightcrawler")
	if (e.dueling() and skill("hunter")) or (e.trio.heat>=5 and skill("momentum")): m *= 1.15
	if timers.has("phantom"): m *= 1.3
	if timers.has("speed"): m *= e.rider.speed_boost
	if has("strafe") and e.fire_timer>0: m *= 1.-power("strafe")
	return m

func dash():
	crossed = false
	if phantom>=1.:
		phantom = 0.
		timers.phantom = 8.
		e._say("PHANTOM","orange")
	if "gold_afterimage" in gold or timers.has("phantom"):
		images.append({"pos":e.global_position,"until":clock+3.})
	if has("combat_roll"):
		if e.trio.specialized(): e.trio.combat_roll(power("combat_roll"))
		else: e.ammo[e.gun] = mini(e.mags[e.gun],e.ammo[e.gun]+maxi(1,floori(e.mags[e.gun]*power("combat_roll"))))

func dash_step():
	if syn("orange",3): trail.append({"pos":e.global_position,"until":clock+1.})
	if not crossed and e.global_position.distance_to(e.player.global_position)<95:
		crossed = true
		if syn("orange",3) and e.player==e.rider: e.rider._start_debuff("slow",.35,.8)
		if has("impact_dash"): e.kit.hurt(power("impact_dash")*mult("dmg"),"melee")

func rate() -> float:
	var clamp_rate := 1.+add("reload")*.5 if character=="hotwire" else 1.
	return clamp_rate*mult("fire_rate")*(1.+.05*rush)*(1.5 if e.onslaught_time>0 else 1.)

func damage() -> float:
	var m := mult("dmg")*(1.+momentum*power("momentum"))
	if not lit: m *= 1.+power("darkwalker")
	if timers.has("gun"): m *= 1.25
	if e.onslaught_time>0: m *= 1.25
	if "gambler" in gold: m *= randf_range(.25,4.)
	return m*(1.+.5*overheal/e.max_health)*(1.+minf(.5,absorbed/200.))

func attack(base: float):
	attacks += 1
	if "bullet_heaven" in gold and attacks%5==0:
		for i in 12:
			var b = e.launch_shot(e.player.global_position,base*.6,{})
			b.direction = e.muzzle_dir.rotated(i*TAU/12)
			b.color = Color.GOLD
	if "black_hole" in gold and attacks%10==0:
		e.kit._effect("black_hole",2.,e.global_position.move_toward(e.player.global_position,660),300.)
	if "digital_twin" in gold: copy_attack(e.global_position+Vector2(-88,30),base*.4)
	for image in images: copy_attack(image.pos,base)

func copy_attack(origin: Vector2, base: float):
	if character=="hotwire":
		var offset: Vector2 = e.player.global_position-origin
		if offset.length()<=e.weapon_range() and absf(e.muzzle_dir.angle_to(offset))<=deg_to_rad(e.current_spread):
			e.kit.hurt(base,"melee",0.,false)
	else:
		var b = e.launch_shot(e.player.global_position,base,{"pixel":character=="highscore"})
		b.global_position = origin-Vector2(0,100+e.height)
		b.direction = origin.direction_to(e.player.global_position)
		b.color = Color.GOLD

func dealt(hp: float, ability := false):
	if "vampire_lord" in gold: heal(hp*.05,true)
	if timers.has("rebirth"): heal(hp*.08)
	if timers.has("marked"): heal(hp*power("parasite"))
	if ability and has("parasite"): timers.marked = 6.

func on_hit(critical: bool):
	if syn("red",4) and e.onslaught_time<=0:
		hits += 1
		if hits>=30:
			hits = 0
			e.onslaught_time = 6.
			e._say("ONSLAUGHT","red")
	if timers.has("sovereign"): e.kit.pulse(e.player.global_position,70.,10.*mult("dmg"),Color.HOT_PINK)
	if not critical: return
	crits += 1
	reduce(power("feedback_loop"))
	if has("transfusion") and randf()<.25: heal(power("transfusion"))
	if syn("red",3):
		e.launch_shot(e.player.global_position,15.*mult("dmg"),{})
		if crits%10==0: e.kit.pulse(e.player.global_position,160.,40.*mult("dmg"),Color.RED)

func elimination():
	if syn("red",2):
		rush = mini(5,rush+1)
		timers.rush = 5.
	if e.onslaught_time>0: e.onslaught_time = minf(12.,e.onslaught_time+.5)
	if syn("green",2): heal(e.max_health*.01)
	if has("vampire"): heal(power("vampire"))
	if has("momentum"):
		momentum = mini(5,momentum+1)
		timers.momentum = 6.
	if (syn("orange",3) and e.dash_left>0) or randf()<power("kinetic_recovery"):
		e.dash_charges = mini(e.max_dash_charges(),e.dash_charges+1)

func recharge() -> float:
	var m := 1.+power("temporal_shift") if moving==0 else 1.
	return m*(1.+power("photonic_charge")*exposure*.01)

func reduce(seconds: float, except = null):
	for s in e.kit.slots:
		if not s.equip and s!=except: s.left = maxf(0.,s.left-seconds)

func committed(slot: Dictionary):
	if slot.equip: return
	casts += 1
	if syn("purple",2): reduce(1.5,slot)
	if syn("purple",3) and casts%4==0: repeats.append({"id":slot.id,"factor":.6,"at":clock+.25})
	if timers.has("overdrive"): repeats.append({"id":slot.id,"factor":.5,"at":clock+.25})
	if "copy_paste" in gold: repeats.append({"id":slot.id,"factor":1.,"at":clock+.5})
	if has("stem_cells") and not timers.has("stem"):
		heal(e.max_health*power("stem_cells"))
		timers.stem = 5.
	var augments: Array = e.kit.slots.filter(func(s): return not s.equip)
	used[slot.id] = clock
	if not augments.all(func(s): return used.has(s.id)): return
	if has("neural_fusion") and augments.size()>=2 and clock-used.values().min()<=power("neural_fusion"):
		var spent := augments.filter(func(s): return s.charges<s.cap)
		if not spent.is_empty():
			var pick = spent.pick_random()
			pick.charges += 1
			if pick.charges==pick.cap: pick.left = 0.
		used.clear()
	if syn("purple",4) and not timers.has("overdrive"):
		timers.overdrive = 8.
		used.clear()
		for s in augments:
			s.charges = s.cap
			s.left = 0.
		e._say("NEURAL OVERDRIVE","purple")
