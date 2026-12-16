extends SceneTree
# Run with a 855x494 window and --fixed-fps 60.
const CLIPS := ["idle","walk","drop","grab","snap","rush","spill","jackpot","jam","defeat"]
func _initialize():
	call_deferred("_render")

func _render():
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color("121022"))
	var rig = preload("res://scenes/characters/pinch.tscn").instantiate()
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rig.position = Vector2(427,426)
	root.add_child(rig)
	rig.set_process(false)
	var dir := "res://tests/results/arcade/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var frames := []
	for clip in CLIPS:
		rig.play_action(clip,"se" if clip in ["walk","grab","rush"] else "s")
		rig.cue = .8 if clip not in ["idle","walk","jam","defeat"] else 0.
		rig.reach = Vector2(188,43)
		rig.damaged = clip in ["jackpot","jam","defeat"]
		rig.scale = Vector2.ONE*(1./.54 if clip=="idle" else 1.48)
		rig.position = Vector2(427,426) if clip=="idle" else Vector2(375 if clip=="grab" else 427,396)
		for i in 30:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if clip=="idle" and i==0: image.save_png(dir+"Pinch.png")
			frames.append(Marshalls.raw_to_base64(image.save_webp_to_buffer(true,.93)))
			rig._process(.05)
	var file := FileAccess.open(dir+"pinch-frames.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(frames))
	file.close()
	quit()
