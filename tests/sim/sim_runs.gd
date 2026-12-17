extends SceneTree
## Plays whole runs on cell-built maps with a bot (tests/sim/bot.gd) and writes one JSON line per
## run: loadout (4 augments, equipment, weapon), chips picked, map pieces per round, result,
## rounds cleared, time per round, damage taken, kills.
##
##   SIM_RUNS=50 SIM_START=0 SIM_OUT=res://tests/results/sim/w0.jsonl SIM_TAG=base \
##     Godot --headless --fixed-fps 60 --path <project> --script res://tests/sim/sim_runs.gd
##
## Run numbers SIM_START .. SIM_START + SIM_RUNS - 1; each run's seed is its number + SIM_SEED
## (default 1000), so the same number always gets the same loadout. tests/sim/run_batch.sh runs
## many of these at once; tests/sim/analyze.gd turns the results into a report.
## SIM_STRESS=1 cycles through 200 timed combat scenarios (80 starts, 60 later waves, 60 bosses).
##   SIM_STRESS=1 SIM_SEED=32000 tests/sim/run_batch.sh 0 200 stress 8
## Use a fresh tag for each batch. Check the logs for errors even when Godot exits successfully.
## SIM_PROBE_ROUND=N records one position sample per second in fight N.
## Earlier rounds use local wandering. Set SIM_LOCAL_ONLY=1 for the control.
## SIM_BALANCE=1 with SIM_FOCUS=early uses SIM_HERO, SIM_GEAR and SIM_AUG through R6.
## SIM_BALANCE=1 SIM_FOCUS=skill SIM_SEED=6100 uses SIM_START=0..95 with SIM_RUNS=1.
## One fresh process per attempt. Each group of 16 uses four policies and four paired seeds.
## SIM_LONG_AIM=1 fires out to full range. SIM_TACTICAL=1 reserves movement for close threats.
## SIM_FOCUS=prism reconstructs R20 builds from SIM_SOURCE (runs.jsonl), optional SIM_PRISM_HP multiplier.
## SIM_FOCUS=event starts alternating vault/beacon challenges at the first chest.
## SIM_CASES=20:6,34:5 selects original run indices and stops after their specified rounds.
## SIM_WAIT_FROM=N preserves legacy chest movement until round N for paired replays.
## SIM_FOCUS=mix SIM_BALANCE=1 runs a balanced schedule, one fresh process per index.

const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const Bot = preload("res://tests/sim/bot.gd")

const SCENE := "res://scenes/levels/cell_run.tscn"
const MAX_MINUTES := 25.0          # a run taking longer than this (game time) is cut off
const STALL_SECONDS := 90.0        # no damage dealt to enemies for this long in a fight: the bot is stuck
const WEAPONS := ["pistol", "rifle"]


func _initialize() -> void:
	var runs := int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") != "" else 5
	var start := int(OS.get_environment("SIM_START")) if OS.get_environment("SIM_START") != "" else 0
	var seed_base := int(OS.get_environment("SIM_SEED")) if OS.get_environment("SIM_SEED") != "" else 1000
	var out_path := OS.get_environment("SIM_OUT") if OS.get_environment("SIM_OUT") != "" else "res://tests/results/sim/runs.jsonl"
	var tag := OS.get_environment("SIM_TAG") if OS.get_environment("SIM_TAG") != "" else "base"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
	f.seek_end()
	var aug_ids := []
	for a in AugDB.AUGMENTS:
		aug_ids.append(a.id)
	var eq_ids := []
	for e in EqDB.EQUIPMENT:
		eq_ids.append(e.id)
	var indices := range(start, start + runs)
	var stop_after := {}
	if OS.get_environment("SIM_CASES") != "":
		indices.clear()
		for pair in OS.get_environment("SIM_CASES").split(","):
			var fields := pair.split(":")
			indices.append(int(fields[0]))
			stop_after[int(fields[0])] = int(fields[1])
	for n in indices:
		var trial_seed := seed_base + (int(n)%4 if OS.get_environment("SIM_FOCUS")=="skill" else int(n))
		print("BEGIN ", n, " seed ", trial_seed)
		var rec := await _one_run(n, trial_seed, tag, aug_ids, eq_ids,stop_after.get(n,0))
		f.store_line(JSON.stringify(rec))
		f.flush()
		print("run %d: %s, cleared %d, %.0fs game, %.0fs real" % [n, rec.result, rec.rounds_cleared, rec.game_seconds, rec.wall_seconds])
	f.close()
	quit()


func _one_run(n: int, run_seed: int, tag: String, aug_ids: Array, eq_ids: Array, stop_after := 0) -> Dictionary:
	seed(run_seed)
	var pick := RandomNumberGenerator.new()
	pick.seed = run_seed * 7919 + 13
	var run := root.get_node("Run")
	paused = false
	run.new_run()
	var stress := OS.get_environment("SIM_STRESS") == "1"
	var scenario := n % 200 if stress else 0
	var boss_start := scenario >= 140
	var start_round := 1
	if boss_start:
		start_round = run.Difficulty.BOSS_ROUNDS[(scenario-140)%run.Difficulty.BOSS_ROUNDS.size()]
	elif scenario >= 80:
		start_round = [6,9,11,15,19,21,25,29][scenario % 8]
		run.round_num = start_round
	run.combat_seconds = (start_round - 1) * 30.0
	run.character = run.CHARACTERS.keys()[n % run.CHARACTERS.size()]
	var augs := aug_ids.duplicate()
	_shuffle(augs, pick)
	if start_round > 1 and n % 4 < 2:
		var decoy: String = ["afterimage_aug", "false_reality"][n % 4]
		augs.erase(decoy)
		augs.push_front(decoy)
	run.augments = augs.slice(0, 1 if start_round == 1 else 4)
	run.equipment = eq_ids[pick.randi() % eq_ids.size()]
	var balance := OS.get_environment("SIM_BALANCE") == "1"
	if balance:
		# Independently shuffle each complete cycle within character.
		var block: int = n / run.CHARACTERS.size()
		var schedule := RandomNumberGenerator.new()
		var gear := eq_ids.duplicate()
		schedule.seed = 77003 + run_seed - n + n%3*311 + block/gear.size()
		_shuffle(gear,schedule)
		run.equipment = gear[block%gear.size()]
		augs = aug_ids.duplicate()
		schedule.seed = 52399 + run_seed - n + n%3*677 + block/augs.size()
		_shuffle(augs,schedule)
		run.augments = [augs[block%augs.size()]]
	var focus := OS.get_environment("SIM_FOCUS")
	var initial := {}
	if focus=="mix":
		assert(balance and not stress)
		initial = _mix(run,n,pick)
		start_round = run.round_num
	var boss_hp := 0.0
	if focus == "matched":
		initial = JSON.parse_string(OS.get_environment("SIM_BUILD"))
		run.new_run(initial.hero)
		run.augments = initial.augs.duplicate()
		run.equipment = initial.gear
		run.add_chips(initial.chips)
		for id in initial.gold:
			var installed: bool = run.install_gold(id)
			assert(installed)
		var chosen: bool = run.choose_prestige(initial.form)
		assert(chosen and run.chips == initial.chips)
		start_round = int(initial.round)
		boss_start = start_round in run.Difficulty.BOSS_ROUNDS
		if not boss_start:
			run.round_num = start_round
		run.combat_seconds = initial.clock
		initial.trans = run.transcendent
		seed(run_seed)
	var snapshot := {}
	if focus == "prism":
		var source := FileAccess.open(OS.get_environment("SIM_SOURCE"),FileAccess.READ)
		var index := 0
		while not source.eof_reached():
			var line := source.get_line()
			if line.is_empty():
				continue
			var row = JSON.parse_string(line)
			if row.audit.rounds.size() < 20:
				continue
			if index == n:
				snapshot = row.audit.rounds[19]
				snapshot.hero = row.character
				snapshot.gear = row.equipment
				snapshot.gun = row.weapon
				snapshot.source = row.seed
				break
			index += 1
		assert(not snapshot.is_empty())
		boss_start = true
		start_round = 20
		run.character = snapshot.hero
		run.augments = snapshot.augs
		run.equipment = snapshot.gear
		run.add_chips(snapshot.chips)
		run.combat_seconds = snapshot.t
	elif focus == "early":
		run.character = OS.get_environment("SIM_HERO")
		run.augments = [OS.get_environment("SIM_AUG")]
		run.equipment = OS.get_environment("SIM_GEAR")
	if focus == "skill":
		run.character = run.CHARACTERS.keys()[n/16]
		run.equipment = EqDB.STARTERS[run.character][n%4%3]
		run.augments = [AugDB.BY_RIDER[run.character][n%4]]
		assert(balance and n>=0 and n<96 and not stress)
	var first_aug = run.augments[0]
	run.loadout_done = true
	var weapon: String = WEAPONS[pick.randi() % WEAPONS.size()]
	if focus == "prism":
		weapon = snapshot.gun
	elif focus in ["early","skill","matched"]:
		weapon = "rifle"
	if not run.CHARACTERS[run.character].weapons.has(weapon):
		weapon = "rifle"
	var wall0 := Time.get_ticks_msec()
	change_scene_to_file(SCENE)
	await process_frame
	await process_frame
	var scene := current_scene
	if focus in ["mix","matched"] and DisplayServer.get_name() == "headless":
		scene.hide()
		scene.get_node("HUD").hide()
	var player = scene.get_node("Player")
	print("HERO ", run.character, " ", run.equipment, " ", run.augments)
	player.weapon_index = player.weapon_slots.find(weapon)
	var director = scene.get_node("CellDirector")
	if boss_start:
		for frame in 1200:
			if director.phase == director.Phase.FIGHT:
				break
			await physics_frame
		if director.phase != director.Phase.FIGHT:
			push_error("Could not initialize boss scenario for seed %d" % run_seed)
			return {"run":n, "seed":run_seed, "result":"setup_failed", "rounds_cleared":0,
				"game_seconds":0, "wall_seconds":(Time.get_ticks_msec() - wall0) / 1000.0}
		for foe in director.alive:
			foe.queue_free()
		director.alive.clear()
		director.history.clear()
		run.round_num = start_round
		var encounter: String = initial.get("boss",("prism" if focus=="prism" else director.boss_schedule[start_round]))
		await director._enter_arena(encounter)
		if focus == "matched":
			var boss = director.alive.front()
			boss_hp = boss.max_health * initial.factor
			boss.max_health = boss_hp
			boss.health = boss_hp
			boss.nameplate.max_health = boss_hp
			boss.nameplate.health = boss_hp
			run.combat_seconds = initial.clock
	if focus == "prism":
		player.health = minf(player.max_health,snapshot.hp)
		if OS.get_environment("SIM_PRISM_HP") != "":
			var dj = director.alive.front()
			dj.max_health *= float(OS.get_environment("SIM_PRISM_HP"))
			dj.health = dj.max_health
			dj.nameplate.max_health = dj.max_health
			dj.nameplate.health = dj.health
	var event_started := false
	var event_guards := []
	var moves := {}
	var last_action := ""
	var entry_hp: float = player.health
	var entry_shield: float = player.shield
	var bot
	if focus in ["skill","mix","matched"]:
		bot = load("res://tests/sim/skill_bot.gd").new()
		bot.rank = int(initial.rank) if focus in ["mix","matched"] else (n/4)%4
	else:
		bot = load("res://tests/sim/balance_bot.gd").new() if balance else Bot.new()
	bot.player = player
	bot.wait_for_drop_from = maxi(1,int(OS.get_environment("SIM_WAIT_FROM")))
	bot.tactical_mobility = OS.get_environment("SIM_TACTICAL") == "1"
	if OS.get_environment("SIM_LONG_AIM") == "1":
		bot.range_factor = 1.
	if focus in ["skill","mix","matched"]:
		bot.tactical_mobility = bot.rank>=2
		bot.range_factor = [.75,.85,.94,1.][bot.rank]
	bot.director = director
	bot.rng.seed = run_seed * 31 + 7
	bot.set_meta("weapon", weapon)
	scene.add_child(bot)
	var frames := 0
	var max_frames := int(MAX_MINUTES * 60.0 * 60.0)
	if stress:
		max_frames = 60 * (60 if start_round == 1 else 40)
	var result := ""
	var round_times := []
	var round_start := 0
	var last_round := start_round
	var stall := 0.0
	var last_enemy_hp := -1.0
	var last_phase: int = -1
	var alive_at_death := []
	var stall_info := []
	var probe_round := int(OS.get_environment("SIM_PROBE_ROUND"))
	var trace_nav := OS.get_environment("SIM_TRACE_NAV") == "1"
	var patrol_test := OS.get_environment("SIM_LOCAL_ONLY") != "1"
	var samples := []
	if probe_round > 0:
		director.exploration_enabled = patrol_test and run.round_num >= probe_round
	while result == "":
		await physics_frame
		frames += 1
		if focus == "event" and director.phase == director.Phase.CHEST and not event_started:
			# Isolate guard navigation and payout at the drop, without a station menu.
			var kind := "vault" if n % 2 == 0 else "beacon"
			event_started = director.stations.start_encounter(kind,director.chest)
			if not event_started:
				result = "setup_failed"
				break
			for guard in director.stations.guards:
				event_guards.append(guard.global_position.distance_to(player.global_position))
		if focus == "event" and run.round_num > 1:
			result = "cleared" if event_started and run.chips.size() >= 2 else "missing_reward"
			break
		if focus == "matched" and not boss_start and director.phase == director.Phase.CHEST:
			result = "died" if player.dead else "cleared"
			break
		if focus == "prism" or (focus == "matched" and boss_start):
			if director.alive.is_empty():
				result = "cleared" if not player.dead else "died"
				break
			var action: String = director.alive[0].rig.action
			if action != last_action:
				moves[action] = moves.get(action,0)+1
				last_action = action
		if ((focus == "early" and run.round_num >= 7) or (stop_after > 0 and run.round_num > stop_after)) and not player.dead:
			result = "cleared"
			break
		if probe_round > 0:
			director.exploration_enabled = patrol_test and run.round_num >= probe_round
			if run.round_num > probe_round:
				result = "advanced"
				break
			if run.round_num == probe_round and director.phase == director.Phase.FIGHT and frames % 60 == 0:
				var positions := []
				for foe in director.alive:
					if is_instance_valid(foe):
						positions.append([foe.display_name, foe.get_instance_id(),
							int(foe.global_position.x), int(foe.global_position.y), int(foe.height),
							foe.state, foe.walking, int(foe.global_position.distance_to(foe.home)),
							int(foe.health), str(foe.target), str(foe.agent.target_position),
							str(foe.velocity), foe.get_slide_collision_count()])
				samples.append([int(player.global_position.x),int(player.global_position.y),int(player.height),positions])
		if frames % 1800 == 0 or run.round_num != last_round:
			print("STEP ", n," ",frames/60,"s round ",run.round_num," phase ",director.phase," hp ",player.health," enemies ",director.alive.size()," MB ",OS.get_static_memory_usage()/1048576)
		if player.dead:
			result = "died"
			for e in director.alive:
				if is_instance_valid(e):
					alive_at_death.append(String(e.display_name))
		elif director.phase == director.Phase.WON:
			result = "won"
			round_times.append((frames - round_start) / 60.0)
		elif frames >= max_frames:
			result = "window_complete" if stress else "timeout"
		# a new round: note how long the last one took
		if run.round_num != last_round:
			round_times.append((frames - round_start) / 60.0)
			round_start = frames
			last_round = run.round_num
		if director.phase != last_phase:
			stall = 0.0
			last_phase = director.phase
		# stuck: no damage dealt to the enemies for a long while during a fight
		if result == "" and director.phase == director.Phase.FIGHT:
			var hp := 0.0
			for e in director.alive:
				if is_instance_valid(e):
					hp += e.health
			if last_enemy_hp < 0.0 or hp < last_enemy_hp - 0.5 or director.phase != last_phase:
				stall = 0.0
			else:
				stall += 1.0 / 60.0
			last_enemy_hp = hp
			if trace_nav and stall > 10.0 and frames % 600 == 0 and not director.alive.is_empty() and is_instance_valid(director.alive[0]):
				var foe = director.alive[0]
				print("NAV ", run.round_num, " player ",player.global_position, " h ",player.height, " deck ",player.on_piece, " input ",Input.get_vector("move_left","move_right","move_up","move_down"), " foe ",foe.global_position, " h ",foe.height," deck ",foe.get("on_piece")," target ",foe.get("target")," state ",foe.get("state"))
				print("ROUTE ",NavigationServer2D.map_get_path(player.get_world_2d().navigation_map,player.global_position,foe.global_position,true).slice(0,5))
			if stall > STALL_SECONDS:
				stall_info = _stall_info(director, player)
				result = "stalled"
		elif result == "":
			# between fights (chest, picking, the map growing) this shouldn't take long either
			last_enemy_hp = -1.0
			stall += 1.0 / 60.0
			if stall > 60.0:
				result = "stalled"
	var cleared: int = run.round_num - start_round
	if result == "cleared" and boss_start:
		cleared = 1
	if result == "won":
		cleared = director.VICTORY_ROUND - start_round + 1
	var chips := []
	for c in run.chips:
		chips.append(c)
	var rec := {
		"run": n, "seed": run_seed, "tag": tag, "character":run.character,
		"start_round": start_round, "fire_ticks": bot.shots,
		"augments": run.augments.duplicate(), "equipment": run.equipment, "weapon": weapon,
		"result": result, "rounds_cleared": cleared, "round_reached": run.round_num,
		"chips": chips, "kills": run.kills,
		"pieces": director.history.map(func(h): return {"round": h.round, "theme": h.theme, "layout": h.layout, "cells": h.cells}),
		"round_seconds": round_times, "game_seconds": frames / 60.0,
		"wall_seconds": (Time.get_ticks_msec() - wall0) / 1000.0,
		"damage_taken": bot.damage_taken, "abilities_used": bot.abilities_used,
		"alive_at_death": alive_at_death, "stall_info": stall_info, "stall_phase": int(director.phase),
		"health_end": player.health, "max_health": player.max_health,
	}
	if balance:
		if bot.chest_time > 0 and run.round_num > bot.audit.last_chest[0]:
			bot.audit.chests.append(bot.audit.last_chest)
		rec.tactical_mobility = bot.tactical_mobility
		rec.stop_after = stop_after
		rec.wait_for_drop_from = bot.wait_for_drop_from
		rec.range_factor = bot.range_factor
		if focus == "event":
			rec.guard_distances = event_guards
		rec.challenge = director.stations.encounter
		rec.guards = director.stations.guards.size()
		rec.held = director.stations.held
		rec.challenge_seconds = bot.challenge_time
		rec.harvest_bonus = run.harvest_health
		if focus == "prism":
			rec.hp_factor = OS.get_environment("SIM_PRISM_HP")
			rec.moves = moves
			rec.entry_hp = entry_hp
			rec.source = snapshot.source
			rec.boss_hp = 0 if director.alive.is_empty() else director.alive[0].health
		if focus == "matched":
			rec.boss_start_hp = boss_hp
			rec.moves = moves
			rec.entry_hp = entry_hp
			rec.entry_shield = entry_shield
			rec.end_shield = player.shield
			rec.initial = initial
			rec.combat_elapsed = run.combat_seconds-initial.clock
			rec.prestige = run.prestige
			rec.transcendent = run.transcendent
			rec.rounds_cleared = int(result == "cleared")
		if focus=="mix":
			rec.initial = initial
			rec.prestige = run.prestige
			rec.transcendent = run.transcendent
			rec.active = run.active_augments()
			rec.hits_taken = run.hits_taken
			rec.combat_elapsed = run.combat_seconds-initial.clock
			rec.phase = director.Phase.keys()[director.phase]
			rec.catalog = {}
			for chip in ChipDB.CHIPS:
				rec.catalog[chip.id] = [chip.name,chip.color]
		if focus in ["skill","mix","matched"]:
			rec.skill = bot.LEVELS[bot.rank]
			rec.unlocks = bot.unlocks
			rec.dodges = bot.dodges
			rec.gold = run.gold.duplicate()
			rec.map_seed = director.rng.seed
			rec.damage_dealt = bot.audit.outgoing
			rec.hp_lost = bot.audit.loss.values().reduce(func(a,b): return a+b,0.)
		rec.audit = bot.audit
		rec.exploration_enabled = director.exploration_enabled
		if probe_round > 0:
			rec.samples = samples
			rec.patrol_test = patrol_test
			rec.probe_round = probe_round
		rec.first_aug = first_aug
		rec.combat = run.combat_seconds
		rec.scrap = run.scrap
		rec.dashes = run.dashes
		rec.gear_level = run.equipment_level
		rec.names = {}
		for item in EqDB.EQUIPMENT + AugDB.AUGMENTS:
			rec.names[item.id] = item.name
	bot._release_all()
	bot.queue_free()
	return rec


func _mix(run,n: int,rng: RandomNumberGenerator) -> Dictionary:
	var h := n%6
	var hero: String = run.CHARACTERS.keys()[h]
	run.new_run(hero)
	var kit: Array = AugDB.BY_RIDER[hero].duplicate()
	var block := n/6
	var rank := (block+h)%4
	var clock := 0.
	if n<140:
		for id in AugDB.NEEDS_ANOTHER: kit.erase(id)
		run.augments = [kit[block%kit.size()]]
		run.equipment = EqDB.STARTERS[hero][(block+h)%3]
		rank = (block+block/4+h)%4
	else:
		# Ten possible three-augment sets, each once per rank of the prestige.
		var j := (n-140)/6
		var form := j%3
		var rep := j/3
		var path: String = run.PrestigeDB.PATHS[hero][form]
		var combos := []
		for a in 5:
			for b in range(a+1,5):
				for c in range(b+1,5): combos.append([kit[a],kit[b],kit[c]])
		var trio: Array = combos[rep%10]
		_shuffle(trio,rng)
		if trio[0] in AugDB.NEEDS_ANOTHER: trio.reverse()
		run.augments = trio
		run.equipment = EqDB.STARTERS[hero][(rep+form+h)%3]
		rank = (rep+form+h)%4
		run.loadout_done = true
		var pool := []
		for chip in ChipDB.CHIPS: pool.append(chip.id)
		_shuffle(pool,rng)
		var chips := []
		var hues: Array = run.PrestigeDB.FORMS[path].slice(3,5)
		if rep>=10:
			for hue in hues:
				var need: int = 6-run.synergy_points(hue)
				for id in pool:
					if need>0 and ChipDB.get_chip(id).color==hue:
						chips.append(id)
						need -= 1
		var black := 0
		for id in pool:
			if chips.size()==12: break
			if id in chips: continue
			var hue = ChipDB.get_chip(id).color
			if hue=="corrupted":
				if black>=2: continue
				black += 1
			if rep<10 and hue==hues[0] and run.synergy_points(hue)+chips.filter(func(k): return ChipDB.get_chip(k).color==hue).size()>=5: continue
			chips.append(id)
		run.add_chips(chips,rng.randi_range(0,2))
		var chosen: bool = run.choose_prestige(path)
		assert(chosen and run.transcendent==(rep>=10) and run.chips.size()==12)
		run.round_num = 11
		clock = 240.
		run.combat_seconds = clock
	run.loadout_done = true
	return {"rank":rank,"clock":clock,"chips":run.chips.duplicate(),"augs":run.augments.duplicate(),
		"form":run.prestige,"trans":run.transcendent}


func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# Where the enemies left in a stalled fight are, and whether pathfinding can reach them.
func _stall_info(director: Node, player: Node2D) -> Array:
	var out := []
	var map := player.get_world_2d().navigation_map
	for e in director.alive:
		if not is_instance_valid(e):
			continue
		var path := NavigationServer2D.map_get_path(map, player.global_position, e.global_position, true)
		var ok: bool = not path.is_empty() and path[path.size() - 1].distance_to(e.global_position) < 80.0
		out.append({"enemy": String(e.display_name), "dist": int(player.global_position.distance_to(e.global_position)),
			"path": ok, "hp": int(e.health), "height": int(e.get("height") if e.get("height") != null else 0)})
	return out
