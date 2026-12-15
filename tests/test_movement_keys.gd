extends SceneTree
## Feed physical key events through the project input map and real physics loop.
const CB = preload("res://scripts/map/cell_builder.gd")
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.ctrl_pressed = code == KEY_CTRL and down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func frames(count: int):
	for i in count:
		await physics_frame


func _run():
	var run = root.get_node("Run")
	run.loadout_done = true
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	await frames(3)
	key(KEY_D,true)
	key(KEY_SPACE,true)
	await frames(3)
	check(p.state == "dash" and run.dashes == 1,"Space press should dash")
	key(KEY_SPACE,false)
	await frames(15)
	check(p.state == "walk","A tap should return to walking")
	p.dash_charges = 1
	key(KEY_SPACE,true)
	await frames(3)
	check(p.state == "dash" and run.dashes == 2,"Second press should dash")
	await frames(24)
	check(p.state == "sprint","Holding Space should continue into sprint")
	p.dash_charges = 1
	await frames(10)
	check(run.dashes == 2 and p.state == "sprint","Holding should not repeat dash")
	key(KEY_SPACE,false)
	await frames(3)
	check(p.state == "walk","Release should stop sprint")
	check(p.motion.skid==0., "Walking out of sprint should not skid")
	p.dash_charges = 0
	p.dash_charge_timer = 1.0
	key(KEY_SPACE,true)
	await frames(5)
	check(p.state == "sprint" and run.dashes == 2,"Should sprint without a dash charge")
	key(KEY_SPACE,false)
	key(KEY_D,false)
	await frames(4)
	check(p.motion.visible and p.motion.skid>0., "Releasing movement at sprint speed should brake")
	var before_turn: float = p.velocity.x
	key(KEY_A,true)
	await frames(2)
	check(p.motion.skid==0. and p.velocity.x<before_turn, "Braking must yield to input immediately")
	await frames(5)
	check(p.velocity.x<0., "Normal acceleration should reverse the rider")
	key(KEY_A,false)
	await frames(15)
	check(not p.motion.visible and p.sprite.self_modulate.a==1., "Restore the rest pose after braking")
	var cell := CB.CellDB.get_cell("street/0001").duplicate(true)
	cell.props = [["kit:rail",3,3,1,0]]
	world.add_child(CB.build(cell))
	p.position = CB.tile_pos(3,3) - Vector2(95,0)
	p.velocity = Vector2.ZERO
	p.dash_charges = 1
	await frames(3)
	key(KEY_D,true)
	key(KEY_CTRL,true)
	await frames(3)
	check(p._vaulting and run.dashes == 2,"Ctrl should vault without spending a dash")
	key(KEY_CTRL,false)
	key(KEY_D,false)
	await frames(30)
	check(not p._vaulting and p.position.x > 0,"Vault should land beyond the rail")
	print("Movement key checks finished with ",failed," failures")
	quit(1 if failed else 0)
