extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("bulletstorm","_war",_ignite,true)

# Keep the hair and skin. Shift the red fabric and lit armor strips to hot orange.
func _ignite(img: Image,pose: String):
	var collar: int = {"reference":505,"idle":255,"pistol":249,"rifle":242,"run":277,"crouch":391,"left":0}[pose]
	for y in img.get_height():
		if pose=="left":
			collar = [130,461,791,1116,1452][mini(4,y/333)]
		if y<collar: continue
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.2: continue
			if p.r>.66 and p.b>.31 and p.g<.39:
				img.set_pixel(x,y,Color(1.,.28+p.g,.04,p.a))
			elif p.r>.22 and p.g<p.r*.38 and p.b<p.r*.45:
				img.set_pixel(x,y,Color(minf(1.,p.r*1.28),p.r*p.r*.57,.035,p.a))
