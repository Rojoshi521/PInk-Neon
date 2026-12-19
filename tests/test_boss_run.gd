extends SceneTree
var failed := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, note: String):
	if not ok:
		push_error(note)
		failed += 1

func _run():
	var impacts := "--impacts" in OS.get_cmdline_user_args()
	var eliminated := 0
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	run.augments = ["bullet_storm"]
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4505 # Includes Prism, Rampage (round 40) and RGB-01.
	# Compare the base roster without randomized bonus enemies or bounties.
	d.rival_chance = 0
	d.event_chance = 0
	root.add_child(level)
	current_scene = level
	var actor = d._player()
	actor.invulnerable = 99999
	var previous := 0
	var seen := []
	var chip_chests := 0
	for n in range(1,51):
		for frame in 1000:
			await process_frame
			# Random augment choices can reach a synergy tier before the map opens.
			if d.unlocks.visible:
				print("Acknowledged ",d.unlocks.hue," synergy before round ",n)
				d.unlocks._advance()
				continue
			if is_instance_valid(d.picker) and d.picker.get_script() == d.PrestigeMenu:
				check(paused and run.round_num==10,"Prestige pause after first boss")
				if not d.picker.closing: d.picker.choose(0)
				continue
			if is_instance_valid(d.picker) and d.picker.get_script() == d.OfferPicker:
				var kit = d.OfferPicker.AugDB.BY_RIDER[run.character]
				check(d.picker.choices.size()==mini(3,kit.size()-run.augments.size()),"Remaining choices at round %d" % n)
				for id in d.picker.choices:
					check(id in kit and id not in run.augments,"Rider augment at round %d" % n)
				d.picker.choose(0)
			elif is_instance_valid(d.picker) and d.picker.get_script() == d.PiecePicker:
				d.picker.select_site(d.picker.sites.keys()[0])
				d.picker.choose(0)
			elif d.resting:
				d.chest_opened()
			elif d.phase == d.Phase.FIGHT:
				break
		if n>10: check(run.prestige=="deadeye","Prestige carried into round %d" % n)
		var expected_track: String = {10:"prism",20:"rampage",30:"prism",40:"rampage",50:"rgb01"}.get(n,"")
		check(d.music.fighting and d.music.theme == expected_track,"Music for round %d" % n)
		check(d.phase == d.Phase.FIGHT and not d.alive.is_empty() and run.round_num == n,"Fight %d" % n)
		if n % 10 == 0 or n in [11,21,31,41]:
			var here: Vector2 = actor.global_position
			actor.rewind(3.)
			check(actor.global_position.distance_to(here)<100, "Deja Vu escaped the new area")
			check(not is_instance_valid(actor.abilities._beacon), "Beacon survived arena transition")
			check(actor._thrust_clear.distance_to(here)<100, "Thruster fallback outside new area")
		if d.alive.is_empty():
			break
		if n%10 == 0:
			var boss = d.alive[0]
			var base_hp: float = {"rampage":3600., "prism":4800., "rgb01":5000.,"madame_static":4600.,"rummage":3500.}[boss.boss_id]
			check(boss.HEALTH[boss.boss_id] == base_hp, "Boss base health "+boss.boss_id)
			check(d.arena != null and boss.boss_id == d.boss_schedule[n] and boss.boss_id not in seen,"Boss round")
			seen.append(boss.boss_id)
			check(actor.position.distance_to(boss.position)<1050,"Arena entry")
			if boss.boss_id=="rampage":
				# Seed 12128 stalled behind the divider near the front rim.
				var map: RID = actor.get_world_2d().navigation_map
				for side in [-1,1]:
					var rim: Vector2 = d.arena.global_position + Vector2(side*396.73,868.41) * d.CellBuilder.TILE_W / 128.
					var lane: Vector2 = d.arena.global_position + Vector2(side*345.69,763.86) * d.CellBuilder.TILE_W / 128.
					var path := NavigationServer2D.map_get_path(map,rim,lane,true)
					check(not path.is_empty() and path[0].distance_to(rim)<80 and path[-1].distance_to(lane)<80,"Rampage rim path")
			for frame in 300:
				await physics_frame
			check(boss.sequence > 0,"Boss never attacked "+str(n))
			if boss.boss_id in ["prism","rgb01","rampage"]:
				exercise_attacks(boss,actor)
			if boss.boss_id == "prism":
				# Fixtures fade out over 120 ms after Blackout starts.
				for frame in 10:
					await physics_frame
				check(not boss._lamps().is_empty() and boss._lamps().all(func(lamp): return not lamp.is_lit()), "Blackout lights")
			var xp_before: int = run.mastery.points.get(run.character,0)
			boss.hit(999999,boss.position,Vector2.ZERO,{"player":true})
			var expected := mini(run.mastery.XP.back(),xp_before+run.mastery.BOSS+run.mastery.WAVE)
			check(run.mastery.points.get(run.character,0)==expected,"Boss mastery XP")
		else:
			check(d.arena == null and d.layout.all_connected(),"City return")
			var count := 0
			var wave: Array = d.alive.duplicate()
			for foe in wave:
				if n <= 2:
					d._focus_search(d.alive)
					check(foe.patrol.searching == (d.alive.size() <= 3), "Search threshold")
					actor.state = "crouch"
					d._focus_search(d.alive)
					check(not foe.patrol.searching, "Crouching leaked location")
					actor.state = "idle"
				count += int(foe.is_elite)
				if impacts:
					# Send the entire roster through the live damage path at once.
					var dir: Vector2 = actor.global_position.direction_to(foe.global_position)
					foe.hit(999999.,foe.global_position-Vector2(0,foe.height+90.),dir,{"player":true,"weapon":"rifle","crit":true})
					eliminated += 1
				else:
					d.on_enemy_down(foe)
					foe.queue_free()
			if impacts:
				await create_timer(.98).timeout
				check(wave.all(func(npc):return not is_instance_valid(npc)),"Permanent wave actors survived round "+str(n))
				check(actor.impacts.number_count==0 and actor.impacts.active.is_empty(),"Combat effects survived round "+str(n))
			# Risk and reward adds two elites only for this piece.
			if d.layout.pieces[d.newest].get("kind")=="Risk and reward":
				check(count>=2, "Missing bonus elites on round "+str(n))
				count -= 2
			check(count >= previous, "Elite drop on round "+str(n))
			previous = count
		print("Cleared ",n," city ",d.layout.pieces.size()," elites ",previous)
		if n == 50:
			check(run.skills.available(run.character) == 5,"Final boss point")
			check(run.gold_unlocked,"Final legendary unlock")
			check(d.music.finished,"Victory music fade")
			check(d.phase == d.Phase.WON and d.history.size()==50,"Victory")
			check(run.mastery.stat(run.character,"wins")==1 and run.mastery.stat(run.character,"best")==50,"Mastery victory")
			check(run.mastery.stat(run.character,"runs")==1 and run.mastery.stat(run.character,"rounds")==50,"One mastery session")
			check(run.mastery.stat(run.character,"bosses")==5,"Five bosses credited to career")
			check(chip_chests==24 and seen.size()==5,"Reward cadence")
			print("Bosses ",seen," chip chests ",chip_chests)
			break
		check(run.skills.available(run.character) == n / 10,"Boss points after %d" % n)
		check(not d.music.fighting and d.music.theme.is_empty(),"Chest music")
		check(d.phase == d.Phase.CHEST,"Chest")
		check(((actor.position-d.chest.global_position)*Vector2(1,2)).length() <= d.chest.open_radius, "Chest distance")
		check(absf(actor.height-d.chest.lift) < 50, "Chest elevation")
		if n % 10 in [9,0]:
			var anchor := Node2D.new()
			level.add_child(anchor)
			actor.abilities._beacon = anchor
		var clock: float = run.combat_seconds
		await physics_frame
		check(run.combat_seconds == clock,"Timer advanced at reward")
		check(d.chest.exit_only==(n%2==1),"Exit cadence "+str(n))
		check(d.districts.second_boss_down==(n>=20),"District 00 milestone")
		if n%10==0:
			check(d.chest.golden,"Golden boss chest")
			d.chest_opened()
			check(d.picker.choices.size()==3,"Three legendary choices")
			# Exercise damage windows without the random 50% bullet reflection.
			# Mirror Universe has its own coverage in test_legendaries.
			d.picker.choose(1 if d.picker.choices[0] == "mirror_universe" else 0)
			if n==40:
				check(not d.picker.incoming.is_empty(),"Full legendary slots offer replacement")
				d.picker.choose(9)
			check(run.gold.size()==mini(3,n/10) and d.picker.get_script()==d.ChipPicker,"Boss grants both reward types")
		else:
			if n==3:
				d.stations.chest_bonus = 1
			d.chest_opened()
		if n%2==0:
			check(d.picker.get_script()==d.ChipPicker,"Even chip chest")
			if n==4:
				check(d.picker.choices.size()+int(d.picker.gold_id!="")==4,"Generator bonus survived odd wave")
			chip_chests += 1
			d.picker._finish()
		else:
			check(not d.picker or d.picker.get_script()!=d.ChipPicker,"Unexpected odd chip chest")
	var hp: float = run.enemy_health_mult()
	check(run.archives.entries.size()==1,"Victory recorded exactly once")
	var archived: Dictionary = run.archives.fetch(run.archives.serial)
	check(archived.outcome=="Won" and archived.round==50 and archived.points.size()==50,"Complete campaign timeline")
	check(archived.city.blocks.size()==d.order.size() and archived.city.arena,"Archive includes city and final boss room")
	var dmg: float = run.enemy_damage_mult()
	check(run.combat_seconds > 0,"Combat clock never started")
	run.round_num = 1
	check(run.enemy_health_mult() == hp and run.enemy_damage_mult() == dmg,"Round 1 and 50 scaling differs at equal time")
	run.combat_seconds += 60
	check(is_equal_approx(run.enemy_health_mult(),hp+.035),"Health per minute")
	check(is_equal_approx(run.enemy_damage_mult(),dmg+.02),"Damage per minute")
	run.new_run()
	check(run.combat_seconds == 0,"Clock reset")
	print("Run failures ",failed)
	if impacts: print("Wave enemies hit ",eliminated)
	quit(1 if failed else 0)


# Sample the animated damage windows in rig space, facing east.
func exercise_attacks(boss,actor):
	var samples := {
		"rampage":{"slam":[.8,145,0],"punch":[1.3,200,0]},
		"prism":{"vinyl":[1.14625,415,84],"pulse":[.89,210,-70],"mirror":[.89,210,-70],
			"bass":[1.455,428,0],"lasers":[.81,200,-200],"spotlight":[3.6,0,0],"blackout":[1.,0,0]},
		"rgb01":{"bite":[.4,90,0],"sweep":[.5,95,0],"mortar":[1.595,306,0],
			"nest":[1.1,245,81],"dive":[.5,80,0],"breath":[3.,180,0],"meltdown":[1.775,-180,0]}
	}
	actor.invulnerable = 0
	actor.shield = 0
	actor.height = boss.height
	boss._cast(boss.ROTATIONS[boss.boss_id][0])
	boss._update_animation(.1)
	check(is_equal_approx(boss.rig.elapsed,.2), "Double ability clock "+boss.boss_id)
	check(is_equal_approx(boss.cooldown,.225 if boss.boss_id == "prism" else .41), "Double recovery rate")
	if boss.boss_id != "rampage":
		var threshold := .3 if boss.boss_id == "prism" else .25
		actor.global_position = boss.global_position + Vector2(80,0)
		for remaining in [2,1]:
			boss.health = boss.max_health * (threshold * remaining + .01)
			check(not boss._ultimate_ready(),"Ultimate fired early")
			boss.health = boss.max_health * threshold * remaining
			boss.rig.play_action("idle","e")
			boss.cooldown = 0.
			boss._chase(.016)
			check(boss.rig.action == ("blackout" if boss.boss_id == "prism" else "meltdown"),"Ultimate missed")
			check(not boss._ultimate_ready(),"Repeated ultimate threshold")
		boss.health = boss.max_health
	boss.facing = "e"
	if boss.boss_id == "rampage":
		boss._cast("shield")
		boss.rig.elapsed = 1.
		var before: float = boss.health
		boss.hit(100,boss.position,Vector2.LEFT,{"player":true})
		var front: float = before-boss.health
		before = boss.health
		boss.hit(100,boss.position,Vector2.RIGHT,{"player":true})
		check(front > 0 and front < before-boss.health,"Directional shield")
	if boss.boss_id == "prism":
		check(boss.ROTATIONS.prism.slice(0,3) == ["mirror","bass","spotlight"],"Prism opening")
		boss._cast("mirror")
		check(is_equal_approx(boss.cooldown,.225),"Prism cooldown")
		boss.rig.elapsed = boss.Prism.VOLLEY + .02
		boss._attack_tick(Vector2.LEFT * 300)
		check(boss.rig.facing == "w" and boss.aim.is_equal_approx(Vector2.LEFT),"Mirror turns before next pulse")
		boss.rig.elapsed = boss.Prism.VOLLEY + .45
		boss._attack_tick(Vector2.RIGHT * 300)
		check(boss.rig.facing == "w" and boss.aim.is_equal_approx(Vector2.LEFT),"Mirror locks aim during pulse")
		boss.facing = "e"
		boss.health = boss.max_health * .3
		boss._cast("spotlight")
		check(is_equal_approx(boss.cooldown,.125),"Prism low health cooldown")
		boss.health = boss.max_health
	if boss.boss_id == "rgb01":
		boss.health = boss.max_health*.6
		for fixture in boss._lamps():
			if fixture.is_lit():
				boss.source = fixture
				break
		boss._cast("siphon")
		boss.rig.elapsed = 2.4
		boss._attack_tick(Vector2.ZERO)
		check(boss.health > boss.max_health*.6 and boss.source._off_time > 0,"Lamp siphon")
	# RGB-01 applies light effects immediately after a hit, which can heal
	# the actor. Check health loss from the boss before any such recovery.
	var losses := []
	var record_loss := func(amount, _kind, attacker):
		if attacker==boss and amount>0.: losses.append(amount)
	actor.health_lost.connect(record_loss)
	for move in samples[boss.boss_id]:
		losses.clear()
		var sample = samples[boss.boss_id][move]
		# Each sample targets bare health. Random chip rewards can grant
		# temporary layers or overheal between the scripted encounters.
		actor.health = actor.max_health
		actor.shield = 0.
		actor.reserves.absorb(actor.reserves.total())
		actor.overheal = 0.
		actor.velocity = Vector2.ZERO
		boss._cast(move)
		if move == "spotlight":
			boss._attack_tick(Vector2.ZERO)
		boss.rig.elapsed = sample[0]
		boss._attack_tick(Vector2(sample[1],sample[2])*boss.rig.scale.x)
		check(not losses.is_empty(),move+" failed to damage")
		if move == "bass":
			check(actor.velocity.length() > 250, "Bass knockback")
		if move == "spotlight":
			check(actor.debuffs.get("spotlight_slow",0) == 1.5 and actor.debuff_strength.spotlight_slow == .3, "Spotlight slow")
		if move == "blackout":
			var ab = actor.abilities
			check(ab.blackout_time == 2. and ab.hacked_time == 0, "Blackout disruption")
			check(boss._lamps().all(func(lamp): return lamp._off_time >= 4.), "Blackout duration")
			var charges: int = ab.charges[0]
			ab.use(0)
			check(ab.charges[0] == charges, "Blackout spent an augment")
		if move == "vinyl":
			var expected: float = 16.8 * root.get_node("Run").enemy_damage_mult() * actor._incoming_mult("bullet")
			check(is_equal_approx(actor.max_health - actor.health, expected), "Prism damage and timer scaling")
	actor.health_lost.disconnect(record_loss)
	actor.health = actor.max_health
	actor.invulnerable = 99999
