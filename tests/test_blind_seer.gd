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
	var m = load("res://scenes/characters/blind_seer.tscn").instantiate()
	world.add_child(m)
	m.player = hero
	m.respawn_time = 0.
	m._set_state(m.State.CHASE)
	m.set_physics_process(false)
	await physics_frame
	check(m.is_elite and m.health == 210 and m.drones.size() == 2,"Elite setup")
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.05)
	hero.passives.shadow = 1.
	check(m._can_see_player(true),"Drones see through stealth")
	hero.passives.shadow = 0.
	m.fire_timer = 0.
	m._physics_process(.016)
	check(m.next_eye == 1 and get_nodes_in_group("enemy_bullet").size() == 1,"Cyan attack")
	var hp = hero.health
	for i in 30:
		await physics_frame
	check(hero.health < hp,"Cyan hit")
	hero.invulnerable = 0.
	hp = hero.health
	m._shoot()
	check(m.next_eye == 0 and get_nodes_in_group("seer_orb").size() == 1,"Orange attack")
	for i in 65:
		await physics_frame
	check(hero.health < hp,"Orange blast")
	var lamps := []
	for i in 3:
		var lamp := Lamp.new()
		world.add_child(lamp)
		lamp.add_to_group("light_fixture")
		lamp.position.x = 90 if i < 2 else 900
		lamp.broken = i == 1
		lamps.append(lamp)
	m._begin("reveal")
	m.hue = "red"
	m._advance(1.)
	check(m.buffs.has("gun") and lamps[0].colour == "red" and lamps[0].duration == 8.,"Light buff")
	check(lamps[1].colour == "" and lamps[2].colour == "","Broken and distant fixtures excluded")
	var before := Vector2(m.global_position)
	m.hue = "green"
	m._reveal()
	check(m.global_position == before and m.buffs.has("light_armor") and lamps[0].colour == "green","Green reveal grants armor in place")
	m.clear_light_buffs()
	hero.invulnerable = 0.
	hp = hero.health
	hero.velocity = Vector2(320,0)
	m._begin("predict")
	m._advance(1.45)
	check(hero.health == hp and m.marks.size() == 3 and m.marks[1].x > hero.position.x,"Strike warning")
	m._advance(.1)
	check(hero.health < hp,"Strike landed")
	m._advance(.5)
	m._begin("predict")
	var eye = m.drones[0]
	var bolt = load("res://scripts/effects/bullet.gd").new()
	bolt.info = {"player":true}
	bolt.height = eye.lift
	bolt.damage = 40.
	bolt.position = eye.position-Vector2(65,eye.lift)
	world.add_child(bolt)
	await physics_frame
	await physics_frame
	await physics_frame
	check(eye.health == 0 and m.marks.size() == 2,"Player bullet disables one drone")
	eye.advance(2.)
	m.drones[1].hit(40.,Vector2.ZERO,Vector2.ZERO,{"player":true})
	check(m.blind() and m.marks.is_empty() and m.action == "" and not m._sees_invisible(),"Both drones lost")
	m.hit(20.,Vector2.ZERO,Vector2.ZERO)
	check(m.health == 185.,"Blind vulnerability")
	m._physics_process(6.1)
	check(eye.health == 40 and m.drones[1].health == 0 and not m.blind(),"Independent rebuild")
	m._physics_process(2.)
	check(m.drones[1].health == 40,"Second rebuild")
	m._go_down()
	check(m.blind() and m.dead,"Death disables drones")
	print("Blind Seer failures ",failures)
	quit(int(failures > 0))


class Lamp extends Node2D:
	var colour := ""
	var duration := 0.
	var broken := false
	func zone_center(): return global_position
	func is_broken(): return broken
	func is_lit(): return true
	func is_friendly(): return false
	func force_colour(c,seconds):
		colour = c
		duration = seconds
