extends SceneTree
const IDS := ["sold_out","rummage","crescendo","toxolotl"]
const CLIPS := [
	["idle","walk","cannon","jet","syrup","coins","tip","surge","vend","six_pack","defeat"],
	["idle","walk","lid","hop","fan","magnet","garbage","dive","stun","hop","defeat"],
	["idle","walk","hammer","gliss","cross","echo","rest","duet","sweep","chord","defeat"],
	["idle","walk","acid","tail","mine","breach","undertow","regen","stun","acid","defeat"]]
func _initialize():
	call_deferred("_render")

func _render():
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color("87abab") if "--matte" in OS.get_cmdline_user_args() else Color("121021"))
	var stage := Node2D.new()
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(stage)
	var rigs := []
	var titles := []
	for i in 4:
		var rig = load("res://scenes/characters/"+IDS[i]+".tscn").instantiate()
		stage.add_child(rig)
		rig.set_process(false)
		rig.position = Vector2(320+(i%2)*640,370+(i/2)*444)
		rig.scale = Vector2.ONE*[.78,1.16,1.09,1.07][i]
		rigs.append(rig)
		var title := Label.new()
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2((i%2)*640,399+(i/2)*444)
		title.size.x = 640
		title.modulate = [Color("ffde41"),Color("bcff39"),Color("e6aeff"),Color("ff84bb")][i]
		stage.add_child(title)
		titles.append(title)
	for i in 6:
		var r = load("res://scenes/characters/soda_can.tscn").instantiate()
		stage.add_child(r)
		r.position = Vector2([37,106,175,465,534,603][i],377)
		r.scale = Vector2.ONE*.71
		r.tint = r.FLAVORS[i]
		r.payload = i
	var frames := []
	for f in (220 if "--reel" in OS.get_cmdline_user_args() else 1):
		for i in 4:
			var r = rigs[i]
			var act = CLIPS[i][f/20]
			if f%20==0:
				r.play_action(act,"s")
				r.cue = .75 if act not in ["idle","walk","defeat"] else 0.
				r.tint = r.FLAVORS[(f/20)%6]
				r.payload = (f/20)%5
				r.reach = Vector2(640,320)
				if i==0:
					var tilt = act in ["tip","defeat"]
					r.position = Vector2(153,289) if tilt else Vector2(320,370)
					r.scale = Vector2.ONE*(.61 if tilt else .78)
					r.reach = Vector2(640,-100)
				if i==3: r.scale = Vector2.ONE*(.88 if act=="breach" else 1.07)
				if act in ["vend","six_pack"]: r.vending = 1.
				titles[i].text = IDS[i].capitalize().to_upper()+"    /    "+act.capitalize().to_upper()
			r.prone = sin(PI*(f%20)/20.) if act=="tip" else 0.
			r.hidden_depth = sin(PI*(f%20)/20.) if act=="hop" else 0.
			r._process(.075)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if f%20==10 or f==0: image.save_png("res://tests/results/encore/pose%d.png"%f)
		frames.append(Marshalls.raw_to_base64(image.save_webp_to_buffer(true,.88)))
	if frames.size()>1:
		var out := FileAccess.open("res://tests/results/encore/frames.json",FileAccess.WRITE)
		out.store_string(JSON.stringify(frames))
	quit()
