extends SceneTree
const Explosion = preload("res://scripts/effects/explosion.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
var preview := "--preview" in OS.get_cmdline_user_args()
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		push_error(note)
		failed += 1


func capture(label: String):
	if preview:
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/"+label+".png")


func _run():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	d.event_chance = 0
	d.rival_chance = 0
	d.secret_chance = 0
	d.district_chance = 0
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var p = d._player()
	p.invulnerable = 999
	for enemy in d.alive:
		enemy.set_physics_process(false)
	var life = d.life
	var origin = life.blocks[Vector2i.ZERO]
	var start: Vector2 = p.global_position
	var saved = p.on_piece
	var nav_state: int = d.rng.state
	var count := get_nodes_in_group("npc").size()
	life.clock = .74
	origin.phase = .2
	life._process(.045)
	check(origin.watching and not origin.glass_broken and not origin.sign_broken,"Spectators or intact fixtures missing")
	check(count==get_nodes_in_group("npc").size() and nav_state==d.rng.state,"Cosmetic actors changed combat")
	if preview:
		scene.get_node("HUD").hide()
		d._banner_t = 0
		var camera = p.get_node("Camera2D")
		camera.set_process(false)
		camera.zoom = Vector2.ONE*.68
		camera.offset = Vector2(0,352)-camera.global_position
		camera.reset_smoothing()
	await capture("city_life")
	var point: Vector2 = origin.shop.global_position
	life.shot(point+Vector2.UP*80,point+Vector2.DOWN*90,370.)
	check(not origin.glass_broken,"Shot from a different floor hit window")
	life.shot(point+Vector2.UP*80,point+Vector2.DOWN*90,88.)
	check(origin.glass_broken and not origin.sign_broken,"Isolated broken shop glass")
	Explosion.blast(scene,origin.signboard.global_position,100.,30.,Color.RED)
	for i in 3:
		await process_frame
	check(origin.sign_broken and origin.marks.size()==1,"Blast did not destroy advertising or leave scorch")
	var oil := Vector2i(2,4)
	d.terrain.put(oil,"oil",0.)
	d.terrain.ignite(oil)
	check(origin.marks.size()==2,"Burnt oil mark")
	for lamp in origin.lamps:
		if not lamp.is_broken():
			lamp.hit(800.,lamp.global_position,Vector2.RIGHT)
			break
	check(origin.marks.size()>=3,"Lamp debris")
	var roof := Builder.CellBuilder.tile_pos(3,2.5)
	life.blast(roof,95.)
	check(origin.marks.back().height>0 and origin.marks.back().canvas!=origin.stains,"Deck scorch rendered below platform")
	var part := Builder.from_cell(Builder.CellDB.get_cell("street/district3_3333"))
	part.station = "microchips"
	d._attach(part,Vector2i.RIGHT)
	var destination = life.blocks[Vector2i.RIGHT]
	check(destination.machines.size()==1,"Live vending animation missing")
	check(origin.portals[1]==(destination.lift!=origin.lift),"Tunnel spans mismatch")
	for i in 6:
		var side := Builder.from_cell(Builder.CellDB.get_cell("street/0000"))
		d._attach(side,Vector2i(-i-1,0),i==5)
		life.blocks[Vector2i(-i-1,0)].animate(i,p,true)
	check(not origin.portals[0],"Continuous track has an extra portal")
	d._relocate(destination.global_position+Builder.CellBuilder.tile_pos(3,3))
	life._process(.05)
	check(not origin.watching,"Distant spectators still active")
	d._relocate(start,saved)
	for enemy in d.alive.duplicate():
		d.on_enemy_down(enemy)
		enemy.queue_free()
	d.chest.queue_free()
	d.chest = null
	await d._enter_arena("rampage")
	var boss = d.alive.front()
	boss.hit(999999,boss.position,Vector2.ZERO,{"player":true})
	await d._leave_arena()
	check(life.blocks[Vector2i.ZERO]==origin and origin.tags==["RAMPAGE"],"Boss graffiti not present on return")
	check(origin.glass_broken and origin.sign_broken and origin.marks.size()>=3,"Revisit reset the damage")
	check(not destination.glass_broken and not destination.sign_broken,"Damage leaked between blocks")
	if preview:
		d._banner_t = 0
		for i in 45:
			await process_frame
		await capture("city_aftermath")
	for i in 100:
		origin.scorch(Vector2(i*65,0),42.,0.)
	check(origin.marks.size()==origin.LIMIT,"Unbounded decal growth")
	d._scenes.clear()
	scene.queue_free()
	for i in 6:
		await process_frame
	check(not is_instance_valid(origin) and not get_first_node_in_group("city_life"),"Aftermath survived end of run")
	print("City life checks finished with ",failed," failures")
	quit(1 if failed else 0)
