extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("warden","_prime",_prime,false,"trio")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose=="idle":
		# Discard the faint matte behind the turnaround.
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a<.55: img.set_pixel(x,y,Color.TRANSPARENT)
	if pose!="reference": return
	key_exterior(img)
	var drone := Rect2i(94,67,236,202)
	_part(frames,"guardian",img.get_region(drone))
	img.fill_rect(drone,Color.TRANSPARENT)
	img.fill_rect(Rect2i(918,300,243,216),Color.TRANSPARENT)
	# The lower shield tip sits close to the left gauntlet.
	for y in range(500,695):
		img.fill_rect(Rect2i(14,y,218-maxi(0,y-611)/2,1),Color.TRANSPARENT)

func _part(frames: SpriteFrames,key: String,img: Image):
	img.fix_alpha_edges()
	for suffix in ["","_prime"]:
		if suffix!="": _prime(img,key)
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		img.generate_mipmaps()
		tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		img.clear_mipmaps()
		frames.add_animation(key+suffix)
		frames.add_frame(key+suffix,tex)

func _prime(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15: continue
			if p.b>p.r*1.3 and p.g>.65*p.b:
				img.set_pixel(x,y,Color(p.r,p.b,p.g*.68,p.a))
			elif p.b>p.r*1.65 and p.b>.25:
				img.set_pixel(x,y,Color(p.b*.71,p.b*.97,p.b,p.a))
