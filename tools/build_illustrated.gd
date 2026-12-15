extends SceneTree
## Bake both palettes into a self-contained sprite resource.
func bake(form: String, suffix: String, transform: Callable, left := false, hero := "protagonist"):
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var poses := ["idle","pistol","rifle","run","crouch","reference"]
	if hero=="photographer": poses[1] = "camera"
	if hero=="volt" or form in ["queen","plague","warden","meltdown","juggernaut","tesla","jackpot","glitch","master"]: poses[1] = "seal"
	if form in ["juggernaut","tesla"]: poses.append_array(["upper","charge"])
	if left: poses.append("left")
	for pose in poses:
		var img := Image.load_from_file("res://art_reference/"+form+"/"+pose+(".jpg" if pose=="reference" else ".png"))
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x,y)
				if pose=="reference" and form not in ["paparazzi","negative","shinobi","shogun","dragon","queen","plague","warden","meltdown","juggernaut","tesla","jackpot","glitch","master"] and px.s<.1 and px.v>.52:
					img.set_pixel(x,y,Color(0,0,0,1.-smoothstep(.52,.86,px.v)))
				elif px.a<.20:
					img.set_pixel(x,y,Color.TRANSPARENT)
		_prepare(frames,img,pose)
		img.fix_alpha_edges()
		# The rider mirrors at draw time. Pre-flip the dedicated left panels.
		if pose=="left": img.flip_x()
		for alternate in [false,true]:
			if alternate: transform.call(img,pose)
			var key: String = pose+(suffix if alternate else "")
			frames.add_animation(key)
			var tex := PortableCompressedTexture2D.new()
			tex.keep_compressed_buffer = true
			img.generate_mipmaps()
			tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			img.clear_mipmaps()
			frames.add_frame(key,tex)
	var err := ResourceSaver.save(frames,"res://art/"+hero+"/"+form+".res")
	print(form," bake ",error_string(err))
	quit(err)

func _prepare(_frames: SpriteFrames, _img: Image, _pose: String):
	pass

func key_exterior(img: Image, seeds := PackedVector2Array()):
	# Only key exterior white. Keep enclosed whites on sleeves, shoes and flash.
	var todo := PackedVector2Array([Vector2.ZERO])
	todo.append_array(seeds)
	var size := img.get_size()
	while not todo.is_empty():
		var i := todo.size()-1
		var pos := Vector2i(todo[i])
		todo.resize(i)
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var p: Vector2i = pos+d
			if p.x<0 or p.y<0 or p.x>=size.x or p.y>=size.y: continue
			var col := img.get_pixelv(p)
			if col.a>.5 and col.v>.48 and col.s<.16:
				img.set_pixelv(p,Color.TRANSPARENT)
				todo.append(p)
