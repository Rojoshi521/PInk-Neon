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
	var d = level.get_node("CellDirector")
	d.map_seed = 4545
	root.add_child(level)
	current_scene = level
	while d.phase != d.Phase.FIGHT:
		await physics_frame
	var hero = d._player()
	hero.invulnerable = 999
	var m = d._enemy_scene("chemist").instantiate()
	m.position = hero.position + Vector2(165,0)
	m.respawn_time = 0
	level.add_child(m)
	m.player = hero
	m._set_state(m.State.CHASE)
	m.facing = "w"
	m.set_physics_process(false)
	check(m.is_elite and m.health == 340 and m.sprite.sheet != null,"Elite and artwork")
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.1)
		await process_frame
	m._shoot()
	m._update_animation(.4)
	m._advance(.47)
	var glob = get_first_node_in_group("chemist_glob")
	check(glob != null and glob.tint == m.COLORS[m.chemical],"Reflux")
	hero.invulnerable = 0
	hero.shield = 0
	var hp: float = hero.health
	glob._physics_process(.8)
	check(hero.health == hp,"Glob still airborne at the old impact time")
	glob._physics_process(.2)
	check(hero.health < hp,"Impact")
	hp = hero.health
	glob._physics_process(.5)
	check(hero.health < hp,"Puddle damage")
	hp = hero.health
	glob.lift += 90.
	glob._physics_process(.5)
	check(hero.health == hp,"Deck separation")
	glob._physics_process(4.)
	check(glob.is_queued_for_deletion(),"Expiry")
	await process_frame
	m._begin("cocktail")
	m._advance(.48)
	check(m.mix.size()==2 and m.mix[0]!=m.mix[1] and m.buff_left==7.,"Two compounds")
	m.mix = [m.Compound.ORANGE,m.Compound.CYAN]
	check(is_equal_approx(m._speed_mult(),1.6),"Speed")
	m.hit(20,m.position,Vector2.ZERO)
	check(is_equal_approx(m.health,328.),"Resistance")
	m.mix = [m.Compound.GREEN,m.Compound.PURPLE]
	m.fire_timer = 2.
	m._physics_process(.1)
	check(m.health>328. and m.fire_timer<2.,"Regen and faster cooldown")
	m.buff_left = .01
	m._physics_process(.02)
	check(m.mix.is_empty(),"Buff expiry")
	m._begin("pressure")
	m._advance(1.49)
	check(get_nodes_in_group("chemist_glob").is_empty(),"Blast warning")
	m.position = hero.position+Vector2(90,0)
	hp = hero.health
	m._advance(.02)
	check(get_nodes_in_group("chemist_glob").size()==8 and hero.health < hp,"Pressure Release")
	hp = m.health
	m.hit(20,m.position,Vector2.ZERO)
	check(is_equal_approx(m.health,hp-25.),"Exhausted vulnerability")
	m._advance(2.01)
	check(m.action=="","Recovery")
	m.hit(99999,m.position,Vector2.ZERO)
	await process_frame
	check(m.dead,"Elimination")
	print("Chemist failures ",failed)
	quit(1 if failed else 0)
