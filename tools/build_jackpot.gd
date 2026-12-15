extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("jackpot","_fortune",_fortune,false,"trio")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose=="run":
		# Keep the flared tails but omit the raised thigh over the rigged legs.
		img.fill_rect(Rect2i(842,0,91,360),Color.TRANSPARENT)
		for y in range(375,485):
			for edge in [[708,820],[1112,1240],[1580,1650]]:
				var x := int(edge[0]-minf(78.,(y-375)*.82))
				img.fill_rect(Rect2i(x,y,edge[1]-x,1),Color.TRANSPARENT)
	if pose!="reference":
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a<.79: img.set_pixel(x,y,Color.TRANSPARENT)
		return
	key_exterior(img,PackedVector2Array([Vector2(462,600),Vector2(748,397)]))
	var coins := [Rect2i(99,243,180,203),Rect2i(105,656,190,197),Rect2i(854,508,202,205)]
	for i in coins.size():
		_part(frames,"coin"+str(i),img.get_region(coins[i]))
		img.fill_rect(coins[i],Color.TRANSPARENT)

func _part(frames: SpriteFrames,key: String,img: Image):
	img.fix_alpha_edges()
	for suffix in ["","_fortune"]:
		if suffix!="": _fortune(img,key)
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		img.generate_mipmaps()
		tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		img.clear_mipmaps()
		frames.add_animation(key+suffix)
		frames.add_frame(key+suffix,tex)

func _fortune(img: Image,pose: String):
	if pose.begins_with("coin"): return
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15 or p.b<p.g*1.35 or p.r<p.g*1.3 or p.b<p.r*.72 or p.v<.12: continue
			var shade := smoothstep(.09,.64,p.v)
			var high := Color("ffcc45") if y<img.get_height()*.34 and y>img.get_height()*.19 else Color("fff9de")
			img.set_pixel(x,y,Color("412033").lerp(high,shade).lerp(Color.WHITE,smoothstep(.64,1.,p.v)))
