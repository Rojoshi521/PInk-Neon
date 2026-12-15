extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("negative","_blackout",_blackout,false,"photographer")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference": key_exterior(img)
	if pose=="idle":
		# Share the front-facing hood with the armed stance to keep one eye covered.
		var armed := Image.load_from_file("res://art_reference/negative/rifle.png")
		armed.convert(Image.FORMAT_RGBA8)
		img.blit_rect(armed,Rect2i(60,0,294,209),Vector2i(122,0))

# Preserve ink contours, skin, camera whites and film. Invert shaded cloth.
func _blackout(img: Image,pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.12: continue
			if p.r>.25 and p.g>p.r*.2 and p.g<p.r*.81 and p.b<p.r*.24:
				img.set_pixel(x,y,Color(p.r*.68,p.r*.29,p.r,p.a))
			elif p.v<.73 and p.s<.56 and p.b>=p.g*.93:
				var v := smoothstep(.07,.42,p.v)
				img.set_pixel(x,y,Color(.90*v,.84*v,minf(1.,1.14*v),p.a))
	# Restrict eye light to the ink inside the visible eye in each view.
	var eyes := {
		"reference":[Rect2i(584,243,23,35)],
		"idle":[Rect2i(253,149,17,17),Rect2i(716,135,14,17),Rect2i(1132,139,12,17)],
		"rifle":[Rect2i(191,149,17,17),Rect2i(627,141,13,17),Rect2i(1061,150,10,17)],
		"run":[Rect2i(199,166,14,16),Rect2i(704,162,15,17),Rect2i(1182,172,10,17)],
		"camera":[Rect2i(211,143,15,16),Rect2i(659,141,15,16),Rect2i(1114,143,10,17)],
		"crouch":[Rect2i(208,192,18,22),Rect2i(714,192,16,22),Rect2i(1171,192,12,21)]
	}
	for rect in eyes[pose]:
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				if img.get_pixel(x,y).v<.13: img.set_pixel(x,y,Color("fcf4ff"))
