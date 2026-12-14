extends SceneTree

func _initialize():
	call_deferred("_run")


func _run():
	var run = root.get_node("Run")
	assert(run.skills.path.is_empty())
	var keys := {}
	for hero in run.CHARACTERS:
		run.new_run(hero)
		run.loadout_done = true
		for branch in run.CHARACTERS[hero].passives:
			for i in [0,1,2,4,7,3,6,8,5]:
				run.skills.award(hero)
				assert(run.learn(hero,branch,i))
				if i >= 3:
					var flag = run.skills.PATHS[branch][i-3][1]
					assert(not keys.has(flag))
					keys[flag] = true
		var world := Node2D.new()
		root.add_child(world)
		var p = load("res://scenes/player.tscn").instantiate()
		world.add_child(p)
		p.set_physics_process(false)
		p.on_round_start()
		p.shield = 0
		p.aim_override = Vector2(900,-110)
		var t = p.trio
		var a = p.passives
		var foe = load("res://scenes/characters/guard_h1.tscn").instantiate()
		foe.position = Vector2(260,0)
		foe.max_health = 3000
		world.add_child(foe)
		foe.set_physics_process(false)
		await physics_frame
		match hero:
			"protagonist":
				p.weapon_index = p.weapon_slots.find("pistol")
				a.last_weapon = "rifle"
				a.draw_weapon("pistol")
				assert(a.primed and a.quickdraw == 3.)
				p.fire(p.weapon_stats.pistol)
				var bullets = world.get_children().filter(func(n): return n.get_script() == p.Bullet)
				assert(bullets.size() == 3)
				for b in bullets:
					assert(b.info.crit and b.pierce == 1)
				a._combo(foe,"rifle")
				a._combo(foe,"pistol")
				assert(p.shield == 8. and a.marks[foe.get_instance_id()].remaining == 2.)
			"photographer":
				a.flash_cd = 5.
				a.focus[foe] = 6.
				for i in 4:
					var info := {"weapon":"rifle"}
					a.resolve_hit(foe,10.,info)
					assert(info.crit)
				assert(a.hits == 0 and a.flash_cd == 3.)
				assert(a.focus_percent(6.) == 40.)
			"volt":
				assert(a.shadow == 2.)
				p.start_dash(Vector2.RIGHT)
				a.dodge(Vector2.LEFT)
				assert(p.shield == 10.)
				var slashes = world.get_children().filter(func(n): return n.get("kind") == "crescent")
				assert(slashes.size() == 5)
			"swarm":
				assert(t.bees() == 1 and t.barrier == 0.)
				t.spend()
				assert(t.block() and t.flights.is_empty() and p.shield == 12.)
				run.trio_kills = 4
				assert(t.bees() == 2)
				t.mark(foe,8.,{"kind":"companion","stinger":true})
				assert(t.pollen[foe] == 9. and p.shield == 13.)
			"hotwire":
				assert(t.heat == 4 and t.swings == 2)
				t.attack(Vector2.RIGHT)
				assert(t.heat == 6 and t.swings == 0 and p.shield == 5.)
				t.cooling = .01
				t.tick(.02)
				assert(t.heat == 5)
			"highscore":
				t.energy = 0.
				p.dash_charges = 0
				assert(t.revive() and not t.revive())
				assert(t.combo == 10 and t.energy == t.capacity() and p.invulnerable == 4.)
				t.spend()
				assert(t.energy == t.capacity()-3)
				t.boost = "SPEED"
				t.spend()
				assert(t.energy == t.capacity()-3)
				assert(p.dash_charges == p.max_dash_charges())
		await create_timer(.5).timeout
		if hero == "hotwire":
			assert(p.shield == 10.)
		world.queue_free()
		await process_frame
		print(hero," specializations OK")
	print(keys.size()," unique specialization keys")
	quit()
