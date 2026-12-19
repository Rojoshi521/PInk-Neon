extends SceneTree
var lab
var run

func _initialize():
	go.call_deferred()

func ticks(n: int):
	for i in n: await physics_frame

func trial(i):
	paused = false
	lab.start_trial(i,"rampage")
	lab.switching = true
	change_scene_to_file("res://scenes/levels/simulation.tscn")
	await scene_changed
	for j in 500:
		if current_scene.ready_to_play: break
		await physics_frame
	await ticks(4)
	assert(current_scene.ready_to_play and not lab.assisted())

func sprint_to(route):
	var d = current_scene.director
	var rider = current_scene.player
	var actions := ["move_left","move_right","move_up","move_down"]
	Input.action_press("sprint")
	for frame in 150:
		var delta: Vector2 = route.a.pos-rider.global_position
		if d.routes.close_to(rider,route.a): break
		var v := delta.normalized()
		for key in actions: Input.action_release(key)
		Input.action_press(actions[int(v.x>0)],absf(v.x))
		Input.action_press(actions[2+int(v.y>0)],absf(v.y))
		if frame>20 and frame%12==0: Input.action_press("vault")
		else: Input.action_release("vault")
		await physics_frame
	for key in actions+["sprint","vault"]: Input.action_release(key)
	print("Approach ",route.kind," remaining ",rider.global_position.distance_to(route.a.pos))
	assert(d.routes.close_to(rider,route.a))

func strike(actor):
	actor.hit(999999.,actor.global_position,Vector2.LEFT,{"player":true,"kind":"bullet","weapon":"pistol"})

func go():
	var settings = root.get_node("Settings")
	settings.loading = true
	settings.menu_music = false
	settings.player_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	run = root.get_node("Run")
	lab = run.training
	lab.encounter("rampage")
	lab.enter("protagonist")
	lab.cfg.god = true
	for i in [3,7,5,6,1,4,2]:
		await trial(i)
		var room = current_scene
		var d = room.director
		print("TRIAL ",i," started ",d.alive.size())
		match i:
			1:
				room.elapsed = 59.98
				await ticks(4)
			2,4:
				for route in d.course.legs:
					if not d.routes.close_to(room.player,route.a):
						await sprint_to(route)
					assert(d.routes.use(route))
					for j in 220:
						await physics_frame
						if not room.player._vaulting: break
					if room.ended: break
					await ticks(2)
			3:
				for barrel in get_nodes_in_group("breakable_barrel"):
					if d.arena.is_ancestor_of(barrel) and barrel.kind=="fuel" and barrel.position.distance_to(d.CellBuilder.tile_pos(4,4))<1.:
						strike(barrel)
						break
				await ticks(90)
			5,6,7:
				for j in 12:
					for actor in d.alive.duplicate(): strike(actor)
					if room.ended: break
					await ticks(82)
		await process_frame
		print("TRIAL ",i," ",room.result," ",room.progress," remaining ",d.alive.size()," ",room.chains)
		if not room.victory: print("FAILED ",i)
	assert(lab.awards.size()==7)
	lab.stop_trial()
	assert(lab.cfg.god)
	paused = false
	current_scene.free()
	print("All seven simulation challenges passed")
	await process_frame
	quit()
