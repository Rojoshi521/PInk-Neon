extends SceneTree
var failures := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool,note: String):
	if not ok:
		failures += 1
		push_error(note)

func _run():
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT: await physics_frame
	var hero = d._player()
	hero.invulnerable = 9999
	for foe in d.alive: foe.queue_free()
	d.alive.clear()
	var seeds := {"sold_out":1536,"rummage":512,"crescendo":8192,"toxolotl":2048}
	for id in seeds:
		var n = run.Difficulty.ENCORE[id]
		run.round_num = n
		check(run.Difficulty.boss_for(n,seeds[id])==id,id+" selection")
		await d._enter_arena(id)
		var boss = d.alive.front()
		var fx = boss.arcade
		check(d.music.theme==run.Difficulty.BOSSES[n],"music")
		for i in 335: await physics_frame
		check(boss.sequence>0,"opening "+id)
		if id=="rummage":
			hero.global_position = d.ARENA_ORIGIN+Vector2(1419,565)
			d._keep_inside_arena()
			check(d.CellBuilder.tile_of(hero.global_position-d.ARENA_ORIGIN).x<=8.01,"Blink outside arena")
		if id=="sold_out":
			check(fx.summons.size()==1,"single")
			boss.hit(boss.max_health*.8,boss.position,Vector2.ZERO,{"player":true})
			for i in 180: await physics_frame
			check(fx.six_used and fx.summons.size()==6,"six-pack")
			var colors := []
			for soda in fx.summons: colors.append(soda.flavor)
			colors.sort()
			check(colors==range(6),"flavors")
			if "--capture-cans" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/results/encore/six_pack.png")
			for i in 270: await physics_frame
			check(d.alive.size()==1,"Roster should exclude cans")
		boss.set_physics_process(false)
		boss.player = hero
		hero.set_physics_process(false)
		hero.height = 0.
		boss.health = boss.max_health*.4
		var moves: Array = boss.ROTATIONS[id].duplicate()
		moves.append(fx.special)
		if id=="toxolotl": moves.append("undertow")
		for move in moves:
			boss.global_position = fx.world(Vector2i(4,3))
			hero.global_position = fx.world(Vector2i(4,5))
			if id=="toxolotl": hero.height = 0 if move=="undertow" else 54
			fx.begin(move)
			var impacted := false
			for frame in 900:
				if not fx.marked.is_empty() and fx.remaining<.1:
					hero.global_position = fx.world(fx.marked.front())
					hero.height = 54 if fx.upper else 0
					hero.invulnerable = 0
					hero.shield = 0
					hero.health = hero.max_health
				hero.velocity = Vector2.ZERO
				boss._update_animation(1./60.)
				fx.tick(1./60.)
				if hero.health<hero.max_health: impacted = true
				if fx.active=="": break
			print(id," ",move," hit ",impacted)
			check(fx.active=="",move+" timeout")
			if move not in ["regen","garbage","rest"]: check(impacted,move+" no hit")
			hero.invulnerable = 9999
			hero.health = hero.max_health
			await process_frame
		match id:
			"rummage":
				fx.begin("dive")
				for i in 36: fx.tick(1./60.)
				boss.hit(8,boss.position,Vector2.ZERO,{"player":true})
				fx.tick(.02)
				check(fx.vulnerability>1.9 and boss.rig.visible,"catch")
			"crescendo":
				fx.chain.clear()
				fx.pending = -1
				fx.jam = false
				fx.board.disabled.clear()
				for key in [0,1,2]:
					hero.global_position = fx.world(fx.FloorArt.KEYS[key])
					fx._passive(.02)
					check(fx.pending==key,"keypress")
					fx.begin(fx._next_move())
					for i in 310:
						fx.tick(.02)
						if fx.active=="": break
				check(fx.vulnerability>1.5,"keyboard jam")
			"toxolotl":
				fx.begin("regen")
				hero.height = 54
				hero.global_position = fx.world(fx.FloorArt.VALVES[0])
				for i in 26: fx.tick(.02)
				check(fx.vulnerability>1.6,"valve")
				fx.upper = true
				fx._pool(Vector2i(4,3))
				hero.height = 0
				hero.invulnerable = 0
				hero.global_position = fx.world(Vector2i(4,3))
				fx.hazard_cd = 0.
				fx._update_zones(.1)
				check(hero.health==hero.max_health,"acid leaked below deck")
				hero.height = 54
				fx._update_zones(.1)
				check(hero.health<hero.max_health,"acid missed deck")
			"sold_out":
				fx.begin("six_pack")
				check(fx.summons.size()==6,"cleanup batch")
		hero.set_physics_process(true)
		hero.invulnerable = 9999
		boss.set_physics_process(true)
		boss.hit(999999,boss.position,Vector2.ZERO,{"player":true})
		await physics_frame
		check(fx.summons.is_empty() and not fx.visible,"cleanup")
		if n==30:
			check(d.phase==d.Phase.WON,"end")
			break
		check(d.phase==d.Phase.CHEST and d.chest.golden,"reward")
		d.chest.queue_free()
		await d._leave_arena()
	level.queue_free()
	for i in 12: await process_frame
	print("Encore failures ",failures)
	quit(1 if failures else 0)
