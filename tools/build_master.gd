extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("master","_boss",_boss,false,"trio")

func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose!="reference":
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a<.84: img.set_pixel(x,y,Color.TRANSPARENT)
		return
	key_exterior(img,PackedVector2Array([Vector2(739,409),Vector2(360,705)]))
	# The crown and the hair share a bounding box. Only lift connected ink.
	var parts := {"crown":Rect2i(391,0,290,166),"bot":Rect2i(90,205,224,195),"imp":Rect2i(805,110,250,216)}
	for key in parts:
		var rect: Rect2i = parts[key]
		var part := Image.create_empty(rect.size.x,rect.size.y,false,Image.FORMAT_RGBA8)
		var todo := [rect.get_center()]
		while not todo.is_empty():
			var at: Vector2i = todo.pop_back()
			if not rect.has_point(at): continue
			var px := img.get_pixelv(at)
			if px.a==0.: continue
			part.set_pixelv(at-rect.position,px)
			img.set_pixelv(at,Color.TRANSPARENT)
			for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				todo.append(at+d)
		_part(frames,key,part)

func _part(frames: SpriteFrames,key: String,img: Image):
	img.fix_alpha_edges()
	for suffix in ["","_boss"]:
		if suffix!="": _boss(img,key)
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		img.generate_mipmaps()
		tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		img.clear_mipmaps()
		frames.add_animation(key+suffix)
		frames.add_frame(key+suffix,tex)

func _boss(img: Image,pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.2 or p.v<.13 or p.b<=p.g*1.35 or p.b<p.r*.68: continue
			var tint := Color("7751ff") if p.r>p.b*.7 else Color("176cff")
			if p.r>.73 and p.s>.62:
				tint = Color("ffce38") if pose!="imp" else Color("ff308d")
			img.set_pixel(x,y,Color("140e35").lerp(tint,smoothstep(.1,.85,p.v)).lightened(.2*smoothstep(.85,1.,p.v)))
