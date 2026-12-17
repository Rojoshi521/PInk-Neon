extends SceneTree
var world := Node2D.new()
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func spawn(at: Vector2):
	var n = load("res://scenes/characters/billionaire.tscn").instantiate()
	n.position = at
	world.add_child(n)
	n.set_physics_process(false)
	n.nameplate.visible = false
	return n


func _run():
	var run = root.get_node("Run")
	run.loadout_done = true
	run.augments = ["spectral_pulse","blink","hardlight_dome","rupture"]
	run.equipment = "thruster_pack"
	root.add_child(world)
	current_scene = world
	var n = spawn(Vector2(140,330))
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.position = Vector2(465,330)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	var hud = load("res://scripts/player_hud.gd").new()
	world.add_child(hud)
	n.player = p
	await physics_frame
	n._set_state(n.State.CHASE)
	n.respawn_time = 0
	n.keep_distance = 400
	var cells = load("res://scripts/run/cell_director.gd").new()
	var alley = load("res://scripts/run/round_director.gd").new()
	var hub = load("res://scripts/run/station_hub.gd").new()
	hub.economy = true
	hub.player = p
	cells.stations = hub
	# These two lightweight directors never enter the tree or run _ready.
	cells.life.director = cells
	for child in [cells.life,cells.terrain,cells.routes,cells.unlocks,cells.music,cells.events,cells.secrets,cells.districts]:
		cells.add_child(child)
	alley.add_child(alley.music)
	alley.add_child(alley.unlocks)
	for unlocks in [cells.unlocks,alley.unlocks]:
		unlocks.add_child(unlocks.card)
		unlocks.add_child(unlocks.action)
	cells.terrain.add_child(cells.terrain.overlay)
	cells.events.add_child(cells.events.ground)
	var routes = cells.routes
	for child in [routes.screen,routes.zip_line,routes.transit]:
		routes.add_child(child)
	routes.zip_line.add_child(routes.zip_line.sling)
	routes.zip_line.sling.add_child(routes.zip_line.trolley)
	routes.transit.add_child(routes.transit.car)
	var tracker := Tracker.new()
	tracker.directors = [cells,alley]
	world.add_child(tracker)
	tracker.add_to_group("run_director")
	for d in tracker.directors:
		d.alive.append(n)
	n.set_physics_process(true)
	var fired := false
	for i in 245:
		await physics_frame
		for b in get_nodes_in_group("enemy_bullet"):
			if b.info.attacker == n and b.damage == 20:
				fired = true
	check(fired,"Gold pistol")
	check(cells.alive.size() == 2 and cells.alive == alley.alive,"Both rosters include the summon")
	n.set_physics_process(false)
	if cells.alive.size() == 2:
		var guard = cells.alive[1]
		check(guard.display_name == "Henchman" and guard.respawn_time == 0 and guard.player == p,"Active henchman")
		n._use_ability(1)
		n._chase(1.1)
		n._chase(.8)
		check(cells.alive.size() == 2,"Single summon")
		n.hit(999,n.position,Vector2.LEFT)
		check(cells.alive == [guard] and not guard.dead,"Henchman survives caller")
		var pickup = load("res://scripts/run/scrap_pickup.gd")
		var found := false
		for child in world.get_children():
			if child.get_script() == pickup:
				found = true
				check(child.value == 20,"Economy bonus")
				var before: int = run.scrap
				p.position = child.position
				child._process(.01)
				check(run.scrap == before+20,"Collected scrap")
		check(found,"Dropped scrap")
		guard.hit(999,guard.position,Vector2.LEFT)
		check(cells.alive.is_empty(),"No stranded objectives")
		pickup.drop_for(n,p,false)
		check(world.get_child(-1).value == 15,"Guaranteed bonus")
	var interrupted = spawn(Vector2(700,300))
	interrupted.player = p
	interrupted.respawn_time = 0
	interrupted._use_ability(1)
	interrupted._chase(.01)
	check(interrupted._move == "call","Started calling")
	interrupted.hit(999,interrupted.position,Vector2.RIGHT)
	check(interrupted._move == "" and not interrupted._called,"Death cancels call")
	hub.free()
	cells.free()
	alley.free()
	print("Billionaire checks finished with %d failures" % failed)
	quit(1 if failed else 0)


class Tracker extends Node:
	var directors: Array

	func register_reinforcement(caller: Node, guard: Node):
		for d in directors:
			d.register_reinforcement(caller,guard)

	func on_enemy_down(npc: Node):
		directors[0].on_enemy_down(npc)
