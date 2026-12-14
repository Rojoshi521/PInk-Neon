extends SceneTree

var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)


func _run():
	var Director = load("res://scripts/run/cell_director.gd")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var hero = load("res://scenes/player.tscn").instantiate()
	hero.position = Vector2(600,300)
	world.add_child(hero)
	hero.set_physics_process(false)
	var count := 0
	for id in Director.ENEMY_SCENES.keys() + ["rampage","prism","rgb01"]:
		var foe
		if id in Director.ENEMY_SCENES:
			foe = load(Director.ENEMY_SCENES[id]).instantiate()
		else:
			foe = Director.ArenaBoss.new()
			foe.setup(id,world)
		var feet = foe.get_node("FeetCollision").shape
		var body = foe.get_node("Hitbox/Shape").shape
		var area = foe.get_node("FeetHitbox/Shape").shape
		world.add_child(foe)
		foe.set_physics_process(false)
		check(foe.get_node("FeetCollision").shape == feet, id+" changed movement")
		check(foe.get_node("Hitbox/Shape").shape.size.x > body.size.x * 1.6, id+" body width")
		check(foe.get_node("Hitbox/Shape").shape.size.y > body.size.y * 1.25, id+" body height")
		var target = foe.get_node("FeetHitbox/Shape").shape
		if area is CircleShape2D:
			check(target.radius > area.radius * 1.5, id+" projectile radius")
		else:
			check(target.size.x > area.size.x * 1.6, id+" projectile width")
		if id == "brute":
			await physics_frame
			# The old 48px radius missed a line 64px to the right.
			for origin in [Vector2(64,-90), Vector2(8,0), Vector2(88,-90)]:
				var before: float = foe.health
				var shot = load("res://scripts/effects/bullet.gd").new()
				shot.info = {"player":true, "kind":"bullet"}
				shot.direction = Vector2.DOWN
				shot.height = 100
				shot.position = origin - Vector2(0,100)
				shot.max_distance = 180
				world.add_child(shot)
				for frame in 8:
					await physics_frame
				check((before > foe.health) == (origin.x < 80), "Projectile from "+str(origin))
		foe.free()
		count += 1
	print("Enemy hitboxes ", count, " failures ", failures)
	quit(int(failures > 0))
