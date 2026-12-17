extends SceneTree
var failures := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)

func _run():
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 4551
	root.add_child(level)
	current_scene = level
	while d.phase != d.Phase.FIGHT:
		await physics_frame
	var hero = d._player()
	hero.invulnerable = 9999
	for foe in d.alive: foe.queue_free()
	d.alive.clear()
	for n in [10,20]:
		run.round_num = n
		var id := "pinch" if n==10 else "madame_static"
		check(id in run.Difficulty.BOSS_POOL,"Arcade boss in pool")
		await d._enter_arena(id)
		var boss = d.alive.front()
		var fx = boss.arcade
		var cam = hero.get_node("Camera2D")
		check(cam.secondary_focus==boss and cam.zoom.x<cam.target_zoom,"Opening view "+id)
		if n==10:
			var wanted: float = cam.target_zoom
			Input.action_press("zoom_in")
			await process_frame
			await process_frame
			Input.action_release("zoom_in")
			check(cam.secondary_focus==null and cam._intro_time==0.,"Manual zoom override")
			cam.target_zoom = wanted
		check(d.music.theme == ("rampage" if id=="pinch" else "prism"),"Music")
		for i in 190: await physics_frame
		check(boss.sequence>0,"Did not start")
		boss.set_physics_process(false)
		boss.player = hero
		hero.height = boss.height
		var actions: Array = boss.ROTATIONS[id].duplicate()
		actions.append("jackpot" if n==10 else "signal")
		for move in actions:
			boss.global_position = fx.to_global(fx.Board.pos(Vector2i(4,4)))
			hero.global_position = fx.to_global(fx.Board.pos(Vector2i(5,4)))
			boss.rig.damaged = true
			fx.begin(move)
			check(not fx.tiles.is_empty(),move+" no tiles")
			hero.invulnerable = 0.
			hero.shield = 0.
			hero.health = hero.max_health
			hero.global_position = fx.to_global(fx.Board.pos(fx.tiles[0]))
			var before: float = hero.health
			for k in 320:
				boss._update_animation(1./60.)
				fx.tick(1./60.)
				if fx.active=="": break
			check(fx.active=="" and fx.copies.is_empty(),move+" did not finish")
			if move=="channel": check(hero.debuffs.has("slow"),"Channel slow")
			else: check(hero.health<before,move+" missed")
			print(id," ",move," HP lost ",before-hero.health)
		hero.invulnerable = 9999.
		boss.global_position = fx.to_global(fx.Board.pos(Vector2i(4,4)))
		hero.global_position = fx.to_global(fx.Board.pos(Vector2i(5,4)))
		fx.begin("grab" if n==10 else "channel")
		if n==20: hero.global_position = fx.to_global(fx.Board.pos(fx.relay))
		else: hero.global_position += Vector2(0,300)
		for k in 44:
			boss._update_animation(1./60.)
			fx.tick(1./60.)
		check(boss.rig.action==("jam" if n==10 else "mute"),"Interrupt "+id)
		var stage = d.arena.get_node("Stage")
		stage._process(.1)
		check(stage.action==boss.rig.action,"Stage missed interrupt "+id)
		if id=="madame_static":
			d.terrain.conduct(Vector2i(2,4))
		boss.set_physics_process(true)
		boss.hit(999999,boss.position,Vector2.ZERO,{"player":true})
		await physics_frame
		check(d.phase==d.Phase.CHEST and d.chest.golden,"Reward "+id)
		for lamp in d.arena.get_children():
			if lamp.is_in_group("light_fixture"):
				check(lamp.colour=="pink","Unsafe victory light "+id)
		for tile in d.terrain.tiles.values():
			check(d.terrain.damage(tile)==0,"Active floor after reward "+id)
		d.chest.queue_free()
		await d._leave_arena()
	print("Arcade failures ",failures)
	quit(1 if failures else 0)
