extends SceneTree
# Use a 770x531 window at 60 fixed FPS.
const CLIPS := ["idle","walk","scan","whip","channel","dead_air","pattern","signal","mute","defeat"]
func _initialize():
	call_deferred("_render")

func _render():
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color("121022"))
	var rig = preload("res://scenes/characters/madame_static.tscn").instantiate()
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(rig)
	rig.set_process(false)
	var dir := "res://tests/results/arcade/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var frames := []
	for clip in CLIPS:
		rig.play_action(clip,"se" if clip in ["walk","whip"] else "s")
		rig.cue = .8 if clip not in ["idle","walk","mute","defeat"] else 0.
		rig.damaged = clip in ["signal","mute","defeat"]
		rig.scale = Vector2.ONE*(1./rig.SCALE if clip=="idle" else 1.18)
		rig.position = Vector2(406,437) if clip=="idle" else Vector2(406,415)
		for i in 30:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if clip=="idle" and i==0:
				image.save_png(dir+"MadameStatic.png")
				if not "--reel" in OS.get_cmdline_user_args():
					quit()
					return
			if i==15: image.save_png(dir+"static_"+clip+".png")
			frames.append(Marshalls.raw_to_base64(image.save_webp_to_buffer(true,.93)))
			rig._process(.05)
	var file := FileAccess.open(dir+"static-frames.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(frames))
	file.close()
	quit()
