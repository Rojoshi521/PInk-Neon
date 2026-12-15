extends SceneTree
## Headless checks for Lumen guards. Add -- --preview with a
## renderer for a contact sheet at the guard's actual in-world scale.
const DIRS := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const OUTPUT := "res://tests/results/"
var actions: Array[String]
var actor: String
var failures := 0


func _check_guard(id: String, aim: String, special := "") -> void:
	actor = id
	actions = ["idle", "walk", "run", aim, special if special else aim + "_walk", "hurt", "hurt_aim", "down"]
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1


func _run() -> void:
	var guard = load("res://scenes/characters/guard_" + actor + ".tscn").instantiate()
	root.add_child(guard)
	guard.set_physics_process(false)
	guard.drop_chance = 0
	guard.respawn_time = 0.1
	var frames: SpriteFrames = guard.sprite.sprite_frames
	var poses := 0
	_check(frames.get_animation_names().size() == DIRS.size() * actions.size(), "Unexpected clip count")
	_check(guard.use_artist_colors and guard.sprite.is_playing(), "Idle playback or palette disabled")
	for dir in DIRS:
		guard.facing = dir
		for action in actions:
			var clip: String = action + "_" + dir
			var moving: bool = action in ["walk", "run", guard.aim_walk_anim]
			guard.anim_action = action
			if action in ["hurt", "down"]:
				guard.anim_action = "walk"
			elif action == "hurt_aim":
				guard.anim_action = guard.aim_anim
			guard.velocity = Vector2.RIGHT * 90 if moving else Vector2.ZERO
			guard.shake_timer = 0.2 if action in ["hurt", "hurt_aim", "down"] else 0.0
			guard.dead = action == "down"
			guard._update_animation(1.0/60)
			if not frames.has_animation(clip):
				_check(false, "Missing " + clip)
				continue
			_check(guard.sprite.animation == clip, "Expected %s, got %s" % [clip, guard.sprite.animation])
			_check(frames.get_animation_loop(clip) == (action not in ["hurt", "hurt_aim", "down", "throw", "roll"]), "Bad loop in " + clip)
			_check(frames.get_frame_count(clip) >= (12 if moving else 5), "Missing poses in " + clip)
			for i in frames.get_frame_count(clip):
				var tex := frames.get_frame_texture(clip, i) as MeshTexture
				_check(tex != null and tex.mesh != null and tex.base_texture != null, "Missing artwork in " + clip)
				if not tex or not tex.base_texture or not tex.mesh:
					continue
				_check(tex.base_texture.resource_path == "res://art/" + actor + "/neon/henchman.png", "Old art in " + clip)
				if action.begins_with("aim_"):
					_check(tex.has_meta("effect_origin") and tex.get_meta("effect_origin").y < -240, "Missing effect in " + clip)
				var bounds := tex.mesh.get_aabb()
				_check(bounds.size.x > 100 and bounds.size.y > 100, "Empty pose in " + clip)
				var foot: float = (bounds.end.y - tex.get_height()/2.0 + guard.sprite.offset.y) * guard.sprite.scale.y
				if action in ["idle", guard.aim_anim]:
					_check(absf(foot) < 8.0, "Off ground in " + clip)
				poses += 1
	guard.dead = false
	guard.shake_timer = 0
	_check_special(guard)
	guard.anim_action = "run"
	guard.velocity = Vector2.RIGHT * 250
	guard._update_animation(0.0)
	guard.sprite.set_frame_and_progress(7,.375)
	guard.facing = "e"
	guard._update_animation(0.0)
	_check(guard.sprite.frame == 7 and is_equal_approx(guard.sprite.frame_progress,.375), "Stride reset during turn")
	guard.hit(1, Vector2.ZERO, Vector2.ZERO)
	guard._update_animation(0.01)
	_check(guard.sprite.animation == "hurt_e", "Hit did not trigger a flinch")
	# Account for the armored guard's damage reduction.
	guard.hit(guard.max_health * 2.0, Vector2.ZERO, Vector2.ZERO)
	guard._update_animation(0.01)
	_check(guard.dead and guard.sprite.animation == "down_e", "Fall did not override flinch")
	await physics_frame
	await physics_frame
	_check(guard.get_node("FeetCollision").disabled, "Guard still blocks movement after falling")
	guard.set_physics_process(true)
	await create_timer(1.3).timeout
	_check(not guard.dead and guard.health == guard.max_health, "Guard did not respawn")
	_check(not guard.get_node("FeetCollision").disabled and not guard.get_node("Hitbox/Shape").disabled, "Missing respawn collisions")
	_check(not String(guard.sprite.animation).begins_with("down_") and guard.modulate.a > 0.95, "Guard still visually down")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--preview"):
		await _gallery(guard.sprite)
	print(actor, ": %d animations, %d poses, %d failures" % [frames.get_animation_names().size(), poses, failures])
	guard.queue_free()
	await process_frame
	quit(1 if failures else 0)


func _check_special(_guard: Node) -> void:
	pass


func _gallery(src: AnimatedSprite2D) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1770, 1752)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_2d = World2D.new()
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#201933")
	bg.size = vp.size
	vp.add_child(bg)
	var special: String = {"throw":"Throw", "roll":"Roll"}.get(actions[4], "Advance")
	var samples := [0, 3, 0, 0, 42 if special == "Throw" else 27, 4, 4, 18]
	for col in 8:
		_label(vp, DIRS[col].to_upper(), 214 + 206 * col, 12)
	for row in actions.size():
		_label(vp, ["Idle","Walk","Run","Aim",special,"Hit","Hit in aim","Down"][row], 21, 135 + row * 212)
		for col in 8:
			var sprite := Sprite2D.new()
			sprite.texture = src.sprite_frames.get_frame_texture(actions[row]+"_"+DIRS[col], samples[row])
			sprite.texture_filter = src.texture_filter
			sprite.material = src.material
			sprite.scale = src.scale
			sprite.offset = src.offset
			sprite.position = Vector2(220 + col * 206, 225 + row * 212)
			vp.add_child(sprite)
	src.material.set_shader_parameter("flash_amount", 0.0)
	for i in 3:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var image := vp.get_texture().get_image()
	for row in actions.size():
		for col in DIRS.size():
			var x := 220 + col * 206
			var y := 225 + row * 212
			var visible := false
			for offset in range(8,180,6):
				if image.get_pixel(x, y-offset) != image.get_pixel(0,0):
					visible = true
					break
			_check(visible, "Missing render for %s %s" % [actions[row], DIRS[col]])
	_check(image.save_png(OUTPUT + actor + "_gallery.png") == OK, "Could not save gallery")
	vp.queue_free()


func _label(parent: Node, caption: String, x: int, y: int) -> void:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.text = caption
	label.modulate = Color("#ff8ac7")
	parent.add_child(label)
