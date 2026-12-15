extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("queen","_imperial",_imperial,false,"trio")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose=="run":
		# Move the profile boot clear of the diagonal hat.
		var part := Rect2i(828,470,477,250)
		var piece := img.get_region(part)
		img.fill_rect(part,Color.TRANSPARENT)
		img.blit_rect(piece,Rect2i(Vector2i.ZERO,part.size),part.position+Vector2i(19,0))
		# Keep the torso and feet registered.
		var top := Rect2i(875,0,430,470)
		var torso := img.get_region(top)
		img.fill_rect(top,Color.TRANSPARENT)
		img.blit_rect(torso,Rect2i(Vector2i.ZERO,top.size),top.position+Vector2i(19,0))
	if pose!="reference": return
	key_exterior(img,PackedVector2Array([Vector2(461,734),Vector2(767,736)]))
	var bee := Rect2i(171,54,181,186)
	_part(frames,"bee",img.get_region(bee))
	for rect in [bee,Rect2i(94,674,180,179),Rect2i(919,581,188,185)]:
		img.fill_rect(rect,Color.TRANSPARENT)
	# Reuse the original honeycomb pattern in articulated poses.
	var wing := img.get_region(Rect2i(55,277,331,307))
	for y in wing.get_height():
		for x in wing.get_width():
			if (x>271 and y<102) or (y>214 and x>286-(y-214)*.84):
				wing.set_pixel(x,y,Color.TRANSPARENT)
	_part(frames,"wing",wing)

func _part(frames: SpriteFrames,key: String,img: Image):
	img.fix_alpha_edges()
	for suffix in ["","_imperial"]:
		if suffix!="": _imperial(img,key)
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		img.generate_mipmaps()
		tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		img.clear_mipmaps()
		frames.add_animation(key+suffix)
		frames.add_frame(key+suffix,tex)

func _imperial(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15 or p.b<=p.r*1.1: continue
			if p.g>p.b*.68:
				img.set_pixel(x,y,Color(p.b,p.b*.74+p.r*.23,p.r*.83,p.a))
			elif p.b>p.g*1.3:
				img.set_pixel(x,y,Color(p.b*.75,p.b*.73,p.b,p.a))
