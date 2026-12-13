extends SceneTree

var failures := 0

func _initialize():
	call_deferred("_run")


func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)


func _run():
	var run = root.get_node("Run")
	run.new_run()
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var hero = load("res://scenes/player.tscn").instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)
	hero.position = Vector2(220,0)
	hero.shield = 0
	hero.invulnerable = 0
	var m = load("res://scenes/characters/clipper.tscn").instantiate()
	world.add_child(m)
	m.player = hero
	m.respawn_time = 0.
	m._set_state(m.State.CHASE)
	m.set_physics_process(false)
	await physics_frame
	check(m.is_elite and m.health == 320 and m.sprite.sheet != null,"Elite art")
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.05)
	m._chase(.016)
	check(m.action == "wind","Windup")
	m._advance(.81)
	m._advance(3.)
	check(m.action == "" and m.fire_timer == 2.,"Recovery")
	var bullets := get_nodes_in_group("enemy_bullet")
	check(bullets.size() == 30,"Barrage count")
	var charged := 0
	for b in bullets:
		if b.info.has("spectrum"):
			charged += 1
		b.free()
	check(charged == 5,"Every sixth shot charged")
	for i in 6:
		m._begin("lock")
		m.color_index = i
		m._advance(.81)
		m._advance(.59)
		bullets = get_nodes_in_group("enemy_bullet")
		check(bullets[0].color == m.LIGHT_COLORS[m.HUES[i]],"Lock tint")
		match i:
			0: check(bullets[0].damage == 6.,"Red damage")
			1:
				check(bullets.size() == 11,"Orange fire rate")
				hero.hit(4.,Vector2.ZERO,Vector2.ZERO,bullets[5].info)
				check(hero.debuffs.has("slow"),"Orange debuff")
			2: check(not bullets[0].bounced,"Green bounce")
			3:
				m.hit(45.,Vector2.ZERO,Vector2.ZERO)
				check(m.lock_shield == 55. and m.health == 320,"Temporary shield")
			4: check(bullets.size() == 18,"Purple spread")
			5: check(bullets[5].explosive and not bullets[4].explosive,"Pink detonation")
		for b in bullets:
			b.free()
	m._begin("warn")
	m._advance(1.5)
	check(m.action == "sweep" and m.lock_shield == 0.,"Overdrive")
	var start_angle = m.aim
	m._advance(4.)
	check(m.action == "hot" and is_equal_approx(m.aim-start_angle,deg_to_rad(160.)),"Sweep arc")
	check(get_nodes_in_group("enemy_bullet").size() == 120,"Six streams")
	m.hit(20.,Vector2.ZERO,Vector2.ZERO)
	check(m.health == 294.,"Overheat damage")
	m._advance(3.5)
	check(m.action == "","Cooled down")
	m._go_down()
	check(m.dead,"Defeat")
	print("Clipper failures ",failures)
	quit(int(failures > 0))
