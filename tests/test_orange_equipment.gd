extends SceneTree
## Exercise real Q input, movement, collisions and elevated destinations at 60 Hz.
const CB = preload("res://scripts/map/cell_builder.gd")
const DB = preload("res://scripts/map/cell_db.gd")
const Gear = preload("res://scripts/run/equipment_db.gd")
var failed := 0
var p
var world := Node2D.new()
var origin := CB.tile_pos(3, 3)


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note + " at " + str(p.position - origin))


func frames(count: int):
	for i in count:
		await physics_frame


func press_q():
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Q
		key.keycode = KEY_Q
		key.pressed = down
		root.push_input(key)
	await frames(2)


func equip(id: String):
	root.get_node("Run").equipment = id
	p.abilities.refresh()


func build(props: Array) -> Node2D:
	var cell := DB.get_cell("street/0001").duplicate(true)
	cell.props = props
	var node := CB.build(cell)
	world.add_child(node)
	return node


func _run():
	root.add_child(world)
	current_scene = world
	root.get_node("Run").loadout_done = true
	var kit := build([["kit:vent",3,3,1,1], ["kit:power",4.5,1.5,1,0]])
	p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.position = origin - Vector2(240,0)
	await frames(4)
	check(Gear.EQUIPMENT.size() == 18, "Wrong gear pool")
	equip("thruster_pack")
	check(p.abilities.length(4) == 22.0, "Thruster Pack cooldown")
	Input.action_press("move_right")
	await frames(26)
	var base: float = p.velocity.x
	await frames(90)
	check(p.position.x < 0 and p.get_slide_collision_count() > 0, "Vent must block walking")
	p.abilities.disrupt_augments(2.)
	await press_q()
	check(p.abilities.blackout_time > 0 and p.thrust_time > 0, "Blackout should allow equipment")
	check(p.thrust_time > 4.9 and p.abilities.charges[4] == 0, "Q did not start five-second flight")
	await frames(22)
	check(is_equal_approx(p.velocity.x, base * 1.5), "Expected 50% speed boost")
	# Check the actual fixture. Its current isometric footprint stops the
	# rider farther from the vent than older street art did.
	await frames(110)
	var contact = p.get_last_slide_collision()
	check(p.position.x > 90 and contact!=null and contact.get_collider().get_meta("street_kit","")=="kit:power", "Must cross vent and stop at tall wall")
	Input.action_release("move_right")
	await frames(146)
	check(p.abilities.blackout_time == 0, "Blackout should expire")
	check(p.thrust_time > 0, "Pack expired early")
	p.velocity = Vector2.ZERO
	p.position = origin
	await frames(26)
	check(p.thrust_time == 0 and p._vault_lift == 0 and p.position.x > 90, "Unsafe landing inside cover")
	Input.action_press("move_left")
	await frames(110)
	Input.action_release("move_left")
	check(p.position.x > 0 and p.get_slide_collision_count() > 0, "Cover still passable after flight")
	print("Thruster Pack baseline ", base, " boosted ", base * 1.5)
	kit.queue_free()
	await frames(3)
	for kind in ["kit:rail", "kit:divider"]:
		for turn in [0, 1]:
			kit = build([[kind,3,3,1,turn]])
			p.velocity = Vector2.ZERO
			p.position = origin - Vector2(165,0)
			await frames(3)
			equip("thruster_pack")
			await press_q()
			Input.action_press("move_right")
			await frames(100)
			Input.action_release("move_right")
			check(p.position.x > 145 and absf(p.position.y - origin.y) < 1, "Flight hit " + kind)
			p.thrust_time = 0.01
			await frames(3)
			kit.queue_free()
			await frames(2)
	for tier in range(1, 5):
		var deck := build([["rise:kiosk%d" % tier,3,3,1,0]])
		p.position = origin - Vector2(324,0)
		p.velocity = Vector2.ZERO
		p.aim_override = origin - Vector2(0,80)
		await frames(3)
		equip("kinetic_launchpad")
		await press_q()
		var pad = get_first_node_in_group("zone_device")
		check(is_instance_valid(pad) and not p._vaulting, "Pad placement")
		p.aim_override = origin - Vector2(0,54 * tier)
		Input.action_press("move_right")
		await frames(18)
		Input.action_release("move_right")
		check(p._vaulting, "Pad did not launch")
		await frames(42)
		check(p.position.distance_to(origin) < 1 and p.height == tier * 54, "Pad missed L%d" % tier)
		pad.queue_free()
		equip("extraction_beacon")
		await press_q()
		check(p.abilities._beacon.mount_height == tier * 54, "Beacon placement")
		p.position = origin - Vector2(324,0)
		p.on_piece = null
		await frames(5)
		await press_q()
		check(p.position.distance_to(origin) < 1 and p.height == tier * 54, "Recall missed L%d" % tier)
		check(p.abilities._beacon == null and p.abilities.cd_left[4] > 29, "Recall cooldown")
		p.on_piece = null
		deck.queue_free()
		await frames(3)
	equip("extraction_beacon")
	await press_q()
	await frames(910)
	check(not is_instance_valid(p.abilities._beacon) and p.abilities.cd_left[4] > 29, "Expired beacon cooldown")
	print("Orange equipment checks finished with ", failed, " failures")
	quit(1 if failed else 0)
