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
			assert(not foe.buffs.has("light_mutation") and foe.max_health == hp,id)
			foe.free()
			continue
		assert(foe.buffs.light_mutation == 8. and not foe.buffs.has("mutation"),id)
		assert(foe.sprite.scale.is_equal_approx(size*1.2),id)
		assert(is_equal_approx(foe.max_health,hp*1.25) and is_equal_approx(foe.health,hp*.75),id)
		assert(foe.nameplate.health == foe.health and foe.nameplate.max_health == foe.max_health,id)
		foe.stagger(.2,Vector2(200,0))
		assert(foe._knock == Vector2(100,0),id)
		foe._update_light_buffs(3.)
		foe.health -= hp*.25
		foe.light_hit("green",null)
		assert(foe.buffs.light_mutation == 8. and is_equal_approx(foe.health,hp*.5),id)
		foe.buffs["mutation"] = .35 # Chemist serum is independent.
		foe._update_light_buffs(7.9)
		assert(foe.buffs.has("light_mutation") and not foe.buffs.has("mutation"),id)
		foe._update_light_buffs(.11)
		assert(foe.max_health == hp and is_equal_approx(foe.health,hp*.4),id)
		assert(foe.sprite.scale.is_equal_approx(size) and foe.nameplate.position.is_equal_approx(plate),id)
		foe.stagger(.2,Vector2(200,0))
		assert(foe._knock == Vector2(200,0),id)
		foe.light_hit("pink",null)
		foe.light_hit("green",null)
		assert(is_equal_approx(foe.max_health,hp*(1.+.25*foe.light_empower)),id)
		foe.clear_light_buffs()
		assert(foe.max_health == hp and not foe.buffs.has("light_mutation"),id)
		foe.emp_timer = 1.
		foe.light_hit("green",null)
		assert(foe.max_health == hp,id)
		foe.free()
	print("Green Mutation passed on ",director.ENEMY_SCENES.size()," enemy types plus 3 immune bosses")
	quit()
