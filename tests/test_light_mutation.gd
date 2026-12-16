extends SceneTree

func _initialize():
	call_deferred("_run")


func _run():
	var director = load("res://scripts/run/cell_director.gd")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var hero = load("res://scenes/player.tscn").instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)
	for id in director.ENEMY_SCENES.keys() + ["rampage","prism","rgb01"]:
		var foe
		if id in director.ENEMY_SCENES:
			foe = load(director.ENEMY_SCENES[id]).instantiate()
		else:
			foe = director.ArenaBoss.new()
			foe.setup(id,world)
		world.add_child(foe)
		foe.set_physics_process(false)
		var hp: float = foe.max_health
		var size: Vector2 = foe.sprite.scale
		var start: Vector2 = foe.global_position
		var plate: Vector2 = foe.nameplate.position
		foe.health = hp*.6
		foe.light_hit("green",null)
		assert(foe.global_position == start,id)
		if id not in director.ENEMY_SCENES:
			assert(not foe.buffs.has("light_armor") and foe.max_health == hp,id)
			foe.free()
			continue
		var base: float = 1.0 - foe.armor
		assert(foe.buffs.light_armor == 8. and is_equal_approx(foe._armor_multiplier(),base*.8),id)
		assert(foe.sprite.scale == size and foe.nameplate.position == plate,id)
		assert(foe.max_health == hp and is_equal_approx(foe.health,hp*.6),id)
		foe.stagger(.2,Vector2(200,0))
		assert(foe._knock == Vector2(200,0),id)
		foe._update_light_buffs(3.)
		foe.light_hit("green",null)
		assert(foe.buffs.light_armor == 8. and is_equal_approx(foe._armor_multiplier(),base*.8),id)
		foe.armor_break_timer = 1.
		assert(foe._armor_multiplier() == 1.,id)
		foe.armor_break_timer = 0.
		foe._update_light_buffs(8.1)
		assert(is_equal_approx(foe._armor_multiplier(),base),id)
		foe.light_hit("pink",null)
		foe.light_hit("green",null)
		foe.light_hit("green",null)
		assert(is_equal_approx(foe._armor_multiplier(),base*(1.-.2*foe.light_empower)),id)
		foe.clear_light_buffs()
		assert(is_equal_approx(foe._armor_multiplier(),base) and not foe.buffs.has("light_armor"),id)
		foe.emp_timer = 1.
		foe.light_hit("green",null)
		assert(not foe.buffs.has("light_armor"),id)
		foe.free()
	print("Green armor passed on ",director.ENEMY_SCENES.size()," enemy types plus 3 immune bosses")
	quit()
