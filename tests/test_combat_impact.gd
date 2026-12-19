extends SceneTree
## Exercise live targets, real collision contacts and the arena reward path.
## Add -- --preview with the rendered game to save two reference frames.
const Rules = preload("res://scripts/effects/impact_rules.gd")
var failures := 0
var checks := 0
var preview := false
var d
var p
var fx
var settings
var run
var targets := []


func _initialize():
	call_deferred("_run")


func check(ok: bool,message: String):
	checks += 1
	if ok: return
	failures += 1
	push_error(message)


func guard(at: Vector2):
	var n = load("res://scenes/characters/guard_h1.tscn").instantiate()
	n.position = at
	n.respawn_time = 0
	current_scene.add_child(n)
	n.set_physics_process(false)
	n.max_health = 100.
	n.health = 100.
	n.height = p.height
	n._update_animation(0.)
	targets.append(n)
	return n


func shoot(n,damage: float,info: Dictionary):
	n.hit(damage,n.global_position-Vector2.DOWN*(n.height+94.),Vector2.RIGHT,info)
	n._update_hit_feedback(.01)


func screenshot(label: String):
	if not preview: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/impact_"+label+".png")


func _run():
	preview = "--preview" in OS.get_cmdline_user_args()
	settings = root.get_node("Settings")
	settings.loading = true
	settings.hitstop = 0
	root.get_node("MenuAudio").silent_simulation = true
	run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	# Lamp colors vary per run. Keep armor and shield grants under test control.
	level.get_node("LightEffects").enabled = false
	d = level.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0.
	d.event_chance = 0.
	# Use the city benchmark's synchronous warmup for deterministic captures.
	if preview:
		for kind in d.ENEMY_SCENES: d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	p = d._player()
	p.invulnerable = 9999.
	fx = p.impacts
	while d.phase!=d.Phase.FIGHT: await physics_frame
	for n in d.alive:
		n.set_physics_process(false)
		n.hide()
	d._banner_t = 0.
	for i in 9: await process_frame
	await feedback()
	await collisions()
	await deaths()
	await timing()
	for n in targets:
		if is_instance_valid(n): n.queue_free()
	await process_frame
	await boss()
	print("Combat impacts ",checks," checks, ",failures," failures")
	quit(int(failures>0))


func feedback():
	var n = guard(p.global_position+Vector2(330,50))
	var off = guard(Vector2(-60000,29000))
	var base := {"player":true,"weapon":"rifle","kind":"bullet"}
	shoot(off,10.,base)
	check(off.health==90. and not off.hit_numbers and fx.active.is_empty(),"Distant hits still deal damage without local effects")
	n.shield = 15.
	shoot(n,7.,base)
	check(n.health==100. and n.shield==8. and fx.active.back().kind=="shield","Shield ripple")
	shoot(n,16.,base)
	check(n.health==92. and n.shield==0. and n.hit_numbers.shield.amount==15,"Shield break and spillover")
	check(fx.active.any(func(f):return f.kind=="shatter"),"Shield fragments")
	shoot(n,4.,base)
	check(n.hit_numbers.normal.amount==12 and fx.number_count==2,"Merge same target and channel")
	n.armor = .25
	shoot(n,80.,base)
	check(n.health==28. and n.armor_break_timer>0. and fx.active.back().kind=="plate","Damage reduction before armor fracture")
	shoot(n,8.,base)
	check(n.health==20.,"Fractured armor")
	await create_timer(.9).timeout
	check(fx.number_count==0 and fx.active.is_empty(),"Return labels and bursts to pool")
	n.hide()
	var hero = run.character
	var line := []
	for i in 6:
		line.append(guard(p.global_position+Vector2((i-2.5)*235.,-120.+absf(i-2.5)*105.)))
	await process_frame
	for i in 6:
		run.character = run.CHARACTERS.keys()[i]
		var hit := base.duplicate()
		hit.crit = i==1 or i==4
		hit.weak_point = i==4
		shoot(line[i],53.,hit)
		check(fx.active.any(func(f): return f.rider==run.character) and line[i].impact_direction==Vector2.RIGHT,"Rider feedback "+run.character)
	run.character = hero
	check(fx.active.any(func(f):return f.weak and f.critical),"Weak point")
	check(Engine.time_scale==1.,"Disabled hitstop")
	for i in 4: await process_frame
	await screenshot("hits")
	for target in line: target.hide()
	await create_timer(.85).timeout
	for i in 220:
		fx.number(n,n.global_position,1,"stress"+str(i))
		fx.burst(n.global_position,Vector2.RIGHT,"bullet",Color.WHITE,.15)
	check(fx.number_count==32 and fx.active.size()<=7,"Ordinary hit budget")
	for i in 90: fx.burst(n.global_position,Vector2.RIGHT,"ice",Color.WHITE,.2,true)
	check(fx.active.size()<=fx.MAX_BURSTS and fx.active.size()+fx.reserve.size()==fx.MAX_BURSTS,"Burst storage")
	await create_timer(.85).timeout
	check(fx.active.is_empty() and fx.number_count==0,"Pool drains after crowded hits")
	var permanent = guard(Vector2(-60300,29000))
	permanent.set_meta("roster_id","h1")
	shoot(permanent,150.,base)
	var returning = guard(p.global_position+Vector2(-230,65))
	returning.respawn_time = .15
	var resting_scale: Vector2 = returning.sprite.scale
	shoot(returning,140.,{"impact":"poison"})
	await create_timer(1.).timeout
	check(not is_instance_valid(permanent),"Retire the whole wave actor after fading")
	check(not returning.dead and returning.sprite.scale==resting_scale and returning.nameplate.visible,"Respawn restores body and UI")
	returning.hide()


func collisions():
	var origin := Vector2(81000,84000)
	for i in 4:
		var at := origin+Vector2(0,720*i)
		var n = guard(at)
		n.height = 0.
		var other
		if i==0 or i==3:
			other = StaticBody2D.new()
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			shape.shape.size = Vector2(40.,180.)
			other.add_child(shape)
		elif i==1:
			other = guard(at+Vector2(72.,0))
			other.height = 0.
		else:
			other = load("res://scenes/props/barrel.tscn").instantiate()
		if i!=1:
			other.position = at+Vector2(61. if i!=2 else 71.,0)
			current_scene.add_child(other)
		await physics_frame
		shoot(n,1.,{"player":true})
		n.stagger(.5,Vector2.RIGHT*800.)
		if i==3: p.sets.marked.append(n)
		n.velocity = n._knock
		n.move_and_slide()
		n._impact_collision(Vector2.RIGHT*800.)
		check(n.health==(34. if i==3 else 55.) and n._knock==Vector2.ZERO,"Single slam "+str(i)+" HP "+str(n.health))
		if i==1: check(other.health==56.,"Enemy transfers damage")
		if i==2: check(other.durability<=0.,"Barrel destroyed")
		if i==3: check(n not in p.sets.marked,"Human Bullet consumed once")
	var slider = guard(origin-Vector2(900,0))
	slider.terrain_kind = "ice"
	slider.stagger(.3,Vector2(490,0))
	check(slider._knock.x>490. and slider.stagger_timer>.3,"Ice slide")
	slider.terrain_kind = "slime"
	slider.stagger(.3,Vector2(490,0))
	check(slider._knock.x>800.,"Slime slide")
	slider.terrain_kind = ""
	slider.impact_id = "bouncer"
	slider.stagger(.3,Vector2(490,0))
	check(slider._knock.x<300.,"Heavy resistance")


func deaths():
	for row in [[149,0],[150,1],[199,1],[200,2],[300,3],[499,3],[500,4]]:
		check(Rules.overkill(row[0],100.)==row[1],"Overkill threshold "+str(row[0]))
	var hits := {"bullet":{},"crit":{"crit":true},"blast":{"blast_fx":true},
		"shock":{"electric":true},"fire":{"impact":"burn"},"ice":{"infusion":"blue"},
		"poison":{"source":"contagion"},"dash":{"dash":true},"gravity":{"source":"singularity"},
		"laser":{"kind":"rail"},"crash":{"impact":"crash"},"vapor":{}}
	for i in hits.size():
		var id: String = hits.keys()[i]
		var n = guard(p.global_position+Vector2((i%4-1.5)*210.,(floori(i/4.)-1)*160.))
		shoot(n,501. if id=="vapor" else 102.,hits[id])
		var f = fx.active.back()
		check(n.dead and f.lethal and f.kind==id,"Finisher "+id)
		if id=="laser": check(f.silhouette!=null,"Cut in two")
	await physics_frame
	check(targets.back().get_node("FeetCollision").disabled,"No collision during death")
	await create_timer(.8).timeout
	check(targets.back().modulate.a<.01 and fx.active.is_empty(),"Bodies and effects fade")


func timing():
	settings.hitstop = 100
	Engine.time_scale = .15
	fx.stop(20)
	check(is_equal_approx(Engine.time_scale,.15),"Keep existing slow motion")
	Engine.time_scale = 1.
	fx.stop(20)
	check(is_equal_approx(Engine.time_scale,fx.HOLD),"Critical hold")
	for i in 6:
		await process_frame
		fx.stop(20)
	check(is_equal_approx(Engine.time_scale,1.),"Automatic fire cannot extend a freeze")
	fx.stop(60)
	paused = true
	check(is_equal_approx(Engine.time_scale,1.),"Pause restores time")
	paused = false


func boss():
	for enemy in d.alive: enemy.queue_free()
	d.alive.clear()
	run.round_num = 10
	await d._enter_arena("madame_static")
	var b = d.alive[0]
	for i in 25: await process_frame
	b.stagger(.5,Vector2(900,0))
	check(b._knock==Vector2.ZERO and b.stagger_timer<=.1,"Boss holds arena position")
	for i in 70: fx.burst(b.global_position,Vector2.RIGHT,"smoke",Color.WHITE,.1,true)
	shoot(b,b.max_health*15.,{"player":true,"weapon":"rifle","crit":true})
	check(b.dead and fx.finale and fx.finale.boss=="madame_static","Reserved finale")
	check(fx.slow_left>0. and Engine.time_scale<.1,"Boss hold then slowdown")
	for i in 44: await process_frame
	await screenshot("boss")
	check(is_instance_valid(d.chest) and d.chest.golden and d.chest._from.is_finite(),"Golden chest from wreckage")
	for i in 88: await process_frame
	check(not fx.finale and Engine.time_scale==1. and d.chest._drop<=.001,"Boss cleanup and landed reward")
	fx.stop(35)
	root.get_node("EnemyAudio").clear()
	current_scene.queue_free()
	for i in 24: await process_frame
	check(Engine.time_scale==1.,"Scene removal restores clock")
	if preview: OS.delay_msec(350)
