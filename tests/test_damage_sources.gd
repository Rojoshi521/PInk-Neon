extends SceneTree

class Source extends Node2D:
	var display_name := "Test source"

func _initialize():
	call_deferred("_run")

func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.add_chip("circuit_breaker")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	var origin := Source.new()
	world.add_child(origin)
	var losses := []
	var absorbed := []
	var blocked := []
	p.damage_source_recorded.connect(func(amount,kind,who): losses.append([kind,who,amount]))
	p.shield_absorbed.connect(func(amount,who): absorbed.append([who,amount]))
	p.circuit_breaker_triggered.connect(func(amount,who): blocked.append([who,amount]))
	p.shield = 5.
	p.hit(15.,Vector2.ZERO,Vector2.RIGHT,{"attacker":origin,"bleed":6.})
	assert(losses.is_empty() and absorbed == [["Test source",5.0]] and blocked == [["Test source",10.0]])
	var vial = load("res://scripts/effects/poison_grenade.gd").new()
	vial.thrower = origin
	vial.to = p.global_position
	vial.damage = 4.
	world.add_child(vial)
	origin.free()
	vial._explode()
	assert(losses.back()[0] == "explosive" and losses.back()[1] == "Test source")
	p._add_status("bleed",2.,5.,"Weaker")
	p._update_run(.5,false)
	assert(losses.has(["bleed","Test source",3.0]))
	assert(losses.any(func(x): return x[0] == "poison" and x[1] == "Test source"))
	p._add_status("bleed",8.,4.,"Stronger")
	p._update_run(.5,false)
	assert(losses.has(["bleed","Stronger",4.0]))
	p.light_hit("red",null)
	assert(losses.back()[0] == "light" and losses.back()[1] == "Red light")
	var field = load("res://scripts/effects/damage_field.gd").new()
	field.hurts_player = true
	field.info = {"kind":"hazard","source_name":"Grenadier"}
	world.add_child(field)
	field.global_position = p.global_position
	field._hurt(4.)
	assert(losses.back()[0] == "hazard" and losses.back()[1] == "Grenadier")
	print("Damage attribution checks passed")
	world.free()
	quit()
