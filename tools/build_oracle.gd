extends "res://tools/build_illustrated.gd"

func _initialize():
	bake("oracle","_vision",_vision,false,"photographer")

# Preserve all three original lens housings, including their different perspectives.
func _prepare(frames: SpriteFrames,img: Image,pose: String):
	if pose!="reference": return
	frames.add_animation("drones")
	frames.add_animation("drones_vision")
	for region in [Rect2i(47,356,216,142),Rect2i(841,377,270,170),Rect2i(155,688,165,112)]:
		var drone := img.get_region(region)
		img.fill_rect(region,Color.TRANSPARENT)
		drone.fix_alpha_edges()
		for key in ["drones","drones_vision"]:
			if key=="drones_vision": _vision(drone,"drone")
			var tex := PortableCompressedTexture2D.new()
			tex.keep_compressed_buffer = true
			drone.generate_mipmaps()
			tex.create_from_image(drone,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			drone.clear_mipmaps()
			frames.add_frame(key,tex)

func _vision(img: Image,_pose: String):
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.a<.12: continue
			# Saturated orange cloth and enamel, excluding peach skin and brown locks.
			if p.r>.27 and p.g>p.r*.22 and p.g<p.r*.78 and p.b<p.r*.25:
				var aqua := Color(.08*p.r+p.b,p.r*.80+p.g*.27,p.r,p.a)
				img.set_pixel(x,y,p.lerp(aqua,1.-smoothstep(.13,.25,p.b/p.r)))
			elif p.v>.07 and p.s<.36:
				img.set_pixel(x,y,Color(p.r*.74,p.g*1.19,p.b*1.41,p.a))
