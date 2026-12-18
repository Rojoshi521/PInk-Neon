extends SceneTree
const Difficulty = preload("res://scripts/run/difficulty.gd")
const BossCells = preload("res://scripts/map/boss_cells.gd")


func _initialize():
	call_deferred("_run")


func _run():
	var coverage := {}
	var slots := [10,20,30,40,50]
	assert(Difficulty.FINAL_ROUND==50 and Difficulty.BOSS_ROUNDS==slots)
	for n in slots:
		coverage[n] = {}
	for seed_id in 1000:
		var roster := Difficulty.boss_schedule(seed_id)
		assert(roster.keys()==slots and roster==Difficulty.boss_schedule(seed_id))
		for n in slots:
			var id: String = roster[n]
			assert(roster.values().count(id)==1 and BossCells.SPECS.has(id))
			coverage[n][id] = true
	for n in slots:
		assert(coverage[n].size()==BossCells.SPECS.size())
	print("1000 schedules, all ",BossCells.SPECS.size()," bosses in each slot, no repeats")

	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4505
	d.rival_chance = 0
	d.event_chance = 0
	var preview := "--preview" in OS.get_cmdline_user_args()
	if preview:
		for enemy in d.ENEMY_SCENES:
			d._enemy_scene(enemy)
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	for n in slots:
		assert(d.events.roll(n,100.)=="" and d.rivals.roll(n,100.)=="")
	for enemy in d.alive.duplicate():
		d.on_enemy_down(enemy)
		enemy.queue_free()
	for i in 25:
		await process_frame
	var mini = level.get_node("HUD/Minimap")
	assert(d.chest.exit_only and d.chest._near and d.chest._sprite==null)
	assert(mini.marks.any(func(m): return m.kind=="exit"))
	assert(not mini.marks.any(func(m): return m.kind=="chest"))
	if preview:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/round_exit.png")
	var key := InputEventAction.new()
	key.action = "interact"
	key.pressed = true
	var actor = d._player()
	d.chest.global_position = actor.global_position + Vector2.DOWN*162.
	d.chest.lift = actor.height+162.
	assert(d.chest.within_reach(actor))
	d.chest._near = false
	root.push_input(key)
	for i in 6:
		await process_frame
	assert(run.round_num==2 and run.chips.is_empty() and d.picker.get_script()==d.PiecePicker)
	print("Round one exit opened the expansion map without awarding a chip")
	paused = false
	level.queue_free()
	for i in 6:
		await process_frame
	quit()
