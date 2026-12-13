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
	hero.position = Vector2(400,0)
	hero.shield = 0
	hero.invulnerable = 0
	var m = load("res://scenes/characters/inventor.tscn").instantiate()
	world.add_child(m)
	m.player = hero
	m.respawn_time = 0.
	m._set_state(m.State.CHASE)
	m.set_physics_process(false)
	await physics_frame
	check(m.is_elite and m.health == 200 and m.shoot_damage == 0,"Elite setup")
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.05)
	m._shoot()
	check(get_nodes_in_group("enemy_bullet").is_empty(),"No basic attack")
	m._chase(.41)
	check(m.action == "factory" and m.timers.factory == 5.,"Opening cast")
	for i in 4:
		if i != 0:
			m.placement = Vector2(150,i*90)
			m._begin("reactor" if i == 3 else "factory")
		m.model = i
		m._advance(.57)
		m._advance(.5)
		var bot = m.machines.back()
		bot.set_physics_process(false)
		check(bot.health == [40,35,60,80][i],"Device health")
	var zapper = m.machines[0]
	zapper._chase(1.)
	check(get_nodes_in_group("enemy_bullet").size() == 1,"Zapper fires")
	for i in 34:
		await physics_frame
	check(hero.debuffs.has("lab_slow"),"Zapper slows")
	var crawler = m.machines[1]
	hero.global_position = crawler.global_position + Vector2.RIGHT*55
	hero.invulnerable = 0.
	var hp = hero.health
	crawler._chase(.9)
	check(hero.health < hp,"Crawler bite")
	m.machines[2]._chase(.9)
	check(m.buffs.has("bulwark"),"Shield field")
	var reactor = m.machines[3]
	hero.global_position = reactor.global_position+Vector2.RIGHT*155
	hp = hero.health
	hero.invulnerable = 0.
	reactor._chase(3.)
	check(reactor.pulse == 1 and hero.health < hp,"First pulse")
	hp = hero.health
	hero.dash_timer = .1
	reactor._chase(2.)
	check(reactor.pulse == 2 and hero.health == hp,"Dash avoids pulse")
	hero.dash_timer = 0.
	hero._vault_lift = 45.
	reactor._chase(2.)
	check(reactor.pulse == 3 and hero.health == hp,"Vault avoids pulse")
	hero._vault_lift = 0.
	reactor._chase(1.1)
	check(reactor.dead and hero.health < hp,"Reactor detonation")
	hero.position = Vector2.ZERO
	m.health = 100.
	m._begin("serum")
	m._advance(1.)
	var pool = world.get_children().filter(func(n): return n.get_script() == m.Serum).back()
	pool.set_physics_process(false)
	for i in 3:
		pool.formula = i
		pool._apply()
	check(m.health == 102 and hero.statuses.has("poison"),"Regeneration and poison")
	check(m.buffs.has("adrenaline") and hero.debuff_strength.lab_slow == .25,"Adrenaline")
	check(m.buffs.has("mutation") and hero.debuffs.has("mutation"),"Mutation")
	m._begin("reactor")
	m._advance(1.)
	var spare = m.machines.back()
	spare.hit(300.,Vector2.ZERO,Vector2.ZERO,{"player":true})
	check(spare.dead and spare.pulse == 0,"Reactor interrupted")
	crawler.hit(300.,Vector2.ZERO,Vector2.ZERO,{"player":true})
	check(crawler.dead,"Destructible invention")
	m._go_down()
	check(zapper.dead and m.machines.is_empty(),"Shutdown")
	print("Inventor failures ",failures)
	quit(int(failures>0))
