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
	var director = level.get_node("CellDirector")
	director.map_seed = 4545
	root.add_child(level)
	current_scene = level
	while director.phase != director.Phase.FIGHT:
		await physics_frame
	for id in ["h1", "overseer", "addict", "mirror", "lamplighter", "chemist", "rusher", "blind_seer", "clipper", "inventor"]:
		var npc = director._enemy_scene(id).instantiate()
		level.add_child(npc)
		var chance := .05 if id == "h1" else .25
		check(npc._roll_pickups(1.,chance).is_empty(),id+" upper bound")
		var buff = npc._roll_pickups(1.,chance-.0001)
		check(buff.size() == 1 and buff[0] in npc.TEMPORARY_BUFFS,id+" buff only")
		check(npc._roll_pickups(0.,1.) == ["health"],id+" health only")
		check(npc._roll_pickups(0.,0.).size() == 2,id+" simultaneous drops")
		npc.free()
	for id in director.Difficulty.BOSSES.values():
		var boss = director.ArenaBoss.new()
		boss.setup(id,level)
		check(boss._roll_pickups(0.,0.).is_empty(),id+" boss exclusion")
		boss.free()
	var player = director._player()
	var enemy = director.alive[0]
	var world = enemy.get_parent()
	player.health = player.max_health - 30
	for kind in enemy.TEMPORARY_BUFFS:
		enemy._drop_pickups(["health",kind],player.position,100.)
		var heal = world.get_child(-2)
		var pickup = world.get_child(-1)
		check(heal.position != pickup.position,"Drop overlap")
		check(pickup.lifetime == 20. and pickup.respawn_time == 0.,"One-time pickup")
		player.height = 0
		pickup._process(.01)
		check(not player.has_buff(kind),"Collected through deck")
		player.height = 100
		pickup._process(.01)
		check(player.has_buff(kind) and pickup.is_queued_for_deletion(),kind+" collection")
		heal._process(20.1)
		check(heal.is_queued_for_deletion(),"Expired drop")
	player.height = 0
	await process_frame
	await process_frame
	print("Buff drop failures ",failures)
	quit(1 if failures else 0)
