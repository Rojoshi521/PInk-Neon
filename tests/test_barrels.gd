extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/test_barrels.gd
const CB = preload("res://scripts/map/cell_builder.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const Burst = CB.Barrel.Burst
var failures := 0
var world := Node2D.new()


class Target extends Node2D:
	var dead := false
	var height := 0.
	var health := 1000.
	var weak_timer := 0.
	var armor_break_timer := 0.
	var frozen_time := 0.
	var stasis_timer := 0.
	var push := Vector2.ZERO
	var credit := false

	func hit(amount, _point, _dir, info):
		health -= amount
		credit = info.player

	func stagger(_seconds, impulse):
		push = impulse


func _initialize():
	call_deferred("_run")


func check(ok: bool, msg: String):
	if not ok:
		failures += 1
		push_error(msg)


func barrel(key: String, at: Vector2, level := 0):
	var cell := CB.CellDB.get_cell("street/0000").duplicate(true)
	cell.base_level = level
	cell.props = [[key,3,3,0,false]] if key=="Barrel" else [[key,3,3,86.,Vector2(.28,.28),Vector2(.5,.86)]]
	var stage := CB.build(cell)
	stage.position = at-CB.tile_pos(3,3)
	world.add_child(stage)
	for node in stage.get_children():
		if node is CB.Barrel:
			return node
	return null


func target(pos: Vector2, height := 0.) -> Target:
	var t := Target.new()
	t.position = pos
	t.height = height
	t.add_to_group("npc")
	world.add_child(t)
	return t


func _run():
	root.add_child(world)
	var seen := {}
	var pairs := 0
	var source := CB.CellDB.get_cell("street/0000")
	var original: Array = source.props.duplicate(true)
	for i in 240:
		var piece := Builder.from_cell(source)
		piece.seed = i
		var layout := Builder.resolve_cell(piece,source.id)
		check(layout.props == Builder.resolve_cell(piece,source.id).props,"Preview mismatch")
		var count := 0
		for pr in layout.props:
			var name: String = pr[0].trim_prefix("city:")
			if name in CB.City.BARRELS:
				seen[name] = true
				count += 1
				check(not Builder.in_lane(Vector2i(roundi(pr[1]),roundi(pr[2]))),"Blocked lane")
		pairs += int(count==2)
	check(seen.size()==6 and pairs>0 and source.props==original,"Barrel distribution or library mutation")
	for i in CB.City.BARRELS.size():
		var key: String = CB.City.BARRELS[i]
		var pos := Vector2(1300*i,0)
		var drum = barrel("city:"+key,pos)
		var close := target(pos+Vector2.RIGHT*85)
		var above := target(pos,54.)
		var outside := target(pos+Vector2.DOWN*190)
		drum.hit(9.,pos,Vector2.RIGHT,{"player":true})
		check(drum.durability>0 and drum.kind==key,key+" first hit")
		drum.hit(9.,pos,Vector2.RIGHT,{"player":true})
		drum.hit(100.,pos,Vector2.RIGHT,{})
		await process_frame
		await process_frame
		check(not is_instance_valid(drum),key+" removed")
		check(close.health==1000.-Burst.TYPES[key].damage and close.credit,key+" single blast")
		check(above.health==1000 and outside.health==1000,key+" height or radius")
		match key:
			"drum": check(close.push.x>0,"Concussion")
			"chemical": check(close.weak_timer==6 and close.armor_break_timer==6,"Corrosion")
			"fuel": check(close.health==890,"Fuel damage")
			"frost": check(close.frozen_time==2,"Freeze")
			"fire","toxic":
				var hp := close.health
				await create_timer(.58).timeout
				check(close.health==hp-Burst.TYPES[key].tick,key+" damage tick")
				check((close.stasis_timer>0)==(key=="toxic"),"Gas slow")
				close.position.y += 500
				await create_timer(.55).timeout
				check(close.health==hp-Burst.TYPES[key].tick,key+" leaving the field")

	var at := Vector2(0,1300)
	var first = barrel("Barrel",at)
	var second = barrel("city:fuel",at+Vector2(160,0))
	var third = barrel("city:fire",at+Vector2(465,0))
	var high = barrel("city:drum",at+Vector2(300,0),1)
	var b = load("res://scripts/effects/bullet.gd").new()
	b.position = at-Vector2(210,100)
	b.height = 100
	b.damage = 22
	b.info = {"player":true,"kind":"bullet"}
	world.add_child(b)
	await create_timer(.6).timeout
	check(not is_instance_valid(first) and not is_instance_valid(second) and not is_instance_valid(third),"Bullet and chain")
	check(is_instance_valid(high) and high.durability==18.,"Chain crossed floors")
	var grenade = load("res://scripts/effects/grenade.gd").new()
	grenade.to = high.global_position
	grenade.to_height = 54.
	grenade.fuse = .01
	grenade.flight_time = .01
	grenade.fire_time = 0
	world.add_child(grenade)
	await create_timer(.25).timeout
	check(not is_instance_valid(high),"Grenade on elevated street")
	# Use a separate block so the elevated district doesn't cover the ground blast.
	at.x += 2500
	var next = barrel("city:frost",at)
	Explosion.blast(world,at,100.,0.,Color.WHITE)
	await process_frame
	check(next.durability==18.,"Visual flash damaged cover")
	Explosion.blast(world,at,100.,30.,Color.WHITE,{"player":true})
	await create_timer(.2).timeout
	check(not is_instance_valid(next),"Explosive attack")
	world.free()
	await live_street()
	print("Barrels ",seen.size(),", paired streets ",pairs,", failures ",failures)
	quit(int(failures>0))


func live_street():
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.rival_chance = 0
	d.event_chance = 0
	root.add_child(scene)
	current_scene = scene
	d._player().invulnerable = 9999.
	for frame in 1000:
		await physics_frame
		if d.phase == d.Phase.FIGHT:
			break
	check(d.phase==d.Phase.FIGHT and not d.alive.is_empty(),"Live wave")
	var piece := Builder.from_cell(CB.CellDB.get_cell("street/0000"))
	for i in 240:
		piece.seed = i
		var plan := Builder.resolve_cell(piece,"street/0000")
		if plan.props.any(func(pr): return pr[0]=="city:fire"):
			break
	d._attach(piece,Vector2i(-1,0))
	await d._rebake_nav()
	var drum = d.last_piece.find_child("Fire*",true,false)
	check(drum is CB.Barrel,"Live street fire barrel")
	if drum is CB.Barrel and not d.alive.is_empty():
		var pos: Vector2 = drum.global_position
		var tile: Dictionary = d.terrain.put(d.terrain.key_at(pos),"oil",0.)
		var npc = d.alive[0]
		npc.global_position = pos+Vector2.RIGHT*95
		npc.height = 0.
		npc.set_physics_process(false)
		var hp: float = npc.health
		var nav_map: RID = d.get_world_2d().navigation_map
		var before := NavigationServer2D.map_get_iteration_id(nav_map)
		drum.hit(40.,pos,Vector2.RIGHT,{"player":true})
		for frame in 60:
			await physics_frame
			if NavigationServer2D.map_get_iteration_id(nav_map)>before:
				break
		check(not is_instance_valid(drum),"Cover removal")
		check(tile.burn>0,"Oil ignition")
		check(not is_instance_valid(npc) or npc.health<hp,"Live enemy damaged")
		check(NavigationServer2D.map_get_iteration_id(nav_map)>before,"Navigation refresh")
	scene.queue_free()
	await process_frame
	await process_frame
