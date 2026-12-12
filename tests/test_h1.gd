extends SceneTree
## Headless checks for the first Lumen henchman. Add -- --preview with a
## renderer for a contact sheet at the guard's actual in-world scale.
const GUARD := "res://scenes/characters/guard_h1.tscn"
const DIRS := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const ACTIONS := ["idle", "walk", "run", "aim_pistol", "aim_pistol_walk", "hurt", "hurt_aim", "down"]
const OUTPUT := "res://tests/results/"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1


func _run() -> void:
	var guard = load(GUARD).instantiate()
	root.add_child(guard)
	guard.set_physics_process(false)
	guard.drop_chance = 0
	guard.respawn_time = 0
	var frames: SpriteFrames = guard.sprite.sprite_frames
	var poses := 0
	for dir in DIRS:
		guard.facing = dir
		for action in ACTIONS:
			var clip: String = action + "_" + dir
			var moving: bool = action in ["walk", "run", "aim_pistol_walk"]
			guard.anim_action = action if action in ["idle","walk","run","aim_pistol","aim_pistol_walk"] else "walk"
			if action == "hurt_aim":
				guard.anim_action = guard.aim_anim
			guard.velocity = Vector2.RIGHT * 90 if moving else Vector2.ZERO
			guard.shake_timer = 0.2 if action in ["hurt", "hurt_aim", "down"] else 0.0
			guard.dead = action == "down"
			guard._update_animation(1.0/60)
			_check(guard.sprite.animation == clip, "Expected %s, got %s" % [clip, guard.sprite.animation])
			_check(frames.get_animation_loop(clip) == (action not in ["hurt", "hurt_aim", "down"]), "Bad loop in " + clip)
			_check(frames.get_frame_count(clip) >= (12 if moving else 5), "Missing poses in " + clip)
			for i in frames.get_frame_count(clip):
				var tex := frames.get_frame_texture(clip, i) as MeshTexture
				_check(tex != null and tex.mesh != null and tex.base_texture != null, "Missing artwork in " + clip)
				if not tex:
					continue
				_check(tex.base_texture.resource_path == "res://art/h1/neon/henchman.png", "Old art in " + clip)
				if action.begins_with("aim_"):
					_check(tex.has_meta("effect_origin") and tex.get_meta("effect_origin").y < -250, "Missing effect in " + clip)
				var bounds := tex.mesh.get_aabb()
				var foot: float = (bounds.end.y - tex.get_height()/2.0 + guard.sprite.offset.y) * guard.sprite.scale.y
				if action in ["idle", "aim_pistol"]:
					_check(absf(foot) < 8.0, "Off ground in " + clip)
				poses += 1
	guard.dead = false
	guard.shake_timer = 0
	guard.anim_action = "run"
	guard.velocity = Vector2.RIGHT * 250
	guard._update_animation(0.0)
	guard.sprite.frame = 7
	guard.facing = "e"
	guard._update_animation(0.0)
	_check(guard.sprite.frame == 7, "Stride reset during turn")
	guard.hit(1, Vector2.ZERO, Vector2.ZERO)
	guard._update_animation(0.01)
	_check(guard.sprite.animation == "hurt_e", "Hit did not trigger a flinch")
	guard.hit(guard.max_health, Vector2.ZERO, Vector2.ZERO)
	guard._update_animation(0.01)
	_check(guard.dead and guard.sprite.animation == "down_e", "Fall did not override flinch")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--preview"):
		await _gallery(guard.sprite)
	print("Henchman 1: %d animations, %d poses, %d failures" % [frames.get_animation_names().size(), poses, failures])
	guard.queue_free()
	await process_frame
	quit(1 if failures else 0)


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
	var samples := [0, 1, 0, 0, 9, 2, 2, 9]
	for col in 8:
		_label(vp, DIRS[col].to_upper(), 214 + 206 * col, 12)
	for row in ACTIONS.size():
		_label(vp, ["Idle","Walk","Run","Aim","Advance","Hit","Hit in aim","Down"][row], 21, 135 + row * 212)
		for col in 8:
			var sprite := Sprite2D.new()
			sprite.texture = src.sprite_frames.get_frame_texture(ACTIONS[row]+"_"+DIRS[col], samples[row])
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
	for row in ACTIONS.size():
		for col in DIRS.size():
			var x := 220 + col * 206
			var y := 225 + row * 212
			var visible := false
			for offset in range(8,180,6):
				if image.get_pixel(x, y-offset) != image.get_pixel(0,0):
					visible = true
					break
			_check(visible, "Missing render for %s %s" % [ACTIONS[row], DIRS[col]])
	_check(image.save_png(OUTPUT + "h1_gallery.png") == OK, "Could not save gallery")
	vp.queue_free()


func _label(parent: Node, caption: String, x: int, y: int) -> void:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.text = caption
	label.modulate = Color("#ff8ac7")
	parent.add_child(label)
