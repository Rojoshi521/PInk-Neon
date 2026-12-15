extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("meltdown","_nova",_nova,false,"trio")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		key_exterior(img,PackedVector2Array([Vector2(430,689),Vector2(756,650)]))
		# Clear the illustrated steam and embers so they can move independently.
		for rect in [Rect2i(140,102,144,165),Rect2i(145,255,83,34),Rect2i(805,150,150,141),Rect2i(861,286,65,37)]:
			img.fill_rect(rect,Color.TRANSPARENT)
	elif pose=="rifle":
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a<.82: img.set_pixel(x,y,Color.TRANSPARENT)

func _nova(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.r<.18 or p.a<.15: continue
			if p.r>p.g*2.3 and p.r>p.b*1.5:
				var hot := smoothstep(.35,1.,p.r)
				img.set_pixel(x,y,Color(p.r,p.r*(.47+.48*hot),p.r*(.08+.76*hot*hot),p.a))
			elif p.g>.45 and p.b<p.g*.45 and p.r>.82:
				img.set_pixel(x,y,Color(1.,.95,p.g*.9,p.a))
