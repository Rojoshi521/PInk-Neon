extends SceneTree
const DB = preload("res://scripts/map/cell_db.gd")
const PB = preload("res://scripts/map/piece_builder.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
var failures := 0
var d
var p
var r


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error(note)


func idle():
	for frame in 210:
		await physics_frame
		if not p._vaulting:
			return
	check(false,"Traversal timeout")


func zip_check(preview: bool):
	var cables: Array = r.links.filter(func(item): return item.kind=="Zip line")
	check(not cables.is_empty(),"Expected a rooftop cable")
	if cables.is_empty(): return
	var rig = r.zip_line
	var docks := {}
	var line: Dictionary = cables[0]
	for item in cables:
		docks[r.point(item.a)] = true
		docks[r.point(item.b)] = true
		if item.a.pos.distance_to(item.b.pos)>line.a.pos.distance_to(line.b.pos):
			line = item
	check(docks.size()==rig.docks.size(),"Shared roof has duplicate masts")
	for pos in docks:
		check(rig.docks.has(pos) and rig.docks[pos].texture==rig.ANCHOR,"Missing mast sprite")
	var a: Vector2 = r.point(line.a)
	var b: Vector2 = r.point(line.b)
	for reverse in [false,true]:
		var start: Dictionary = line.b if reverse else line.a
		var goal: Dictionary = line.a if reverse else line.b
		d._relocate(start.pos,start.deck)
		if not preview and reverse: p.global_position.x += r.MAX_USE-2
		r.scan(p)
		r.selected = r.choices.find_custom(func(item): return item.kind=="Zip line" and item.b==goal)
		check(r.selected>=0,"Missing zip line direction")
		if r.selected<0: return
		if preview:
			for i in 25: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/zip_dock_%d.png"%int(reverse))
		check(r.use(r.choices[r.selected]),"Zip line refused")
		var sampled := false
		for i in 210:
			await process_frame
			if not p._vaulting: break
			if rig.progress<.42 or sampled: continue
			sampled = true
			rig._process(0.)
			var t: float = 1.-rig.progress if reverse else rig.progress
			check(rig.trolley.visible and rig.trolley.texture==rig.CAR,"Missing trolley sprite")
			check(rig.trolley.global_position.distance_to(rig.on_wire(a,b,t))<.1,"Trolley left cable")
			check(absf(p.global_position.x-rig.trolley.global_position.x)<.1,"Detached rider")
			check(rig.rotation_phase>0.,"Rollers stalled")
			if preview:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/results/zip_ride_%d.png"%int(reverse))
		check(sampled,"Ride skipped")
		rig._process(0.)
		check(not rig.trolley.visible and rig.arrival>0.,"Docking did not finish")
		check(p.global_position.distance_to(goal.pos)<5 and p.on_piece==goal.deck and p.collision_mask!=0,"Zip landing")


func capture_grind(name: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/grind_"+name+".png")


func grind_check(preview: bool):
	var rails: Array = r.links.filter(func(item): return item.kind=="Grind")
	check(not rails.is_empty(),"Missing rooftop rail")
	if rails.is_empty(): return
	var line: Dictionary = rails[0]
	for other in rails:
		if other.a.pos.distance_to(other.b.pos)>line.a.pos.distance_to(line.b.pos):
			line = other
	for reverse in [false,true]:
		var start: Dictionary = line.b if reverse else line.a
		var goal: Dictionary = line.a if reverse else line.b
		d._relocate(start.pos,start.deck)
		if not preview: p.global_position.x += 60.
		r.scan(p)
		var index: int = r.choices.find_custom(func(item): return item.kind=="Grind" and item.b==goal)
		check(index>=0,"Missing grind choice")
		if index<0: return
		if preview:
			for i in 19: await process_frame
			await capture_grind("stop_%d"%int(reverse))
		r.selected = index
		if preview:
			for i in 15: await process_frame
			await capture_grind("ready_%d"%int(reverse))
		check(r.use(r.choices[index]),"Grind refused")
		var sampled := false
		for i in 180:
			await process_frame
			if not p._vaulting: break
			if sampled or p.global_position.distance_to(start.pos)<start.pos.distance_to(goal.pos)*.49: continue
			sampled = true
			check(p.grind_skate.visible and p.motion.action=="grind","Missing skate or grind pose")
			check(p.grind_direction.dot(r.point(start).direction_to(r.point(goal)))>.99,"Reversed grind")
			var feet: Vector2 = p.global_position-Vector2(0,p.height+p._vault_lift-r.Grind.RIDE_HEIGHT)
			check(Geometry2D.get_closest_point_to_segment(feet,r.point(start),r.point(goal)).distance_to(feet)<1.,"Missed grind rail")
			if preview: await capture_grind("ride_%d"%int(reverse))
		check(sampled and not p.grind_skate.visible and p.on_piece==goal.deck,"Failed to dismount")
		check(p.global_position.distance_to(goal.pos)<5 and p.collision_mask!=0,"Grind landing")


func preview_street_grind():
	var corridor := preload("res://scripts/map/city_expansion.gd").make(d.layout,Vector2i(7,0),"Corridor",123)
	for part in corridor.extensions:
		d._attach(part,part.site,false)
	d._attach(corridor,corridor.site)
	await physics_frame
	var field = d.terrain
	var start: Vector2 = field.center(Vector2i(49,3))
	var finish: Vector2 = field.center(Vector2i(69,3))
	d._relocate(start)
	for i in 32: await process_frame
	await capture_grind("street")
	check(field.use_transport(p),"Street grind refused")
	for i in 22: await process_frame
	await capture_grind("street_ride")
	for i in 42: await process_frame
	check(p.position.distance_to(finish)<22 and not p.grind_skate.visible,"Street exit")


func transit_check(preview: bool):
	for kind in ["Jump pad","Elevator"]:
		var candidates: Array = r.links.filter(func(item): return item.kind==kind)
		check(not candidates.is_empty(),"Missing "+kind)
		if candidates.is_empty(): continue
		var line: Dictionary = candidates[0]
		for candidate in candidates:
			if r.point(candidate.a).distance_to(r.point(candidate.b))>r.point(line.a).distance_to(r.point(line.b)):
				line = candidate
		for i in (2 if line.both else 1):
			var a: Dictionary = line.a if i==0 else line.b
			var b: Dictionary = line.b if i==0 else line.a
			var name := ("jump" if kind=="Jump pad" else "elevator")+str(i)
			var rig = r.transit
			if kind=="Jump pad":
				check(rig.pads.has(r.point(a)) and not line.both,"Jump plate misplaced")
			else:
				check(rig.stops.has(r.point(a)) and rig.stops.has(r.point(b)),"Missing elevator dock")
			d._relocate(a.pos,a.deck)
			if not preview: p.position.x += 63.
			r.scan(p)
			var index: int = r.choices.find_custom(func(item): return item.kind==kind and item.b==b)
			check(index>=0,"Missing "+kind+" prompt")
			if index<0: return
			r.selected = index
			await process_frame
			await process_frame
			check(p.z_index+p.sprite.z_index>r.z_index,"Route art obscures the player")
			if preview:
				for frame in 35: await process_frame
				await shot(name+"_ready")
			check(r.use(r.choices[index]),"Refused "+kind)
			var sampled := false
			for frame in 210:
				await process_frame
				if not p._vaulting: break
				if sampled or p.position.distance_to(a.pos)<a.pos.distance_to(b.pos)*.42: continue
				sampled = true
				var feet: Vector2 = p.position+p.sprite.position
				if kind=="Elevator":
					check(rig.car.visible and feet.distance_to(rig.car.position)<1.,"Elevator detached")
				else:
					check(rig.jumping and r.point(a).lerp(r.point(b),.5).y-feet.y>140.,"Missing launch arc")
				if preview: await shot(name+"_ride")
			for frame in 3: await physics_frame
			check(sampled and not rig.car.visible and rig.landing>0.,"Missing landing effect")
			check(p.position.distance_to(b.pos)<5 and p.on_piece==b.deck and p.collision_mask!=0,kind+" exit")
			if preview:
				for frame in 16: await process_frame


func shot(name: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+name+".png")


func run_wall(link: Dictionary, reverse: bool, preview: bool, tag: String):
	var start: Dictionary = link.b if reverse else link.a
	var goal: Dictionary = link.a if reverse else link.b
	var wall = start.wall
	var gun := "" if tag=="back" else ("pistol" if tag=="left" else "rifle")
	p.weapon_index = p.weapon_slots.find(gun)
	if gun:
		p.ammo[gun] = p.mag_size(gun)
		p.fire_timer = 0.
		# Shoot into the playable area on either side of the isometric block.
		# A fixed downward aim fires directly into a front perimeter wall.
		p.aim_override = wall.to_global(Vector2(wall.span*.7,450 if wall.get_parent().rear else -450))
	d._relocate(start.pos,start.deck)
	if not preview: p.position.y += 23.
	r.scan(p)
	var index: int = r.choices.find_custom(func(option): return option.a==start and option.b==goal)
	check(index>=0,"Missing wall run entry")
	if index<0: return
	r.selected = index
	if preview:
		for frame in 24: await process_frame
		await shot("wall_"+tag+"_ready")
	check(r.use(r.choices[index]),"Wall run refused")
	var sampled := false
	var steps := 0
	var traveled := false
	if gun=="rifle": Input.action_press("fire")
	for i in 180:
		await process_frame
		if not p._vaulting: break
		if p.wall_direction==Vector2.ZERO or p.motion.action!="wall": continue
		var local: Vector2 = wall.to_local(p.global_position+p.sprite.position)
		check(absf(local.y)<1. and local.x>=-1. and local.x<=wall.span+1.,"Feet left the wall")
		steps += 1
		if gun=="pistol" and steps==1: Input.action_press("fire")
		if gun:
			if p.motion.shot>0.:
				for child in p.get_parent().get_children():
					if child.get_script()==p.Bullet and child.info.get("weapon")==gun and child._traveled>60.:
						traveled = true
		else:
			check(not p.can_shoot(),"Unarmed wall runner can shoot")
		if not sampled and absf(local.x/wall.span-.5)<.14:
			sampled = true
			if gun:
				check(p.can_shoot() and p.motion.travel.is_equal_approx(p.wall_direction),"Wall aim interrupted stride")
				var tip: Vector2 = p.muzzle_position()
				var path: Dictionary = p.shot_path(tip)
				var end_height: float = path.height+path.rate*path.distance
				check(absf(end_height+tip.y+p.height+p._vault_lift)<1.,"Wall shot stayed above floor targets")
			if preview: await shot("wall_"+tag+"_run")
	Input.action_release("fire")
	p.aim_override = null
	if gun:
		var used: int = p.mag_size(gun)-p.ammo[gun]
		check(used==1 if gun=="pistol" else used>=2,"Wall fire cadence "+tag)
		check(traveled,"Wall stopped every shot "+tag)
	check(sampled and steps>4 and p.wall_direction==Vector2.ZERO,"Missing wall-running stride")
	check(p.position.distance_to(goal.pos)<3. and p.collision_mask!=0 and p.on_piece==goal.deck,"Unsafe wall exit")
	if preview:
		for i in 14: await process_frame


func wall_check(preview: bool):
	var walls: Array = r.links.filter(func(item): return item.kind=="Wall run")
	var sides := {}
	for link in walls:
		var wall = link.a.wall
		var face = wall.get_parent()
		check(face.get_parent().borders.values().has(face),"Wall run on a prop or closed edge")
		check(wall.transform.x.is_equal_approx(face.axis),"Wall panel angle")
		if not sides.has(face.direction) or wall.span>sides[face.direction].a.wall.span:
			sides[face.direction] = link
	check(walls.any(func(link): return not link.a.wall.get_parent().rear),"No front wall runs")
	check(walls.any(func(link): return link.a.wall.get_parent().rear),"No rear wall runs")
	check(sides.size()==2,"Missing a wall orientation")
	if sides.size()!=2: return
	await run_wall(sides[1],false,preview,"right")
	await run_wall(sides[-1],true,preview,"left")
	if not preview: await run_wall(sides[1],true,false,"back")
	await d._load_arena(DB.BossCells.make("prism"))
	d.phase = d.Phase.FIGHT
	await physics_frame
	check(not r.arena_links.is_empty(),"Missing boss wall")
	if r.arena_links:
		await run_wall(r.arena_links.front(),true,preview,"boss")
	await d._leave_arena()
	await physics_frame
	check(r.arena_links.is_empty(),"Arena route survived teardown")
	if preview: return
	var old: Dictionary = sides[1]
	var block = old.a.wall.get_parent().get_parent().get_parent()
	var site: Vector2i = block.get_meta("grid")+Vector2i.UP
	d._attach(PB.from_cell(DB.get_cell("street/0000")),site)
	await physics_frame
	await physics_frame
	check(not is_instance_valid(old.a.wall) and not r.links.has(old),"Joined edge kept a wall run")


func subway_check(preview: bool):
	check(r.stations.size()>=2 and r.entrances.size()==r.stations.size(),"Missing station entrance")
	if r.stations.size()<2: return
	for stop in r.stations:
		var entry = r.entrances[stop.id]
		check(entry.global_position.is_equal_approx(r.point(stop)),"Subway misaligned with floor")
		check(entry.ENTRANCE and entry.MARQUEE,"Missing subway artwork")
		check(entry.bounds.has_point(r.point(stop)),"Station threshold outside entrance")
	var a: Dictionary = r.stations[0]
	var b: Dictionary = r.stations[1]
	b.visited = false
	for stop in [a,b]:
		var entry = r.entrances[stop.id]
		if preview:
			var offset := Vector2(220,0)
			for side in [entry.facing,-entry.facing]:
				var approach: Vector2 = stop.pos+Vector2(side*220,0)
				if r.clear(r.stop(approach,stop.deck)):
					offset = approach-stop.pos
					break
			d._relocate(stop.pos+offset,stop.deck)
			for frame in 32: await process_frame
			await shot("subway_%d_street"%stop.id)
			var action := "move_left" if offset.x>0 else "move_right"
			Input.action_press(action)
			for step in 25:
				await physics_frame
				if p.position.distance_to(stop.pos)<65.: break
			Input.action_release(action)
		if not preview or not r.close_to(p,stop):
			d._relocate(stop.pos,stop.deck)
		r.scan(p)
		if stop==a: check(a.visited and not r.arrive(a,b),"Discovery gate")
		for frame in (40 if preview else 21): await process_frame
		check(stop.visited and entry.gate>.99,"Subway gate did not open")
		check(p.z_index+p.sprite.z_index>r.z_index+entry.z_index,"Entrance hides rider")
		if preview: await shot("subway_%d_open"%stop.id)
	check(r.entrances[a.id].gate==0.,"Subway gate did not close")
	check(r.use(r.choices[r.selected]),"Open subway")
	check(paused,"Subway pause")
	if not paused: return
	if preview:
		for frame in 27: await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_ENTER
	r.travel_menu._input(key)
	check(not paused and p.position.distance_to(a.pos)<1,"Subway arrival")
	check(r.entrances[a.id].pulse>0. and r.entrances[a.id].gate==1.,"Missing arrival animation")
	if preview:
		for frame in 10: await process_frame
		await shot("subway_arrival")


func _run():
	root.get_node("Run").loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("Settings").city_volume = 0
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	d = scene.get_node("CellDirector")
	d.map_seed = 4545
	# Resolve assets synchronously before the short screenshot run exits.
	if "--preview" in OS.get_cmdline_user_args():
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	p = d._player()
	p.invulnerable = 999.
	for n in d.alive:
		n.set_physics_process(false)
	r = d.routes
	var raised: Dictionary = DB.all_cells().filter(func(c): return c.get("levels")=="2222" and not c.has("base_level"))[0]
	for i in range(1,4):
		d._attach(PB.from_cell(raised),Vector2i(i,0))
	var arcade := PB.from_cell(DB.get_cell("landmarks/0000"))
	arcade.kind = "Landmark"
	d._attach(arcade,Vector2i(4,0))
	var factory := PB.from_cell(DB.get_cell("concrete/0000"))
	d._attach(factory,Vector2i(5,0))
	var bench := Vector2.INF
	for prop in d.last_piece.find_children("*","StaticBody2D",true,false):
		if prop.get_meta("street_kit","")=="kit:bench":
			bench = prop.global_position
	check(bench.is_finite(),"Missing concrete bench")
	d._attach(PB.from_cell(DB.get_cell("street/0000")),Vector2i(6,0))
	await d._rebake_nav()
	var args := OS.get_cmdline_user_args()
	if "--zip" in args or "--grind" in args or "--transit" in args or "--wall" in args or "--subway" in args:
		d._banner_t = 0.
		scene.get_node("HUD").hide()
		d._ui.hide()
		if "--subway" in args:
			await subway_check(true)
		elif "--wall" in args:
			await wall_check(true)
		elif "--transit" in args:
			await transit_check(true)
		elif "--grind" in args:
			await grind_check(true)
			await preview_street_grind()
		else:
			await zip_check(true)
		for i in 24: await process_frame
		scene.queue_free()
		for i in 3: await process_frame
		print("Traversal preview failures ",failures)
		quit(1 if failures else 0)
		return
	if "--preview" in OS.get_cmdline_user_args():
		var roof: Dictionary = r.roofs[1]
		d._relocate(roof.pos,roof.deck)
		d._banner_t = 0.
		for frame in 14:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/skyway.png")
		scene.queue_free()
		for i in 8:
			await process_frame
		quit()
		return
	await zip_check(false)
	await grind_check(false)
	await transit_check(false)
	for route in r.links:
		if route.kind=="Grind":
			check(not r.links.any(func(l): return l.kind=="Zip line" and l.a==route.a and l.b==route.b),"Two crossings on one span")
		if route.kind=="Elevator":
			check(not r.links.any(func(l): return l.kind=="Jump pad" and l.b==route.b),"Duplicate launch to elevator roof")
	var used := {}
	for route in r.links:
		if used.has(route.kind):
			continue
		used[route.kind] = true
		d._relocate(route.a.pos,route.a.deck)
		r.scan(p)
		check(r.choices.any(func(item): return item.kind==route.kind),route.kind+" missing prompt")
		check(r.use(route),route.kind+" refused")
		await idle()
		check(p.position.distance_to(route.b.pos)<5 and p.on_piece==route.b.deck and absf(p.height-route.b.lift)<1,route.kind+" landing")
		check(p.collision_mask!=0,route.kind+" collision recovery")
	for kind in ["Grind","Zip line","Jump pad","Wall run","Elevator","Drop"]:
		check(used.has(kind),"Not generated: "+kind)
	print("Routes ",used," stations ",r.stations.size())
	await subway_check(false)
	var panels := get_nodes_in_group("shortcut_panel")
	check(not panels.is_empty(),"No weak panel")
	if panels:
		var panel = panels.back()
		var at: Vector2 = panel.global_position
		var probe := PhysicsPointQueryParameters2D.new()
		probe.position = at
		probe.collision_mask = 1
		var space = p.get_world_2d().direct_space_state
		check(not space.intersect_point(probe).is_empty(),"Panel had no collision")
		var nav_map: RID = p.get_world_2d().navigation_map
		var before := NavigationServer2D.map_get_iteration_id(nav_map)
		panel.hit(26.,at,Vector2.ZERO,{"player":true})
		for i in 12:
			await physics_frame
		check(space.intersect_point(probe).is_empty(),"Panel still blocks passage")
		check(NavigationServer2D.map_get_iteration_id(nav_map)>before,"Navigation not refreshed")
	var across := CB.tile_pos(0,1).normalized()
	d._relocate(bench-across*78)
	Input.action_press("move_left",absf(across.x))
	Input.action_press("move_down",across.y)
	for frame in 35:
		await physics_frame
		if p._vaulting:
			break
	Input.action_release("move_left")
	Input.action_release("move_down")
	check(p._vaulting,"Auto step")
	await idle()
	check((p.position-bench).dot(across)>0,"Step landing")
	d._relocate(bench-across*105)
	check(p._try_vault(across),"Manual vault")
	await idle()
	var drop = r.links.filter(func(item): return item.kind=="Drop")[0]
	d._relocate(drop.a.pos,drop.a.deck)
	var foe = d.alive.front()
	foe.position = drop.b.pos+Vector2(65,0)
	foe.height = drop.b.lift
	# A random blue lamp can absorb all of the impact before it reaches HP.
	scene.get_node("LightEffects").enabled = false
	foe.shield = 0.
	var hp: float = foe.health
	check(r.use(drop),"Drop attack launch")
	await idle()
	check(foe.health<hp,"No landing impact")
	# Surround the feet with a pocket too narrow to move one footstep.
	var pocket := CB.tile_pos(37,2)
	var safe := CB.tile_pos(36,2)
	var trap := StaticBody2D.new()
	trap.position = pocket
	scene.add_child(trap)
	for side in [-1,1]:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var wall := CollisionShape2D.new()
			wall.shape = RectangleShape2D.new()
			wall.shape.size = Vector2(6,65) if axis.x else Vector2(125,6)
			wall.position = axis*Vector2(45,25)*side
			trap.add_child(wall)
	await physics_frame
	d._relocate(pocket)
	p._dash_clear = safe
	p._dash_deck = null
	p.dash_timer = .1
	p._check_dash_exit(pocket)
	check(p.position==safe and p.dash_timer==0,"No dash recovery")
	trap.queue_free()
	var world = d._world()
	world.rescan()
	var tall: Node2D
	for block in world.get_children():
		for child in block.get_children():
			for prop in child.get_children():
				if prop is StaticBody2D and prop.has_node("Sprite") and prop.name.begins_with("Arcade"):
					tall = prop
	if tall:
		d._relocate(tall.global_position-Vector2(0,96))
		world._process(.25)
		check(tall.modulate.a<.5,"Building did not fade")
		d._relocate(safe)
		world._process(.25)
		check(tall.modulate.a==1.,"Building did not recover")
	else:
		check(false,"No tall building for fade test")
	await wall_check(false)
	print("Traversal failures ",failures)
	quit(1 if failures else 0)
