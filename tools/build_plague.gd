extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("plague","_death",_death,false,"trio")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose=="run":
		# Separate the diagonal hat from the next panel's trailing foot.
		for rect in [Rect2i(420,0,440,470),Rect2i(420,470,390,254)]:
			var piece := img.get_region(rect)
			img.fill_rect(rect,Color.TRANSPARENT)
			img.blit_rect(piece,Rect2i(Vector2i.ZERO,rect.size),rect.position-Vector2i(19,0))
	if pose!="reference": return
	key_exterior(img)
	var fly := Rect2i(124,74,231,196)
	_part(frames,"bee",img.get_region(fly))
	for rect in [fly,Rect2i(72,645,223,190),Rect2i(872,519,236,208)]:
		img.fill_rect(rect,Color.TRANSPARENT)

func _part(frames: SpriteFrames,key: String,img: Image):
	img.fix_alpha_edges()
	for suffix in ["","_death"]:
		if suffix!="": _death(img,key)
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		img.generate_mipmaps()
		tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		img.clear_mipmaps()
		frames.add_animation(key+suffix)
		frames.add_frame(key+suffix,tex)

func _death(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15: continue
			if p.b>p.r*1.3 and p.b>p.g:
				img.set_pixel(x,y,Color(p.b*.69,p.g*.68,p.b,p.a))
			elif p.g>p.b*1.45 and p.g>p.r:
				img.set_pixel(x,y,Color(p.b*.75,p.g,p.g*.69,p.a))
