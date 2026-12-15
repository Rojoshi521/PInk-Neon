extends "res://tests/test_protagonist.gd"
## Check the actual selection flow, then run the shared player contract on a
## fresh scene as happens when the player advances to another round.


func _initialize() -> void:
	character = "photographer"
	super()


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _run() -> void:
	var run := root.get_node("Run")
	run.new_run()
	var player = load("res://scenes/player.tscn").instantiate()
	player.get_node("Camera2D").enabled = false
	root.add_child(player)
	player.set_physics_process(false)
	var original: SpriteFrames = player.sprite.sprite_frames
	var loadout = load("res://scripts/run/loadout_screen.gd").new()
	root.add_child(loadout)
	await process_frame
	await process_frame
	var picker = loadout.get_child(0)
	_check(paused and picker.previews.size() == run.CHARACTERS.size(), "Missing character previews")
	var slot: int = picker.ids.find(character)
	_check(slot != -1, "Missing slot for " + character)
	_press(KEY_E)
	_press(KEY_S)
	var expected_pose := "walk_w" if character == "photographer" else "walk_e"
	_check(picker.previews[slot].animation == expected_pose, "Pose and rotation controls failed")
	picker._step_pose(3)
	_check(picker.previews[0].animation == "aim_pistol_e", "Missing Gunslinger pistol preview")
	_check(picker.previews[slot].animation.begins_with("idle_"), "Unexpected sidearm preview")
	picker._step_pose(1)
	_check(picker.previews[slot].animation.begins_with("aim_rifle_"), "Missing rifle preview")
	var preview: SpriteFrames = picker.previews[slot].sprite_frames
	_press(KEY_1 + slot)
	await process_frame
	_check(run.character == character and player.sprite.sprite_frames == preview, "Player did not switch")
	_check(paused and loadout.get_child(0).kind == "augment", "Expected augment choice")
	loadout.get_child(0).choose(0)
	await process_frame
	_check(paused and loadout.get_child(0).kind == "equipment", "Expected equipment choice")
	loadout.get_child(0).choose(0)
	await process_frame
	_check(run.loadout_done and not paused and run.augments.size() == 1 and run.equipment != "", "Loadout failed")
	player.weapon_index = player.weapon_slots.find("rifle")
	player.velocity = Vector2.LEFT * 120
	player.facing = "e"
	player.update_animation(0)
	_check(player.sprite.speed_scale < 0, "Backpedal should play in reverse")
	player.sprite.frame = 5
	player.facing = "ne"
	player.update_animation(0)
	_check(player.sprite.frame == 5, "Turning broke stride")
	run.character = "protagonist"
	_check(player.sprite.sprite_frames == original, "Could not switch back")
	_check(player.weapon() == "rifle" and player.ammo.has("pistol"), "Gunslinger inventory missing")
	player.weapon_index = player.weapon_slots.find("pistol")
	player.reload_timer = 1.0
	run.character = character
	_check(player.weapon() == "rifle" and not player.ammo.has("pistol"), "Pistol carried over")
	_check(player.reload_timer == 0, "Reload carried over")
	run.new_run()
	_check(run.character == character and not run.loadout_done, "Retry lost selection or skipped loadout")
	for clip in preview.get_animation_names():
		var dash := clip.begins_with("dash")
		var steps := clip.begins_with("run") or clip.contains("walk")
		var expected := 20 if dash else (48 if steps else 96)
		_check(preview.get_frame_count(clip) == expected, "Incomplete animation " + clip)
		_check(preview.get_animation_loop(clip) != dash, "Incorrect loop setting " + clip)
	player.queue_free()
	await process_frame
	await super()
