extends SceneTree
const CB = preload("res://scripts/map/cell_builder.gd")
const Cone = preload("res://scripts/aim_cone.gd")
var failures := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _run():
	var run = root.get_node("Run")
	run.loadout_done = true
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	p.facing = "e"
	p.weapon_index = p.weapon_slots.find("rifle")
	p.current_spread = 16.
	p.update_animation(0.)
	var cone = p.get_node("AimCone")
	var muzzle: Vector2 = p.muzzle_position()
	p.aim_override = muzzle + Vector2(1000,0)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(40,300)
	wall.add_child(shape)
	world.add_child(wall)
	var origin := Vector2(muzzle.x,0)
	wall.position = origin+Vector2(320,120)
	await physics_frame
	var profile := Cone.sector(p)
	var rays: PackedVector2Array = cone.trace(profile)
	check(is_equal_approx(rays[0].y,profile.tail),"Open side lost range")
	check(is_equal_approx(rays[-1].y*cos(rays[-1].x),300.),"Blocked edge leaked")
	var center := false
	for ray in rays:
		if absf(ray.x)<.00001 and is_equal_approx(ray.y,300.): center = true
	check(center,"Centre did not stop at the near face")
	# Follow the actual shot down from a platform, testing its projected impact.
	p.height = 108.
	p.update_animation(0.)
	p.aim_override = p.muzzle_position()+Vector2(1000,108)
	profile = Cone.sector(p)
	var path: Dictionary = profile.path
	p._spawn_bullet(path.direction,p.weapon_stats.rifle,1.,profile.origin,-p.muzzle_position().y,path.rate)
	var shot = world.get_child(-1)
	shot.set_physics_process(false)
	shot._physics_process(.25)
	check(shot.global_position.distance_to(profile.origin+(path.direction-Vector2.DOWN*path.rate)*300.)<.1,"Impact disagrees with preview")
	wall.collision_layer = 16
	await physics_frame
	for ray in cone.trace(profile):
		check(is_equal_approx(ray.y,profile.tail),"Walkable ground support blocked fire")
	wall.collision_layer = 1
	wall.position = origin
	await physics_frame
	for ray in cone.trace(profile):
		check(ray.y<.01,"Muzzle inside solid")
	wall.queue_free()
	var found := {}
	for cell in CB.CellDB.all_cells():
		for pr in cell.props:
			if pr[0] in ["kit:capacitor","kit:transit","kit:capsule","kit:chill","kit:solar","kit:bass"]:
				found[pr[0]]=true
	check(found.size()==6,"Missing generated terrain")
	check(CB.TILE_W==154 and CB.TILE_H==77,"Cell dimensions")
	print("Cone and street kit failures ",failures)
	quit(int(failures>0))
