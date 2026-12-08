extends SceneTree
## Plays whole runs on cell-built maps with a bot (tests/sim/bot.gd) and writes one JSON line per
## run: loadout (4 augments, equipment, weapon), chips picked, map pieces per round, result,
## rounds cleared, time per round, damage taken, kills.
##
##   SIM_RUNS=50 SIM_START=0 SIM_OUT=res://tests/results/sim/w0.jsonl SIM_TAG=base \
##     Godot --headless --fixed-fps 60 --path <project> --script res://tests/sim/sim_runs.gd
##
## Run numbers SIM_START .. SIM_START + SIM_RUNS - 1; each run's seed is its number + SIM_SEED
## (default 1000), so the same number always gets the same loadout. tests/sim/run_batch.ps1 runs
## many of these at once; tests/sim/analyze.gd turns the results into a report.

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
	for n in range(start, start + runs):
		var rec := await _one_run(n, seed_base + n, tag, aug_ids, eq_ids)
		f.store_line(JSON.stringify(rec))
		f.flush()
		print("run %d: %s, cleared %d, %.0fs game, %.0fs real" % [n, rec.result, rec.rounds_cleared, rec.game_seconds, rec.wall_seconds])
	f.close()
	quit()


func _one_run(n: int, run_seed: int, tag: String, aug_ids: Array, eq_ids: Array) -> Dictionary:
	seed(run_seed)
	var pick := RandomNumberGenerator.new()
	pick.seed = run_seed * 7919 + 13
	var run := root.get_node("Run")
	run.new_run()
	var augs := aug_ids.duplicate()
	_shuffle(augs, pick)
	run.augments = augs.slice(0, 1)          # 1 to start; the bot picks more every few rounds
	run.equipment = eq_ids[pick.randi() % eq_ids.size()]
	run.loadout_done = true
	var weapon: String = WEAPONS[pick.randi() % WEAPONS.size()]
	var wall0 := Time.get_ticks_msec()
	change_scene_to_file(SCENE)
	await process_frame
	await process_frame
	var scene := current_scene
	var player = scene.get_node("Player")
	var director = scene.get_node("CellDirector")
	var bot := Bot.new()
	bot.player = player
	bot.director = director
	bot.rng.seed = run_seed * 31 + 7
	bot.set_meta("weapon", weapon)
	scene.add_child(bot)
	var frames := 0
	var max_frames := int(MAX_MINUTES * 60.0 * 60.0)
	var result := ""
	var round_times := []
	var round_start := 0
	var last_round := 1
	var stall := 0.0
	var last_enemy_hp := -1.0
	var last_phase: int = -1
	var alive_at_death := []
	var stall_info := []
	while result == "":
		await physics_frame
		frames += 1
		if player.dead:
			result = "died"
			for e in director.alive:
				if is_instance_valid(e):
					alive_at_death.append(String(e.display_name))
		elif director.phase == director.Phase.WON:
			result = "won"
			round_times.append((frames - round_start) / 60.0)
		elif frames >= max_frames:
			result = "timeout"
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
			if stall > STALL_SECONDS:
				stall_info = _stall_info(director, player)
				result = "stalled"
		elif result == "":
			# between fights (chest, picking, the map growing) this shouldn't take long either
			last_enemy_hp = -1.0
			stall += 1.0 / 60.0
			if stall > 60.0:
				result = "stalled"
	var cleared: int = run.round_num - 1
	if result == "won":
		cleared = director.VICTORY_ROUND
	var chips := []
	for c in run.chips:
		chips.append(c)
	var rec := {
		"run": n, "seed": run_seed, "tag": tag,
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
	bot.queue_free()
	return rec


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
