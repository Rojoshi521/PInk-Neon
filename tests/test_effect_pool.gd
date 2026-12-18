extends SceneTree
const Graphics = preload("res://scripts/graphics.gd")
var failed := 0

func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failed += 1


func _run():
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var bullet = load("res://scripts/effects/bullet.gd")
	var digits = load("res://scripts/effects/damage_number.gd")
	var explosion = load("res://scripts/effects/explosion.gd")
	var sparks = load("res://scripts/effects/sparks.gd")
	var first = bullet.take(bullet)
	first.info = {"player":true,"weapon":"rifle","pixel":true}
	first.damage = 999.
	first.max_distance = 3.
	first.height_rate = .3
	first.pierce = 3
	first.storm = true
	first.ricochet = .75
	first.width = 4.
	var target := Area2D.new()
	stage.add_child(target)
	first.exclude.append(target.get_rid())
	first.seeking = null
	stage.add_child(first)
	first.light_target = target
	first.seeking = stage
	first._retire()
	var next = bullet.take(bullet)
	check(first==next and next.info.is_empty() and next.damage==10. and next.max_distance==1800.,"Fresh bullet defaults")
	check(next.height_rate==0. and next.pierce==0 and next.exclude.is_empty() and not next.seeking and not next.light_target,"Stale aim")
	check(not next.storm and next.ricochet==0. and next.width==1. and next.hit_layers==9,"Stale projectile modifiers")
	next.max_distance = 1.
	stage.add_child(next)
	check(next.is_in_group("enemy_bullet"),"Enemy shot missing")
	var fist = load("res://scripts/effects/neon_fist.gd").new()
	fist.rocket = true
	stage.add_child(fist)
	check(next.material.blend_mode==CanvasItemMaterial.BLEND_MODE_ADD and fist.material!=next.material,"Special shot changed shared tracer material")
	fist.queue_free()
	for i in 3: await physics_frame
	check(not next.is_inside_tree() and not next.is_in_group("enemy_bullet"),"Retired shot in combat")
	var third = bullet.take(bullet)
	third.info = {"player":true}
	stage.add_child(third)
	check(not third.is_in_group("enemy_bullet"),"Player shot inherited enemy group")
	var crit = digits.take(digits)
	crit.amount = 358
	crit.critical = true
	crit.life = .01
	stage.add_child(crit)
	crit._process(.02)
	var plain = digits.take(digits)
	plain.amount = 4
	stage.add_child(plain)
	check(plain==crit and plain._digits.size()==1 and plain._digits[0]==4 and not plain.critical and plain.modulate.a==1.,"Critical number carried over")
	var blast = explosion.blast(stage,Vector2.ZERO,145.,0.,Color.RED,{"stagger":1.,"exclude":target},true)
	await process_frame
	blast._process(.5)
	var other = explosion.blast(stage,Vector2.ONE,15.,0.,Color.BLUE)
	check(other==blast and not other.hurts_player and other.exclude==null and other._t==0. and other.stagger==0.,"Blast carried over")
	var states := []
	for level in [0,1,2]:
		Graphics.particles = level
		seed(100)
		var burst = sparks.take(sparks)
		stage.add_child(burst)
		states.append(randi())
		check(burst._points.size()==[3,6,10][level] and burst._age==0.,"Spark budget or age")
		burst._process(.5)
	check(states[0]==states[1] and states[1]==states[2],"Graphics changed combat RNG")
	var store = stage.get_meta("effect_reserve")
	check(store.reused>=5,"Missing reuse")
	stage.queue_free()
	for i in 4: await process_frame
	check(store.closed and store.bins.is_empty(),"Effects survived level change")
	print("Pool reuse ",store.reused,", failures ",failed)
	quit(int(failed>0))
