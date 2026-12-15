extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("shogun","_crimson",_crimson,false,"volt")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference": key_exterior(img)
	if pose=="crouch":
		# Offset neighbors so the profile ponytail and diagonal hilts never share a cell.
		for part in [Rect2i(20,0,429,724),Rect2i(873,0,440,350),Rect2i(902,350,411,374)]:
			var panel := img.get_region(part)
			img.fill_rect(part,Color.TRANSPARENT)
			var dx := -15 if part.position.x==20 else 22
			img.blit_rect(panel,Rect2i(Vector2i.ZERO,part.size),part.position+Vector2i(dx,0))

func _crimson(img: Image,_pose: String):
	# Only green-dominant pixels belong to the enamel, cloth and luminous accents.
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.12 or p.g<=maxf(p.r*1.025,p.b*1.12): continue
			var v := p.g
			img.set_pixel(x,y,Color(minf(1.,v*1.55),v*.12,v*.31,p.a))
