extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("shinobi","_emperor",_emperor,false,"volt")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		# Also clear the enclosed background between each arm and the sash.
		key_exterior(img,PackedVector2Array([Vector2(480,718),Vector2(751,765)]))
	if pose=="run":
		# The profile boot sits beneath the previous panel's hair.
		# Move the complete diagonal pose into the gap to its left.
		for part in [Rect2i(425,0,407,490),Rect2i(425,490,356,224)]:
			var piece := img.get_region(part)
			img.fill_rect(part,Color.TRANSPARENT)
			img.blit_rect(piece,Rect2i(Vector2i.ZERO,part.size),part.position-Vector2i(31,0))

func _emperor(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.1: continue
			if p.g>p.r*1.04 and p.g>p.b*1.22:
				img.set_pixel(x,y,Color(p.g*.8,p.g*.39,p.g,p.a))
			elif p.b>p.g*1.45 and p.b>p.r:
				img.set_pixel(x,y,Color(p.b*.7,p.b*.54,minf(1.,p.b*1.35),p.a))
			elif p.v<.48 and p.s<.33:
				img.set_pixel(x,y,Color(p.r*1.04,p.g*1.11,p.b*1.53,p.a))
