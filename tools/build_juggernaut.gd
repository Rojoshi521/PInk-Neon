extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("juggernaut","_colossus",_colossus,false,"trio")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		key_exterior(img,PackedVector2Array([Vector2(380,665),Vector2(759,724),Vector2(224,530),Vector2(870,549)]))

func _colossus(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15: continue
			if p.r>.52 and p.g>.36 and p.b<p.g*.45:
				img.set_pixel(x,y,Color(p.b*.8,p.r,p.g*.84,p.a))
			elif p.r>.18 and p.r>p.g*2.5 and p.r>p.b*1.6:
				var metal := Color(.18,.16,.21).lerp(Color(1.,.72,.18),smoothstep(.48,.91,p.r))
				img.set_pixel(x,y,Color(metal.r*p.r,metal.g*p.r,metal.b*p.r,p.a))
