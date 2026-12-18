extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/test_reactions.gd
const Street = preload("res://scripts/run/street_terrain.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const A := Vector2i.ZERO
const B := Vector2i.RIGHT
var failures := 0
var checks := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	checks += 1
	if not ok:
		push_error(note)
		failures += 1


func basic():
	var s := Street.new()
	var rx = s.reactions
	for example in [["oil","fire","inferno"],["ice","fire","melt"],["water","fire","steam"],
			["slime","fire","napalm"],["slime","electric","neuro"],["heat","electric","overload"],
			["water","frost","freeze"],["slime","frost","brittle"],["heat","frost","thermal"],
			["water","chemical","contamination"],["slime","chemical","corrosion"],["heat","chemical","corrosion"],
			["garden","toxic","blight"],["garden","water","bloom"],["clinic","electric","pulse"],
			["glass","blast","shatter"],["flux","electric","redirect"]]:
		var t := s.put(A,example[0],0.)
		var chain: Dictionary = rx.begin(A,true)
		rx.react(t,example[1],chain)
		check(t.get("reaction")==example[2],str(example))
		if example[2]=="brittle":
			rx.react(t,"impact",chain)
			check(t.reaction=="shatter","Brittle fracture")
		s.advance(8.,{})
		check(t.kind==example[0] and not t.has("reaction"),"Restore "+example[2])
	s.put(A,"heat",0.)
	var ice := s.put(B,"ice",0.)
	s.advance(2.,{A:true})
	s.advance(.21,{})
	check(ice.kind=="water","Contact heat melted adjacent ice")
	s.clear_hazards()
	var w := s.put(A,"water",0.)
	s.put(B,"water",0.)
	s.put(B*2,"water",54.)
	s.put(B*3,"water",0.)
	rx.react(w,"chemical",rx.begin(A,true))
	s.advance(.25,{})
	check(s.tiles[B].reaction=="contamination" and not s.tiles[B*2].has("reaction"),"Isolated floors")
	s.conduct(A)
	check(s.tiles[B].current_chain.credit==false and s.tiles[B].chain.credit,"Ambient charge preserved chemical credit")
	s.clear_hazards()
	var c: Dictionary = rx.begin(A,true)
	for x in range(-10,11):
		for y in range(-10,11):
			s.put(Vector2i(x,y),"oil",0.)
	rx.react(s.tiles[A],"fire",c)
	for i in 30: s.advance(.35,{})
	check(c.count==rx.MAX_STEPS and not rx.queue and not rx.active and not rx.open,"Bounded cycles and cleanup")
	check(not c.seen.has(str(B*9)+"inferno"),"Maximum travel")
	s.clear_hazards()
	check(not rx.valid(c,A),"Delayed chain revoked on reset")
	s.overlay.free()
	s.free()
	return true


func city(d,run):
	var s = d.terrain
	var rx = s.reactions
	var p = d._player()
	var key: Vector2i = s.world_key(p.global_position)
	var pos: Vector2 = s.world_center(key)
	var saved: Dictionary = s.tiles
	s.tiles = {}
	s.clear_hazards()
	var hp: float = p.health
	p.health = hp*.4
	rx.react(s.put(key,"clinic",0.),"electric",rx.begin(key,true))
	check(p.health>hp*.4,"Emergency healing")
	p.health = hp
	for hue in ["blue","red","green","orange","purple","pink"]:
		s.clear_hazards()
		var floor_kind: String = {"blue":"water","green":"garden","orange":"glass"}.get(hue,"oil")
		var tile: Dictionary = s.put(key,floor_kind,0.)
		if hue=="pink": s.ignite(key)
		s.fixture_burst(pos,0.,hue,true)
		match hue:
			"red": check(tile.burn>s.clock,"Red fire")
			"blue": check(tile.kind=="ice","Blue ice")
			"green": check(tile.get("reaction")=="bloom","Green bloom")
			"orange": check(tile.get("reaction")=="shatter","Orange blast")
			"purple": check(rx.fields.size()==1 and rx.fields[0].kind=="well","Purple pull")
			"pink": check(rx.visible_chain.get("count",0)==2,"Pink echo")
	s.clear_hazards()
	var shot = load("res://scripts/effects/bullet.gd").new()
	shot.info = {"player":true}
	shot.height = 85.
	rx.leak(pos,0.,"toxic",false)
	s.steer(shot,pos,.016)
	check(not rx.fields and rx.flashes.any(func(f):return f.kind=="detonation"),"Bullet detonated toxic cloud")
	s.clear_hazards()
	var vial = load("res://scripts/effects/poison_grenade.gd").new()
	vial.to = pos
	d.get_parent().add_child(vial)
	var garden: Dictionary = s.put(key,"garden",0.)
	vial._explode()
	check(garden.get("reaction")=="blight" and not garden.chain.credit,"Enemy poison blight")
	vial.queue_free()
	s.clear_hazards()
	var oil: Dictionary = s.put(key,"oil",0.)
	s.ignite(key,true)
	rx.area(pos,0.,105.,"frost",rx.begin(key,true))
	check(oil.burn>0.,"Fire front visible before frost arrives")
	s.advance(.34,{})
	check(oil.kind=="steam" and oil.burn==0.,"Frost quenched fire")
	shot.free()
	s.clear_hazards()
	s.tiles = {}
	var start: int = run.scrap
	for credit in [false,true]:
		for size in [2,3,4,5,6,8]:
			s.clear_hazards()
			s.tiles.clear()
			for i in size: s.put(key+B*i,"oil",0.)
			var c: Dictionary = rx.begin(key,credit)
			rx.react(s.tiles[key],"fire",c)
			for i in size+2: s.advance(.35,{})
			rx.settle(true)
			if credit: start += [0,0,0,0,3,6,10][mini(size,6)]
			check(c.count==size and run.scrap==start,"Exact payout "+str([credit,size]))
			check(is_equal_approx(rx.mult(c),[1.,1.,1.1,1.25,1.4,1.6,2.][mini(6,size)]),"Damage tier "+str(size))
	s.clear_hazards()
	s.tiles = saved
	var chain: Dictionary = rx.begin(key,true)
	rx.step(chain,key,"inferno",0.)
	rx.step(chain,key+B,"napalm",0.)
	p.flow._change(3)
	var before: int = run.environment_kills
	var total: float = run.environment_damage
	for i in 2:
		var n = d._enemy_scene("h1").instantiate()
		n.position = pos
		n.respawn_time = 0.
		d.get_parent().add_child(n)
		rx.deal(n,"napalm",10000.,chain)
	check(run.environment_kills==before+2 and run.environment_damage>total and run.damage_rows.has("TERRAIN/Napalm"),"Environmental kills and damage ledger")
	check(p.flow.points==4 and chain.flow,"One Flow point for two eliminations")
	var block := Builder.from_cell(Builder.CellDB.get_cell("street/0000"))
	block.location = "Power Substation"
	block.seed = 114
	d._attach(block,Vector2i(-1,0))
	await d._rebake_nav()
	var found := false
	for tank in get_nodes_in_group("breakable_barrel"):
		if tank.kind!="transformer": continue
		found = true
		tank.hit(40.,tank.global_position,Vector2.RIGHT,{"player":true})
		await physics_frame
		await physics_frame
		check(s.tiles.values().any(func(t): return t.charge>s.clock and t.get("current_chain",{}).get("credit",false)),"Transformer hit charged the power grid")
		break
	check(found,"Missing transformer")
	for n in d.alive: n.queue_free()
	d.alive.clear()
	await process_frame
	return true


func shoot_tank(d,kind: String,target: Vector2):
	var closest = null
	for tank in get_nodes_in_group("breakable_barrel"):
		if tank.kind!=kind or not d.arena.is_ancestor_of(tank): continue
		if not closest or tank.global_position.distance_to(target)<closest.global_position.distance_to(target):
			closest = tank
	check(closest!=null,"Missing "+kind+" tank in arena")
	if closest:
		closest.hit(50.,closest.global_position,Vector2.RIGHT,{"player":true})
		await physics_frame
		await physics_frame


func arenas(d):
	var s = d.terrain
	for id in ["madame_static","rummage","pinch","prism","rampage","rgb01","sold_out","toxolotl","crescendo"]:
		await d._enter_arena(id)
		var boss = d.alive[0]
		boss.set_physics_process(false)
		boss.player = d._player()
		var rx = s.reactions
		var hp: float = boss.health
		match id:
			"madame_static":
				boss.arcade.begin("scan")
				boss.arcade.tiles = [Vector2i(2,3)]
				boss.rig.elapsed = 1.
				boss.arcade._advance(.02)
				check(boss.rig.action=="mute" and boss.health<hp,"Madame Static short circuit")
			"rummage":
				s.ignite(Vector2i(3,4),true)
				s.advance(.34,{})
				s.advance(.34,{})
				check(s.tiles[Vector2i(3,6)].get("reaction")=="napalm","Oil reached slime")
			"pinch":
				var key := Vector2i(2,3)
				await shoot_tank(d,"fire",s.world_center(key))
				for frame in 28: s.advance(.02,{})
				check(rx.fields.any(func(z): return s.world_key(z.pos)==Vector2i(2,4)),"Belt carried fire")
			"prism":
				var key := Vector2i(2,6)
				s.fixture_burst(s.world_center(key),0.,"red",true)
				check(s.tiles[key].kind=="water" and not rx.fields.is_empty(),"Prism melt")
				s.fixture_burst(s.world_center(key),0.,"purple",true)
				check(s.tiles[key].charge>s.clock,"Prism current")
			"rampage":
				var key := Vector2i(3,4)
				boss.global_position = s.world_center(key)
				boss.rig.play_action("overdrive",boss.facing)
				s.tiles[key].heat = 1.
				s._physics_process(.016)
				check(boss.rig.action=="idle" and s.tiles[key].reaction=="thermal" and boss.health<hp,"Rampage stun")
			"rgb01":
				var key := Vector2i(2,5)
				await shoot_tank(d,"fire",s.world_center(key))
				check(s.tiles[key].get("reaction")=="redirect","Fire barrel overloaded flux field")
				boss.aim = ((s.world_center(key)-boss.global_position)/boss.ISO).normalized()
				boss.rig.play_action("mortar",boss.facing)
				boss._hazards(Vector2.ZERO,5.)
				check(boss.health<hp and boss.struck.has(1),"Mortar interception")
			"sold_out":
				var key := Vector2i(6,5)
				await shoot_tank(d,"fire",s.world_center(key))
				check(s.tiles[key].kind=="water","Sold Out melt")
				rx.react(s.tiles[key],"frost",rx.begin(key,true))
				check(s.tiles[key].kind=="ice","Sold Out refreeze")
			"toxolotl":
				var key := Vector2i(4,4)
				boss.arcade.zone(key,"acid",4.)
				rx.ignite_clouds(s.world_center(key),0.,15.,rx.begin(key,true))
				check(boss.arcade.zones.is_empty(),"Acid ignition")
			"crescendo":
				boss.arcade.begin("chord")
				var key := Vector2i(1,4)
				await shoot_tank(d,"fuel",s.world_center(key))
				check(s.tiles[key].get("reaction")=="shatter","Fuel tank reached the glass")
				check(boss.arcade.active=="" and boss.arcade.vulnerability>0. and boss.health<hp,"Crescendo interruption")
		boss.queue_free()
		d.alive.clear()
		await d._leave_arena()
		check(rx.fields.is_empty() and not rx.active and not rx.queue,"Arena reset "+id)
	return true


func preview(d):
	var s = d.terrain
	var hero = d._player()
	for enemy in d.alive: enemy.set_physics_process(false)
	var start := Vector2i(1,2)
	for key in [start,Vector2i(2,2),Vector2i(2,3),Vector2i(3,3),Vector2i(4,3),Vector2i(4,2)]:
		s.put(key,"slime" if key.x==4 else "oil",0.)
	var camera = hero.get_node("Camera2D")
	camera.set_process(false)
	camera.set_physics_process(false)
	camera.global_position = s.world_center(Vector2i(3,3))-Vector2(0,84)
	camera.zoom = Vector2.ONE*.91
	camera.reset_smoothing()
	for i in 112: await physics_frame
	s.ignite(start,true)
	for i in 132: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/chain_reaction.png")


func _run():
	check(basic()==true,"Incomplete surface tests")
	root.get_node("MenuAudio").silent_simulation = true
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.event_chance = 0.
	d.rival_chance = 0.
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT: await physics_frame
	d._player().invulnerable = 9999.
	if "--preview" in OS.get_cmdline_user_args():
		await preview(d)
		scene.queue_free()
		for i in 12: await process_frame
		quit()
		return
	check((await city(d,run))==true,"Incomplete street tests")
	check((await arenas(d))==true,"Incomplete arena tests")
	scene.queue_free()
	for i in 6: await process_frame
	print("Reaction checks ",checks,", failures ",failures)
	quit(int(failures>0))
