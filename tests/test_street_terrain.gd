extends SceneTree
const Terrain = preload("res://scripts/run/street_terrain.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const DB = preload("res://scripts/map/cell_db.gd")
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func _run():
	var sim := Terrain.new()
	var a := Vector2i.ZERO
	var b := Vector2i.RIGHT
	var c := b*2
	sim.put(a,"shock",0)
	var rider := {"global_position":Vector2.ZERO,"height":0.}
	for kind in ["water","oil","ice","steam","shock","gravity","belt","slime","heat","glass","clinic","garden","flux"]:
		sim.update_prompt(rider,sim.put(b,kind,0))
		check(sim.prompt.is_empty(),"Passive terrain caption: "+kind)
	sim.update_prompt(rider,sim.put(b,"vent",0))
	check(sim.prompt.begins_with("[F]"),"Missing launch control")
	sim.put(b,"water",0)
	sim.put(c,"water",0)
	sim.put(c+b,"water",80)
	sim.put(c*2,"water",0)
	sim.advance(3.4,{})
	sim.update_prompt(rider,sim.tiles[a])
	check(sim.prompt.contains("DANGER"),"Missing electrical warning")
	check(sim.damage(sim.tiles[a])==0,"Warning damaged an actor")
	sim.advance(.9,{})
	check(sim.damage(sim.tiles[c])>0 and sim.damage(sim.tiles[c+b])==0 and sim.damage(sim.tiles[c*2])==0,"Conduction across floors")
	sim.advance(1.,{})
	check(sim.damage(sim.tiles[c])==0,"Charge never faded")
	sim.put(a,"oil",0)
	sim.put(b,"oil",0)
	sim.put(c,"oil",0)
	sim.put(c*2,"oil",0)
	var shot = load("res://scripts/effects/bullet.gd").new()
	shot.height = 85
	sim.steer(shot,Vector2.ZERO,.016)
	sim.advance(.35,{})
	check(sim.damage(sim.tiles[b])>0 and sim.damage(sim.tiles[c])==0,"Oil should spread one tile at a time")
	sim.advance(.35,{})
	check(sim.damage(sim.tiles[c])>0 and sim.damage(sim.tiles[c*2])==0,"Oil crossed a gap")
	var hot := sim.put(a,"heat",0)
	sim.advance(1.,{a:true})
	check(hot.heat==.5 and sim.damage(hot)==0,"Immediate overheat")
	sim.advance(1.,{a:true})
	check(sim.damage(hot)>0,"Cold metal")
	sim.advance(4.,{})
	check(hot.heat==0,"Metal did not cool")
	sim.put(a,"gravity",0)
	sim.steer(shot,Vector2(0,35),.016)
	check(shot.direction.y<0,"Gravity did not bend shot")
	sim.put(a,"glass",0)
	shot.direction = Vector2.RIGHT
	sim.steer(shot,Vector2.ZERO,.016)
	var reflected: Vector2 = shot.direction
	sim.steer(shot,Vector2.ZERO,.016)
	check(reflected.y>.5 and shot.direction==reflected,"Glass bounced twice")
	shot.free()
	sim.overlay.free()
	sim.free()

	if "--preview" in OS.get_cmdline_user_args():
		var preview := Node2D.new()
		root.add_child(preview)
		var paint := Node2D.new()
		preview.add_child(paint)
		paint.draw.connect(func():
			paint.draw_rect(Rect2(0,0,1920,1080),Color("0d0f20"))
			var font := ThemeDB.fallback_font
			paint.draw_string(font,Vector2(68,83),"CITY TERRAIN",HORIZONTAL_ALIGNMENT_LEFT,900,42,Color("f4f3ff"))
			paint.draw_string(font,Vector2(1080,80),"MAP PATCH 1.0     /     FIELD GUIDE",HORIZONTAL_ALIGNMENT_RIGHT,770,24,Color("79e7df"))
			paint.draw_line(Vector2(70,115),Vector2(1850,115),Color("38395a"),2)
			var i := 0
			for kind in Terrain.LABELS.keys()+["water","oil"]:
				var pos := Vector2(240+360*(i%5),304+290*(i/5))
				var data := {"kind":kind,"axis":Vector2i.RIGHT,"charge":2. if i==13 else 0.,"burn":2. if i==14 else 0.,"heat":.75}
				Terrain.Paint.floor_tile(paint,data,pos,1.,false)
				if kind=="steam" or i>=13:
					Terrain.Paint.plume(paint,data,pos,1.)
				var label: String = Terrain.LABELS[kind].get_slice("  /",0)
				if i>=13:
					label = "LIVE WATER" if i==13 else "BURNING OIL"
				paint.draw_string(font,pos+Vector2(-166,121),label,HORIZONTAL_ALIGNMENT_CENTER,332,22,Color("e3e5fa"))
				i+=1)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/terrain_patch.png")
		quit()
		return
	var run = root.get_node("Run")
	run.loadout_done = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 4545
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var p = d._player()
	var foe = d.alive.front()
	var field: Terrain = d.terrain
	p.invulnerable = 999
	for n in d.alive:
		n.set_physics_process(false)
	var landing_tile := {}
	for tile in field.tiles.values():
		if tile.kind=="vent":
			landing_tile = tile
	check(not landing_tile.is_empty(),"No vent below the elevated platform")
	if landing_tile:
		# A guard below the canopy must not intercept a roof launch.
		foe.global_position = landing_tile.deck.global_position
		foe.on_piece = null
		foe._update_height()
		await physics_frame
		d._relocate(Terrain.center(landing_tile.key))
		check(field.use_transport(p),"Air launch rejected")
		check(landing_tile.get("activated_at")==field.clock,"Vent did not start its launch animation")
		for i in 60:
			await physics_frame
		check(p.on_piece==landing_tile.deck and p.height>0,"Vent missed the roof")
	for i in range(1,9):
		d._attach(Builder.from_cell(DB.get_cell("street/0000")),Vector2i(i,0))
	await physics_frame
	var seen := {}
	for tile in field.tiles.values():
		seen[tile.kind] = true
	for kind in Terrain.LABELS:
		check(seen.has(kind),"Not generated: "+kind)
	check(field.holes.size()>=2,"No underground route")
	if field.holes.size()>=2:
		d._relocate(Terrain.center(field.holes[0]))
		check(field.use_transport(p) and Terrain.key_at(p.global_position)!=field.holes[0],"No manhole travel")
		for key in [field.holes[0],Terrain.key_at(p.global_position)]:
			check(field.tiles[key].get("activated_at")==field.clock,"Manhole failed to open at "+str(key))
	var start := Vector2i(9,3)
	var pos := Terrain.center(start)
	d._relocate(pos)
	foe.global_position = pos
	foe.height = 0
	field.put(start,"steam",0)
	field._physics_process(.016)
	check(p.invisible and foe.steam_hidden and not foe._can_see_player(true),"Steam concealment")
	p.terrain_attack()
	foe.terrain_attack()
	field._physics_process(.016)
	check(not p.steam_hidden and not foe.steam_hidden,"Attack did not break stealth")
	field.put(start,"slime",0)
	field._physics_process(.016)
	foe.stagger(.3,Vector2(100,0))
	check(foe._knock.x>100,"Slime knockback")
	field.put(start,"ice",0)
	field._physics_process(.016)
	p.start_dash(Vector2.RIGHT)
	check(p.dash_timer>p.dash_time,"Ice dash length")
	p.dash_timer = 0
	p.velocity = Vector2.ZERO
	var drop = load("res://scripts/run/scrap_pickup.gd").new()
	drop.position = pos
	scene.add_child(drop)
	field.put(start,"belt",0)
	field._physics_process(.06)
	check(p.global_position!=pos and foe.global_position!=pos and drop.position!=pos,"Conveyor transport")
	# Use a generated lane. An artificial path through the center of a
	# Standard cell can hit the bench that occupies its middle tile.
	for tile in field.tiles.values():
		if tile.kind=="rail":
			var origin := Terrain.center(tile.ends[0])
			d._relocate(origin)
			check(field.use_transport(p),"Rail failed to engage")
			for i in 48:
				await physics_frame
			check(p.global_position.distance_to(origin)>260,"Rail did not carry player")
			break
	var corridor := preload("res://scripts/map/city_expansion.gd").make(d.layout,Vector2i(9,0),"Corridor",123)
	for part in corridor.extensions:
		d._attach(part,part.site,false)
	d._attach(corridor,corridor.site)
	await physics_frame
	var entry := Vector2i(63,3)
	var exit := entry+Vector2i(20,0)
	check(field.tiles[entry].ends==[entry,exit],"Disconnected corridor rail")
	d._relocate(Terrain.center(entry)+Vector2(0,48))
	check(field.use_transport(p),"Off-center boarding")
	for i in 10: await physics_frame
	var projection := Geometry2D.get_closest_point_to_segment(p.position,Terrain.center(entry),Terrain.center(exit))
	check(projection.distance_to(p.position)<2 and p.grind_skate.visible,"Skate missed the street rail")
	check(field.use_transport(p),"Early grind exit")
	await physics_frame
	await physics_frame
	check(not p.grind_skate.visible and field.ride==Vector2.INF and p.grind_direction==Vector2.ZERO,"Skate stayed after dismount")
	d._relocate(Terrain.center(entry))
	check(field.use_transport(p),"Failed to start corridor grind")
	for i in 128:
		await physics_frame
	check(p.global_position.distance_to(Terrain.center(exit))<22,"Missed corridor exit")
	check(not p.grind_skate.visible,"Skate stayed at corridor exit")
	print("Terrain types ",seen.size(),", failures ",failures)
	quit(1 if failures else 0)
