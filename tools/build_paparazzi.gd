extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("paparazzi","_star",_star,false,"photographer")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose=="rifle":
		# The diagonal tip overlaps the next panel's hair in X only.
		for rect in [Rect2i(430,0,414,217),Rect2i(430,217,450,51),Rect2i(430,268,414,456)]:
			var piece := img.get_region(rect)
			img.fill_rect(rect,Color.TRANSPARENT)
			img.blit_rect(piece,Rect2i(Vector2i.ZERO,rect.size),rect.position-Vector2i(40,0))
	if pose!="reference": return
	key_exterior(img)
	var region := Rect2i(802,297,169,136)
	var drone := img.get_region(region)
	img.fill_rect(region,Color.TRANSPARENT)
	drone.fix_alpha_edges()
	for key in ["flash","flash_star"]:
		if key=="flash_star": _star(drone,"flash")
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		drone.generate_mipmaps()
		tex.create_from_image(drone,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		drone.clear_mipmaps()
		frames.add_animation(key)
		frames.add_frame(key,tex)

func _star(img: Image,pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.12: continue
			if p.r>.27 and p.g>p.r*.22 and p.g<p.r*.8 and p.b<p.r*.25:
				var tint := Color(p.r,p.r*.065,p.r*.51,p.a)
				if pose!="flash" and p.g>p.r*.56: tint = Color(p.r,p.r*.82,p.r*.21,p.a)
				img.set_pixel(x,y,p.lerp(tint,1.-smoothstep(.13,.25,p.b/p.r)))
