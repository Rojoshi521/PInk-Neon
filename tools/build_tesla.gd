extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("tesla","_storm",_storm,false,"trio")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		key_exterior(img,PackedVector2Array([Vector2(386,672),Vector2(762,741),Vector2(211,385),Vector2(877,460),Vector2(336,315)]))
	else:
		# Reject the soft matte outside the inked silhouette.
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a<.79: img.set_pixel(x,y,Color.TRANSPARENT)

func _storm(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.12: continue
			if p.r>.18 and p.r>p.g*2.25 and p.r>p.b*1.38:
				img.set_pixel(x,y,Color(.61*p.r,.27*p.r,p.r,p.a))
			elif p.b>.5 and p.g>p.r*1.6 and p.b>p.r*1.6:
				img.set_pixel(x,y,Color(.31*p.b,.87*p.g,1.,p.a))
