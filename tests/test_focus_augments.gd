extends SceneTree
## Fixed targets isolate coverage and damage from bot targeting and weapon fire.
const CB = preload("res://scripts/map/cell_builder.gd")
class Dummy extends Node2D:
	var dead := false
	var height := 0.
	var damage := 0.
	var hits := 0
	func hit(amount, _point, _dir, _info):
		damage += amount
		hits += 1

var failures := 0
var world := Node2D.new()

func _initialize():
	call_deferred("_run")

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failures += 1

func frames(n: int):
	for i in n:
		await physics_frame

func _run():
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	run.augments = ["blink","kinetic_slam","ricochet_array"]
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	await frames(3)
	var ab = p.abilities
	var targets := []
	for i in 5:
		var dummy := Dummy.new()
		dummy.position = Vector2(330,0)+Vector2.RIGHT.rotated(i*TAU/5)*75
		world.add_child(dummy)
		dummy.add_to_group("npc")
		targets.append(dummy)
		if i in [0,4]:
			ab.refresh()
			ab.use(2)
			await frames(375)
			var total := 0.
			for target in targets:
				total += target.damage
				check(target.hits <= 6, "Orb hit the same target twice")
				target.damage = 0.
				target.hits = 0
			print("Ricochet targets ",i+1," damage ",total)
			check(is_equal_approx(total,108.0 if i == 0 else 329.484375),"Homing damage")
	p.aim_override = Vector2(330,-80)
	ab.use(1)
	await frames(40)
	check(p.position.distance_to(Vector2(330,0)) < 2 and not p._vaulting,"Slam landing")
	check(p.invulnerable > 0.1 and p.invulnerable <= 0.35,"Slam landing protection")
	await frames(16)
	check(p.invulnerable == 0,"Slam protection expired")
	for target in targets:
		check(target.hits == 1 and is_equal_approx(target.damage,50.),"Slam area damage")
		target.free()
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(500,200)
	wall.add_child(shape)
	wall.position = p.position + Vector2(285,0)
	world.add_child(wall)
	await frames(2)
	p.aim_override = p.position + Vector2(350,-80)
	ab.use(0)
	check(ab.charges[0] == 1 and ab.cd_left[0] == 0,"Blocked Blink spent charge")
	wall.free()
	var cell := CB.CellDB.get_cell("street/0001").duplicate(true)
	cell.props = [["rise:kiosk4",3,3,1,0]]
	world.add_child(CB.build(cell))
	var origin := CB.tile_pos(3,3)
	p.position = origin
	for surface in get_nodes_in_group("walkable"):
		if surface.height_at(origin) == 216:
			p.on_piece = surface
			break
	p._update_height()
	await frames(3)
	check(p.height == 216,"Raised test setup")
	p.aim_override = origin + Vector2(80,-80-p.height)
	ab.use(0)
	check(p.height == 216 and p.position.distance_to(origin+Vector2(80,0)) < 1 and ab.charges[0] == 0,"Blink across raised deck")
	print("Focus augment failures ",failures)
	quit(int(failures>0))

