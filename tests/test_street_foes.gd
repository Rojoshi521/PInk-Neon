extends SceneTree
## Run with --headless --fixed-fps 60. Exercise real physics, damage and cooldowns.
const MUTANTS := ["armadillo","jellyfish","chameleon","spider","porcupine","anglerfish","kangaroo"]
const HumanRig = preload("res://scripts/streets/human_rig.gd")
const Difficulty = preload("res://scripts/run/difficulty.gd")
var world := Node2D.new()
var hero
var failures := 0


func _initialize():
	call_deferred("_run")


func check(value: bool, message: String):
	if not value:
		failures += 1
		push_error(message)


func spawn(id: String, point := Vector2.ZERO):
	var e = load(Difficulty.ENEMY_SCENES[id]).instantiate()
	e.position = point
	e.player = hero
	e.respawn_time = 0.
	world.add_child(e)
	e._set_state(e.State.CHASE)
	return e


func _run():
	seed(871)
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.add_child(world)
	current_scene = world
	hero = load("res://scenes/player.tscn").instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)
	hero.shield = 0.
	hero.invulnerable = 0.
	hero.max_health = 10000.
	hero.health = hero.max_health
	check(Difficulty.DEBUT.size()==22,"Incorrect number of recruits")
	for wave in range(6,51):
		var roster := Difficulty.roster(wave)
		check(roster.size()==7+(wave-5)/3+(wave-5)/2,"Wave size %d"%wave)
		for id in Difficulty.DEBUT:
			var first: int = Difficulty.DEBUT[id]
			if first>=wave: check(roster.count(id)==int(first==wave),id+" debut")
	for id in Difficulty.DEBUT:
		hero.position = Vector2(127,0)
		var e = spawn(id)
		var hp: float = hero.health
		check(e.kind==id and e.is_elite==(id in Difficulty.ENDLESS_ELITES),id+" tier")
		check((e.sprite is HumanRig)==(id not in MUTANTS),id+" rig family")
		if e.sprite is HumanRig:
			check(e.sprite.heads.size()==5 and e.sprite.torsos.size()==5,id+" projection count")
			var bounds := Rect2(Vector2.ZERO,e.sprite.atlas.get_size())
			for part in e.sprite.heads+e.sprite.torsos+[e.sprite.arm,e.sprite.legs,e.sprite.profile_leg,e.sprite.gear]:
				check(part.has_area() and bounds.encloses(part),id+" atlas region")
			if id!="skater":
				check(is_equal_approx(e.sprite.hips.y,-HumanRig.HIP_HEIGHT),id+" hip alignment")
				check(is_equal_approx(e.sprite.neck.y,e.sprite.hips.y-HumanRig.TORSO_LENGTH),id+" neck alignment")
			for direction in e.DIRECTIONS:
				e.facing = direction
				e._update_animation(0.)
				check(e.sprite.view==e.sprite.VIEWS[direction] and (e.sprite.mirror<0.)==direction.contains("w"),id+" "+direction)
		else:
			check(e.sprite.poses.size()==5 and e.sprite.atlas!=null,id+" animation")
		var seen := {}
		for tick in ceili(60.*(e.windup+e.duration+.35)):
			await physics_frame
			seen[e.sprite.pose_index] = true
			if id=="magician" and e.action=="windup": e.moves.cup = 2
		check(seen.has(3) and seen.has(4) and e.action=="",id+" windup, release and recovery")
		check(hero.health<hp,id+" failed to hit stationary target")
		print(id," damage ",hp-hero.health)
		e._go_down()
		await physics_frame
		for bullet in get_nodes_in_group("enemy_bullet"): bullet.queue_free()
		e.free()
		await physics_frame
	await special_checks()
	print("Street roster checked. Failures ",failures)
	quit(int(failures>0))


func special_checks():
	hero.position = Vector2(180,0)
	var guard = spawn("bouncer")
	guard.aim = Vector2.RIGHT
	guard.hit(20,Vector2.ZERO,Vector2.LEFT)
	check(is_equal_approx(guard.health,guard.max_health-4.4),"Shield facing")
	guard.hit(20,Vector2.ZERO,Vector2.RIGHT)
	check(is_equal_approx(guard.health,guard.max_health-24.4),"Open back")
	guard.set_physics_process(false)
	guard.position = Vector2(0,200)
	var doc = spawn("paramedic")
	for i in 47: await physics_frame
	check(doc.moves.patient==guard and guard.health>guard.max_health-24.4,"Healing")
	var healed: float = guard.health
	if is_instance_valid(doc.moves.tether):
		doc.moves.tether.hit(50,Vector2.ZERO,Vector2.RIGHT)
	for i in 14: await physics_frame
	check(guard.health==healed,"Severed link")
	doc.free()
	var grave = spawn("undertaker")
	guard._go_down()
	for i in 65: await physics_frame
	check(is_instance_valid(grave.moves.servant),"Echo resurrection")
	grave._go_down()
	await physics_frame
	check(get_nodes_in_group("npc").filter(func(n): return n.has_meta("borrowed")).is_empty(),"Orphan summon")
	grave.free()
	guard.free()
	var lizard = spawn("chameleon")
	for color in lizard.LIGHT_COLORS:
		lizard.light_hit(color,null)
		check(lizard.camouflage_color==lizard.LIGHT_COLORS[color],"Camouflage "+color)
	lizard.hit(1,Vector2.ZERO,Vector2.LEFT)
	check(lizard.camouflage==0,"Camouflage break")
	lizard.free()
	var tax = spawn("tax_collector")
	var stack = load("res://scripts/run/scrap_pickup.gd").new()
	stack.position = Vector2(-109,0)
	stack.value = 9
	stack.player = hero
	world.add_child(stack)
	tax.moves.levy()
	check(tax.bonus_scrap==5 and stack.value==4 and tax.armor>.09,"Scrap conservation")
	stack.free()
	load("res://scripts/run/scrap_pickup.gd").drop_for(tax,hero,false)
	check(get_first_node_in_group("scrap_stack").value==5,"Stolen Scrap returned")
	tax.free()
	var puppet = spawn("marionettist")
	puppet.moves.dolls[0].hit(50,Vector2.ZERO,Vector2.RIGHT)
	await physics_frame
	check(not puppet.moves.has_doll(0) and puppet.moves.has_doll(1),"Independent puppets")
	puppet.free()
	var street = load("res://scripts/run/street_terrain.gd").new()
	world.add_child(street)
	street.set_physics_process(false)
	street.hide()
	var water = street.put(Vector2i.ZERO,"water",0.)
	var pool = street.put(Vector2i.RIGHT,"water",0.)
	var roof = street.put(Vector2i.UP,"water",160.)
	var jelly = spawn("jellyfish")
	jelly.moves.conduct()
	check(water.charge>0 and pool.charge>0 and roof.charge==0,"Water conduction and elevation")
	jelly.free()
	street.free()
	var rolling = spawn("armadillo")
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(14,240)
	wall.add_child(shape)
	wall.position = Vector2(-70,0)
	world.add_child(wall)
	await physics_frame
	rolling.action = "active"
	rolling.aim = Vector2.LEFT
	rolling.moves.rush(.1,680.,97.,1.,285.)
	check(rolling.aim.x>0 and rolling.moves.bounces==1,"Shell rebounds")
	rolling.cancel()
	check(rolling.vulnerable>0,"Crash exposes shell")
	rolling.free()
	wall.free()
