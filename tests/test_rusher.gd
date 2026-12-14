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
	var m = load("res://scenes/characters/rusher.tscn").instantiate()
	world.add_child(m)
	m.player = hero
	m.respawn_time = 0.
	m._set_state(m.State.CHASE)
	m.set_physics_process(false)
	await physics_frame
	check(m.is_elite and m.health == 180 and m.sprite.sheet != null,"Elite art")
	check(is_equal_approx(m._speed_mult(),1.35),"Permanent orange")
	m.light_hit("orange",null)
	check(is_equal_approx(m._speed_mult(),1.7),"Environmental orange")
	m.overlit = 0.
	m._sync_orange()
	for heading in m.DIRECTIONS:
		m.facing = heading
		m._update_animation(.1)
		await process_frame
	var summon := CharacterBody2D.new()
	summon.add_to_group("npc")
	world.add_child(summon)
	m._chase(.01)
	check(m.action=="slide","Close attack")
	check(summon in m.pass_through,"Summon is ignored during slide")
	summon.free()
	check(m.get_collision_exceptions().size()==1 and m.pass_through.size()==1,"Freed summon exception cleaned up")
	m._advance(.2)
	check(get_nodes_in_group("enemy_bullet").size()==8,"Eight pellets")
	for shot in get_nodes_in_group("enemy_bullet"):
		shot.queue_free()
	m._advance(.34)
	check(m.pass_through.is_empty(),"Slide cleanup")
	m.position = Vector2.ZERO
	m.blitz_cd = 0
	m._chase(.01)
	check(m.action=="windup","Blitz warning")
	var hp: float = hero.health
	for frame in 142:
		await physics_frame
		if m.action=="":
			break
		m._advance(1./60.)
		m._update_animation(1./60.)
	check(m.action=="" and m.dashes_left==0 and m.pass_through.is_empty(),"Blitz completion")
	check(hero.health == hp-36,"One hit per dash")
	var trails := get_nodes_in_group("light_fixture")
	check(trails.size()==3,"Three trails")
	for tr in trails:
		check(tr.covers(hero.position) and not tr.covers(hero.position,90.),"Trail floor")
		tr._process(4.1)
		check(tr.is_queued_for_deletion(),"Trail expiry")
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(24,280)
	wall.add_child(shape)
	wall.position = Vector2(120,0)
	world.add_child(wall)
	m.position = Vector2.ZERO
	m.dashes_left = 3
	m._begin("dash")
	for i in 12:
		await physics_frame
		m._advance(1./60.)
		if m.action=="stun":
			break
	check(m.action=="stun" and m.dashes_left==0,"Wall stun")
	m._advance(1.51)
	check(m.action=="","Stun recovery")
	m._begin("inject")
	m._advance(.45)
	m.stasis_timer = 1.
	m._physics_process(.01)
	check(m.boost>0 and m.stasis_timer==0 and is_equal_approx(m._speed_mult(),1.89),"Adrenaline")
	m.boost = .01
	m._physics_process(.02)
	check(m.exhausted>0 and m._speed_mult()==1.,"Exhausted")
	m.exhausted = .01
	m._physics_process(.02)
	check(is_equal_approx(m._speed_mult(),1.35),"Recovered")
	m.hit(99999,m.position,Vector2.ZERO)
	check(m.dead,"Elimination")
	print("Rusher failures ",failures)
	quit(1 if failures else 0)
