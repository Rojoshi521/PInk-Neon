extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("glitch","_fatal",_fatal,false,"trio")

func _prepare(_frames: SpriteFrames,img: Image,pose: String):
	if pose=="reference":
		key_exterior(img,PackedVector2Array([Vector2(443,55),Vector2(745,355),Vector2(678,364)]))
		return
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x,y).a<.85: img.set_pixel(x,y,Color.TRANSPARENT)

# Only light the black eye strokes inside the face, keeping the brows and hair.
const EYES := {
	"reference":[[595,266,11,21],[657,271,6,19]],
	"idle":[[208,156,6,11],[253,156,5,10],[696,154,5,11],[728,155,3,10],[1130,156,4,11]],
	"rifle":[[194,169,6,10],[238,169,5,10],[665,169,5,10],[695,170,3,10],[1109,164,4,10]],
	"run":[[223,183,6,10],[269,183,5,10],[704,179,5,9],[734,179,3,9],[1161,177,4,10]],
	"seal":[[210,174,5,10],[254,174,5,10],[691,172,5,10],[722,174,3,10],[1135,170,4,10]],
	"crouch":[[234,274,6,10],[283,274,5,10],[713,263,5,11],[749,265,3,10],[1184,248,4,10]]
}

func _fatal(img: Image,pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.2 or p.v<.14 or p.b<=p.g*1.2 or p.b<p.r*.78: continue
			var hue := Color("ff238e") if p.r>p.b*.94 or (p.v>.58 and p.s>.72 and p.r>p.b*.53) else Color("16edff")
			img.set_pixel(x,y,Color("100e32").lerp(hue,smoothstep(.07,.77,p.v)).lightened(.24*smoothstep(.77,1.,p.v)))
	for i in EYES[pose].size():
		var eye = EYES[pose][i]
		for x in range(eye[0]-eye[2],eye[0]+eye[2]):
			for y in range(eye[1]-eye[3],eye[1]+eye[3]):
				var p := img.get_pixel(x,y)
				if p.a>.9 and p.v<.14:
					img.set_pixel(x,y,Color("5fffff") if i%2==0 else Color("ff29bf"))
