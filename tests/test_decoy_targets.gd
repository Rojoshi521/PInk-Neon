extends SceneTree
## Afterimage and False Reality redirect the normal combat target to a Node2D.
## These paths used to assume every target had a physics body and player stats.
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failed += 1


func _run():
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var hero = load("res://scenes/player.tscn").instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)
	hero.position = Vector2(-300,0)
	var decoy = load("res://scripts/effects/exploding_decoy.gd").new()
	world.add_child(decoy)
	decoy.set_process(false)
	for id in ["cat","ferret","wretch","rat","brute","robot_dog","crab","toad"]:
		var foe = load("res://scenes/characters/"+id+".tscn").instantiate()
		foe.position = Vector2(50,0)
		world.add_child(foe)
		foe.set_physics_process(false)
		foe.player = decoy
		await physics_frame
		check(foe._target_exclusions().size() == 1, id+" hologram")
		match id:
			"brute": check(foe._reachable(150),id)
			"robot_dog": check(foe._in_reach(150),id)
			"crab","toad": check(foe._clear_distance(Vector2.LEFT*50)==50.,id)
			_: check(foe._in_range(150),id)
		foe.player = hero
		check(foe._target_exclusions().has(hero.get_rid()),id+" player")
		foe.free()
	for id in ["rampage","prism","rgb01"]:
		var boss = load("res://scripts/run/arena_boss.gd").new()
		boss.setup(id,world)
		world.add_child(boss)
		boss.set_physics_process(false)
		boss.player = decoy
		check(boss._protected_target() and not boss._above_wave(20.),id+" decoy")
		boss._strike(1,10.)
		check(boss.struck.is_empty(),id+" struck hologram")
		boss.player = hero
		hero.invulnerable = 0.
		check(not boss._protected_target(),id+" player")
		boss.free()
	print("Decoy target failures ",failed)
	quit(int(failed>0))
