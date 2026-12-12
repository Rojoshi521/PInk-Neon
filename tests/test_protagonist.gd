extends SceneTree
## Run headless to exercise the player animations, or with a renderer to also
## capture a lineup of the game sprites in tests/results/<character>.png.
const OUTPUT := "res://tests/results/"
const LINEUP := ["idle", "walk", "aim_pistol", "aim_rifle", "crouch", "run_unarmed", "run", "run_rifle"]
var failures := 0
var character := "protagonist"


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		printerr(detail)
		failures += 1


func _check_loadout(p: Node) -> void:
	var expected := ["", "pistol", "rifle"] if character == "protagonist" else ["", "rifle"]
	_check(p.weapon_slots == expected, "Wrong weapon slots for " + character)
	_check(p.ammo.keys() == expected.slice(1), "Wrong inventory for " + character)
	_check(p.weapon() == "", "Expected to start holstered")
	for step in [1, -1]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_UP if step > 0 else MOUSE_BUTTON_WHEEL_DOWN
		for i in range(1, expected.size() + 1):
			event.pressed = true
			root.push_input(event, true)
			event.pressed = false
			root.push_input(event, true)
			_check(p.weapon() == expected[posmod(i * step, expected.size())], "Incorrect wheel cycle")


func _run() -> void:
	root.get_node("Run").character = character
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	_check_loadout(p)
	var frames: SpriteFrames = p.sprite.sprite_frames
	_check(frames.get_animation_names().size() == 112, "Unexpected animation count")
	var count := 0
	for dir in p.DIRECTIONS:
		p.facing = dir
		for w in p.weapon_slots.size():
			p.weapon_index = w
			var suffix: String = {"": "_unarmed", "pistol": "", "rifle": "_rifle"}[p.weapon()]
			var stance: String = "aim_" + p.weapon()
			for state in ["idle", "walk", "crouch", "sneak", "sprint", "dash"]:
				p.state = "crouch" if state == "sneak" else state
				p.velocity = Vector2.ZERO if state in ["idle", "crouch"] else p.facing_vector() * 150
				p.update_animation(1.0 / 60.0)
				var expected: String = {
					"idle": "idle" if w == 0 else stance,
					"walk": "walk" if w == 0 else stance + "_walk",
					"crouch": "crouch", "sneak": "crouch_walk",
					"sprint": "run" + suffix, "dash": "dash" + suffix,
				}[state] + "_" + dir
				_check(p.sprite.animation == expected, "%s selected %s" % [expected, p.sprite.animation])
				var n := frames.get_frame_count(expected)
				_check(n >= (12 if state in ["walk","sprint","sneak"] else 1), "Missing frames in " + expected)
				for i in n:
					var tex := frames.get_frame_texture(expected, i) as MeshTexture
					_check(tex != null and tex.base_texture != null and tex.mesh != null, "Missing sprite in " + expected)
					if tex == null or tex.base_texture == null:
						continue
					_check(tex.base_texture.resource_path.begins_with("res://art/%s/neon/" % character), "Wrong art in " + expected)
					if expected.begins_with("aim_"):
						p.sprite.frame = i
						_check(tex.has_meta("effect_origin") and p.muzzle_position().is_equal_approx(
							tex.get_meta("effect_origin") * p.base_scale + p.sprite.position), "Effect drift in " + expected)
				count += 1
	if DisplayServer.get_name() != "headless":
		await _render(p)
	print("%s: %d state/direction/loadout combinations, %d animations, %d failures" % [
			character, count, frames.get_animation_names().size(), failures])
	p.queue_free()
	await process_frame
	quit(1 if failures else 0)


func _render(player: Node) -> void:
	var lineup := LINEUP.duplicate()
	if "pistol" not in player.weapon_slots:
		lineup[lineup.find("aim_pistol")] = "aim_rifle_walk"
		lineup[lineup.find("run")] = "crouch_walk"
	var vp := SubViewport.new()
	vp.size = Vector2i(1760, 200 * lineup.size())
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_2d = World2D.new()
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.size = vp.size
	bg.color = Color("#42384e")
	vp.add_child(bg)
	var row := 0
	for anim in lineup:
		var col := 0
		for dir in player.DIRECTIONS:
			var s := Sprite2D.new()
			s.texture = player.sprite.sprite_frames.get_frame_texture(anim + "_" + dir, 0)
			s.texture_filter = player.sprite.texture_filter
			s.offset = player.sprite.offset
			s.scale = player.base_scale
			s.position = Vector2(110 + col * 220, 184 + row * 200)
			s.material = player.sprite.material
			s.self_modulate = player.sprite.self_modulate
			vp.add_child(s)
			col += 1
		row += 1
	for i in 4:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var image := vp.get_texture().get_image()
	var background := image.get_pixel(2, 2)
	for row_id in lineup.size():
		for col_id in 8:
			var c := image.get_pixel(col_id * 220 + 110, row_id * 200 + 96)
			_check(c != background, "Empty sprite at %d, %d" % [row_id, col_id])
			# Front and back sprints show one boot crossing the midline.
			# Splitting these like a side stride cuts a hole in the sole.
			if character == "protagonist" and lineup[row_id].begins_with("run") and player.DIRECTIONS[col_id] in ["n", "s"]:
				var sole := image.get_pixel(col_id * 220 + 110, row_id * 200 + 171)
				_check(sole != background, "Split boot at %d, %d" % [row_id, col_id])
	_check(image.save_png(OUTPUT + character + ".png") == OK, "Preview write failed")
	vp.queue_free()
