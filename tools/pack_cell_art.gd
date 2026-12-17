extends SceneTree
## Run node tools/cell_art.js before baking the texture library.
func _initialize():
	var source = JSON.parse_string(FileAccess.get_file_as_string("res://tests/results/cell_art.json"))
	var library := Resource.new()
	for key in source:
		var record: Dictionary = source[key]
		var image := Image.new()
		if image.load_svg_from_string(record.svg)!=OK or image.is_empty():
			push_error("Unable to rasterize "+key)
			quit(1)
			return
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var texture := PortableCompressedTexture2D.new()
		texture.keep_compressed_buffer = true
		texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		var entry := {
			"texture": texture, "span": record.span,
			"anchor": Vector2(record.anchor[0],record.anchor[1]),
			"base": Vector2(record.base[0],record.base[1]),
		}
		if record.sign:
			var band: Array = record.sign
			entry.sign = Vector4(band[0],band[1],band[2],band[3])
		entry.layout = {}
		for part in record.layout:
			var poly := PackedVector2Array()
			for p in record.layout[part]:
				poly.append(Vector2(p[0],p[1]))
			entry.layout[part] = poly
		library.set_meta(key, entry)
	print("Packed ",source.size()," models")
	quit(ResourceSaver.save(library,"res://art/terrain/cell_art.res",ResourceSaver.FLAG_COMPRESS))
