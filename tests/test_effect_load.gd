extends SceneTree
## Repeated visible FX with no targets. Same workload on each pass, including warm-up.
var Bullet
var Number
var Explosion

func _initialize():
	call_deferred("_run")


func _run():
	seed(1737)
	Bullet = load("res://scripts/effects/bullet.gd")
	Number = load("res://scripts/effects/damage_number.gd")
	Explosion = load("res://scripts/effects/explosion.gd")
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var times := []
	var emit := []
	for i in 245:
		var start := Time.get_ticks_usec()
		if i%3==0:
			for j in 15:
				var b = Bullet.take(Bullet)
				b.position = Vector2(960.,540.)
				b.direction = Vector2.from_angle(i*.1+j*TAU/15.)
				b.info = {"player":true,"weapon":"pistol"}
				b.max_distance = 675.
				b.height = 100.
				stage.add_child(b)
			for j in 3:
				var number = Number.take(Number)
				number.position = Vector2(240.+j*600.+(i%28)*8.,300.+i%42*12.)
				number.amount = 100+i
				number.critical = j==1
				stage.add_child(number)
			Explosion.blast(stage,Vector2(960,540)+Vector2.from_angle(i*.07)*340.,105.,0.,Color.CYAN)
			if i>=65: emit.append(Time.get_ticks_usec()-start)
		await process_frame
		if i>=65: times.append(Time.get_ticks_usec()-start)
	for sample in [times,emit]:
		sample.sort()
		print("frame" if sample==times else "spawn batch", " mean %.3f ms, p95 %.3f ms"%[sample.reduce(func(a,b):return a+b)*.001/sample.size(),sample[floori(.95*sample.size())]*.001])
	stage.queue_free()
	for i in 5: await process_frame
	quit()
