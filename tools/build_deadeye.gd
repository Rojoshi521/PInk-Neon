extends SceneTree
## Bake the illustration strips into one exportable resource without editor imports.
func _initialize():
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for pose in ["idle","pistol","rifle","run","crouch","reference"]:
		var img := Image.load_from_file("res://art_reference/deadeye/"+pose+(".jpg" if pose=="reference" else ".png"))
		print(pose," ",img.get_size()," ",img.get_used_rect())
		img.convert(Image.FORMAT_RGBA8)
		if pose=="reference":
			# White matte sits outside the heavy black ink contour.
			for y in img.get_height():
				for x in img.get_width():
					var px := img.get_pixel(x,y)
					if px.v>.24 and px.s<.12 and (y<1140 or px.v>.82):
						img.set_pixel(x,y,Color(0,0,0,1.-smoothstep(.22,.82,px.v)))
		if pose=="run":
			# The rear spur crosses the neighboring panel's belt cut.
			img.fill_rect(Rect2i(857,435,100,43),Color.TRANSPARENT)
			img.fill_rect(Rect2i(450,439,90,40),Color.TRANSPARENT)
		img.fix_alpha_edges()
		for golden in [false,true]:
			if golden: _gild(img,pose)
			var key: String = pose+("_gold" if golden else "")
			frames.add_animation(key)
			var tex := PortableCompressedTexture2D.new()
			tex.keep_compressed_buffer = true
			img.generate_mipmaps()
			tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			img.clear_mipmaps()
			frames.add_frame(key,tex)
	var err := ResourceSaver.save(frames,"res://art/protagonist/deadeye.res")
	print(error_string(err))
	quit(err)

# Each strip has a clear band above the hair. Follow the hat leather from
# that band to the actual ink outline, including the underside of the brim.
const SEEDS := {"idle":175,"pistol":150,"rifle":151,"run":148,"crouch":217,"reference":195}

func _gild(img: Image, pose: String):
	var width := img.get_width()
	var mask := PackedByteArray()
	mask.resize(width*img.get_height())
	var queue := PackedInt32Array()
	for y in SEEDS[pose]:
		for x in width:
			var col := img.get_pixel(x,y)
			if col.a>.5 and col.r>.28 and col.g>col.b and col.r>col.g:
				var i: int = y*width+x
				mask[i] = 1
				queue.append(i)
	var cursor := 0
	while cursor<queue.size():
		var i := queue[cursor]
		cursor += 1
		var x := i%width
		var y := i/width
		var col := img.get_pixel(x,y)
		var gold := Color("512508").lerp(Color("ffb50c"),smoothstep(.13,.58,col.r))
		gold = gold.lerp(Color("fff296"),smoothstep(.58,.88,col.r))
		img.set_pixel(x,y,Color(gold,col.a))
		for j in [i-1,i+1,i-width,i+width]:
			if j<0 or j>=mask.size() or mask[j] or abs(j%width-x)>1: continue
			mask[j] = 1
			var next := img.get_pixel(j%width,j/width)
			if next.a>.15 and next.r>.15 and next.r>next.g and next.g>=next.b*.85:
				queue.append(j)
