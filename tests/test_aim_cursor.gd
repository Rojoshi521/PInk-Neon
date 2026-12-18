extends SceneTree
## Use a renderer to check the actual cursor too. Godot's headless backend
## always reports a visible mouse, so the cone checks also run independently.

var failures := 0
var checks := 0
var cone: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _expect(label: String, pointer: bool, aiming := false) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		var mode := Input.MOUSE_MODE_VISIBLE if pointer else Input.MOUSE_MODE_HIDDEN
		_check(Input.mouse_mode == mode, "Wrong cursor in " + label)
	if is_instance_valid(cone):
		_check(cone.visible == aiming, "Wrong cone visibility in " + label)
		_check(cone.reticle.is_visible_in_tree() == (not pointer), "Wrong reticle visibility in " + label)
		if not pointer:
			_check(cone.reticle.position==root.get_mouse_position(), "Aim point offset in " + label)


func _run() -> void:
	seed(330)
	root.get_node("MenuAudio").silent_simulation = true
	var run := root.get_node("Run")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await _expect("main menu", true)
	current_scene.choose("options")
	await _expect("options", true)
	current_scene.options_panel.close()
	current_scene.roster.focus_seat("photographer",true)
	current_scene.choose("start")
	await scene_changed
	var director = current_scene.get_node("CellDirector")
	var player = current_scene.get_node("Player")
	cone = player.get_node("AimCone")
	_check(cone.reticle.get_parent() is CanvasLayer, "Reticle needs screen coordinates")
	for i in 400:
		if paused:
			break
		await process_frame
	if not paused:
		push_error("Loadout did not open")
		quit(1)
		return
	var loadout = director.get_child(-1)
	await _expect("first augment", true)
	loadout.get_child(0).choose(0)
	await _expect("equipment", true)
	loadout.get_child(0).choose(0)
	await _expect("unarmed play", false)

	player.weapon_index = player.weapon_slots.find("rifle")
	await _expect("Snapshot", false, true)
	_check(player.aim_cone_color == Color("#ffb634"), "Expected amber for Snapshot")
	run.character = "volt"
	await _expect("Ronin", false, true)
	_check(player.aim_cone_color == Color("#66ff80"), "Expected green for Ronin")
	run.character = "protagonist"
	player.weapon_index = player.weapon_slots.find("pistol")
	await _expect("Gunslinger", false, true)
	_check(player.aim_cone_color == Color(1, .35, .75), "Expected original pink")
	_check(is_equal_approx(player.aim_cone_opacity, .07), "Cone opacity changed")
	player.show_aim_cone = false
	await _expect("cone disabled", false)
	player.show_aim_cone = true
	var station := Node2D.new()
	station.set_meta("station", "tuner")
	current_scene.add_child(station)
	director.stations.open(station)
	await _expect("light tuner", true)
	director.stations.close()
	await _expect("station closed", false, true)

	# Exercise the chip, augment and map menus after the first boss.
	run.round_num = 10
	director.chest_opened()
	await _expect("microchips", true)
	director.picker.choose(0)
	await _expect("bonus augment", true)
	director.picker.choose(0)
	await _expect("map pieces", true)
	director.picker.choose(0)
	for i in 450:
		if director.phase == director.Phase.FIGHT:
			break
		await process_frame
	await _expect("next round", false, true)
	player.dead = true
	await _expect("down", true)
	player.dead = false
	await _expect("resumed", false, true)
	var enemy_cache: Dictionary = director._scenes
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await _expect("return to main menu", true)
	enemy_cache.clear()
	current_scene.queue_free()
	for i in 8: await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Aim and cursor (%s): %d checks, %d failures" % [DisplayServer.get_name(), checks, failures])
	quit(1 if failures else 0)
