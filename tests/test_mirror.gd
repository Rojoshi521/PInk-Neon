extends SceneTree

var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, label: String):
	if not ok:
		failed += 1
		push_error(label)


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
	var hero = director._player()
	hero.invulnerable = 999
	var scene = director._enemy_scene("mirror")
	var m = scene.instantiate()
	m.position = hero.position + Vector2(165,0)
	m.respawn_time = 0
	level.add_child(m)
	m.player = hero
	m.facing = "w"
	m._set_state(m.State.CHASE)
	m._shoot()
	var shots = get_nodes_in_group("enemy_bullet")
	check(shots.size() == 3,"Volley")
	check(shots[0]._bounce_wall(Vector2.RIGHT,2.,90.) and not shots[0]._bounce_wall(Vector2.RIGHT,2.,90.),"One bounce")
	for shot in shots:
		shot.queue_free()
	m.reflect_left = 3.
	m._shoot()
	check(get_nodes_in_group("enemy_bullet").size() == 3,"No volley while reflecting")
	var bullet = m.Bullet.new()
	bullet.info = {"player":true,"kind":"bullet"}
	bullet.height = 90.
	bullet.damage = 50.
	bullet.position = m.position-Vector2(78,90)
	bullet.direction = Vector2.RIGHT
	bullet.hit_layers = 8
	level.add_child(bullet)
	for i in 4:
		await physics_frame
	var returned := false
	for shot in get_nodes_in_group("enemy_bullet"):
		if shot.damage == 20 and shot.direction.x < 0:
			returned = true
	check(returned and m.health == m.max_health,"Reflected projectile")
	m.hit(10,m.position,Vector2.RIGHT,{"kind":"melee"})
	check(m.health < m.max_health,"Melee during reflection")
	m.reflect_left = 0
	m.split_left = .72
	var count: int = director.alive.size()
	for i in 50:
		await physics_frame
	check(m.copies.size() == 2,"Two copies")
	if m.copies.size() == 2:
		var echo = m.copies[0]
		check(echo.shoot_damage == 3 and echo.is_copy,"Copy damage")
		echo.hit(1,echo.position,Vector2.RIGHT)
		check(echo.dead and director.alive.size()==count,"Single-hit illusion")
		m.copies[1].life = .01
		for i in 3:
			await physics_frame
		check(not is_instance_valid(m.copies[1]),"Expiry")
	m._spawn_copies()
	m.hit(99999,m.position,Vector2.ZERO)
	await process_frame
	check(m.dead and m.copies.is_empty(),"Defeat")
	print("Mirror failures ",failed)
	quit(1 if failed else 0)
