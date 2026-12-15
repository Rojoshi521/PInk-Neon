extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("phantom","_specter",_phase)

# Small eye windows belong to the front, three-quarter and profile drawings.
const EYES := {
	"reference":[[620,358],[708,359]],
	"idle":[[245,249],[291,249],[700,242],[733,241],[1144,246]],
	"pistol":[[231,249],[273,249],[661,249],[695,249],[1102,249]],
	"rifle":[[240,248],[281,248],[682,249],[711,249],[1124,249]],
	"run":[[243,254],[284,254],[706,251],[741,251],[1158,248]],
	"crouch":[[246,335],[291,335],[714,334],[745,333],[1145,335]]
}

func _phase(img: Image,pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.15: continue
			if p.r>p.g*1.8 and p.b>p.g*1.5 and p.b>p.r*.29 and p.r>.18:
				img.set_pixel(x,y,Color(.18*p.r,p.r*.95,p.r,p.a))
			elif p.v-minf(p.r,minf(p.g,p.b))<.12 and p.v>.06:
				img.set_pixel(x,y,Color(p.r*.68,p.g*1.22,p.b*1.52,p.a))
	var size := 2.3 if pose=="reference" else 1.
	for eye in EYES[pose]:
		for y in range(-int(11*size),int(11*size)):
			for x in range(-int(6*size),int(6*size)):
				var pos := Vector2i(eye[0]+x,eye[1]+y)
				var col := img.get_pixelv(pos)
				if col.v<.25:
					img.set_pixelv(pos,Color("acffff") if abs(x)<4*size else Color("23dfef"))
