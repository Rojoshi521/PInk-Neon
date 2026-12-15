extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("dragon","_eternal",_eternal,false,"volt")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		# Clear the background enclosed by the hands, tunic and tail. Keep white hair.
		key_exterior(img,PackedVector2Array([Vector2(480,718),Vector2(781,782),Vector2(450,880),Vector2(315,840)]))
	if pose=="crouch":
		# Leave room for mip filtering between the hand and adjacent hair.
		var region := Rect2i(438,0,429,724)
		var panel := img.get_region(region)
		img.fill_rect(region,Color.TRANSPARENT)
		img.blit_rect(panel,Rect2i(Vector2i.ZERO,region.size),region.position-Vector2i(16,0))

func _eternal(img: Image,pose: String):
	var horn_limit := 120 if pose=="reference" else 83
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15 or p.g<=maxf(p.r*1.02,p.b*1.1): continue
			var v := p.g
			if p.r>v*.45 and y<horn_limit:
				img.set_pixel(x,y,Color(v,v*.78,v*.21,p.a))
			elif p.r>v*.45:
				img.set_pixel(x,y,Color(.16*v,v,.98*v,p.a))
			else:
				img.set_pixel(x,y,Color(.06*v,v*.94,minf(1.,v*1.54),p.a))
