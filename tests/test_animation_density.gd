extends SceneTree
## Optional -- res://path/to/originals compares every clip with a pre-bake snapshot.
func _initialize():
	call_deferred("_run")

func _run():
	var heroes: Dictionary = root.get_node("Run").CHARACTERS
	var total := 0
	var samples := 0
	var old_samples := 0
	var args := OS.get_cmdline_user_args()
	for id in heroes.keys()+["h1","h2","h3","h4"]:
		var guard := not heroes.has(id)
		var path: String = "res://art/%s/neon/%s_frames.res"%[id,id] if guard else heroes[id].frames
		var frames: SpriteFrames = load(path)
		var old: SpriteFrames
		if args.size():
			old = load(args[0]+"/"+id+".res")
			assert(old and old.get_animation_names()==frames.get_animation_names())
		for clip in frames.get_animation_names():
			var action := clip.rsplit("_",true,1)[0]
			var expected := 48
			if action.begins_with("dash") or action=="attack": expected = 20
			elif action in ["idle","crouch"] or (action.begins_with("aim") and not action.ends_with("_walk")): expected = 96
			elif guard: expected = {"hurt":24,"hurt_aim":24,"down":48,"throw":144,"roll":120}.get(action,48)
			var count := frames.get_frame_count(clip)
			assert(count==expected,id+" "+clip+" "+str(count))
			if old:
				assert(old.get_animation_loop(clip)==frames.get_animation_loop(clip))
				var before := old.get_frame_count(clip)/old.get_animation_speed(clip)
				var after := count/frames.get_animation_speed(clip)
				assert(absf(before-after)<.000001,id+" "+clip+" duration")
				old_samples += old.get_frame_count(clip)
			for i in count:
				assert(frames.get_frame_texture(clip,i) is MeshTexture)
				assert(frames.get_frame_duration(clip,i)==1.)
			total += 1
			samples += count
		print(id," passed ",frames.get_animation_names().size())
	print(total," clips verified, ",samples," samples, baseline ",old_samples)
	quit()
