extends SceneTree
## Record with --fixed-fps 30 --write-movie res://tests/results/vault_rewards.avi
func _initialize():
	call_deferred("_run")


func _frames(n: int):
	for i in n:
		await process_frame


func _shot(file: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+file+".png")


func _run():
	var workshop = load("res://Cell_Workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await _frames(4)
	var canvas = workshop.canvas
	canvas.choose("floor:blue")
	canvas.fill_floor()
	for a in [["vault",1,2],["slots",3,2]]:
		canvas.choose("city:station_"+a[0])
		canvas.click(Vector2(a[1],a[2]))
	canvas.choose("start")
	canvas.click(Vector2(2,2))
	await _frames(4)
	workshop._toggle_play()
	await _frames(10)
	var hub = canvas.stations
	var vault = hub.machines.filter(func(m): return m.get_meta("station")=="vault").front()
	var slots = hub.machines.filter(func(m): return m.get_meta("station")=="slots").front()
	hub.open(vault)
	hub.menu._briefing()
	await _frames(30)
	await _shot("corporate_brief")
	await _frames(20)
	hub.menu.briefing.begin.pressed.emit()
	await _frames(12)
	assert(hub.encounter=="corporate")
	await _shot("corporate_ring")
	await _frames(18)
	canvas.player.global_position += Vector2(420,0)
	await _frames(6)
	hub.open(slots)
	await _frames(15)
	for i in 1000:
		seed(i)
		if randf()<.03:
			seed(i)
			break
	hub.menu._spin()
	var reward = hub.get_child(-1)
	assert(reward.title=="JACKPOT")
	await _frames(49)
	await _shot("jackpot_reels")
	await _frames(31)
	await _shot("jackpot_reward")
	await _frames(20)
	reward.choose(0)
	# Let the claim sound finish before the audio driver shuts down.
	await _frames(31)
	workshop._toggle_play()
	workshop.free()
	await _frames(6)
	quit()
