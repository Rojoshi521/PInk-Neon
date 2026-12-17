extends SceneTree
## Start the alternate round-ten fight, then take the normal post-chest
## path through the arena teardown and neural augment menu.
var preview := "--preview" in OS.get_cmdline_user_args()
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.augments = ["bullet_storm"]
	run.loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	var level = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = level.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0.
	d.event_chance = 0.
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(level)
	current_scene = level
	while d.phase!=d.Phase.FIGHT:
		await physics_frame
	var player = d._player()
	player.invulnerable = 999.
	for enemy in d.alive:
		enemy.queue_free()
	d.alive.clear()
	run.round_num = 10
	run.prestige = "deadeye"
	await d._enter_arena("pinch")
	var boss = d.alive.front()
	check(boss.display_name=="Pinch","Expected Pinch")
	var original_hp: float = player.max_health
	var hud = level.get_node("HUD/PlayerHealth")
	for hp in [202.5,317.5]:
		player.max_health = hp
		player.health = hp
		var expected := "HEALTH  203 / 203" if hp==202.5 else "HEALTH  318 / 318"
		check(hud._health_label()==expected,"Fractional HP "+hud._health_label())
		print(hud._health_label())
		if preview:
			d._banner_t = 0.
			await capture("health_"+str(int(hp)))
	player.health = .5
	check(hud._health_label()=="HEALTH  1 / 318","Living player shown as zero")
	player.max_health = original_hp
	player.health = original_hp
	boss.hit(999999.,boss.position,Vector2.ZERO,{"player":true})
	check(d.phase==d.Phase.CHEST,"Pinch defeat failed")
	# Chip choice already resolved. Exercise the actual augment offer.
	d.phase = d.Phase.PICKING
	d._on_chips_picked([],0)
	for i in 240:
		await process_frame
		if is_instance_valid(d.picker) and d.picker.get_script()==d.OfferPicker:
			break
	if is_instance_valid(d.picker) and d.picker.get_script()==d.OfferPicker:
		print("After Pinch: ",d.picker.title)
		check(d.picker.title=="PINCH   /   NEURAL AUGMENT","Wrong boss on augment offer")
		if preview:
			await capture("pinch_reward")
	else:
		check(false,"Missing augment offer")
	paused = false
	level.queue_free()
	await process_frame
	await process_frame
	print("Reward UI failures ",failed)
	quit(int(failed>0))


func capture(id: String):
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+id+".png")
