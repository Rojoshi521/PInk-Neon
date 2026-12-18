extends SceneTree
## Godot --path . --windowed --script res://tools/pack_mutations.gd
const Sprites = preload("res://scripts/map/mutation_sprites.gd")


func _initialize():
	call_deferred("_pack")


func _pack():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(3840,3072)
	viewport.transparent_bg = true
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var c := Node2D.new()
	viewport.add_child(c)
	var painter := Sprites.new()
	c.draw.connect(func():
		for i in Sprites.NAMES.size():
			for frame in 8:
				var corner := Vector2(i%2*8+frame,i/2)*Sprites.SIZE
				c.draw_set_transform(corner+Sprites.ORIGIN)
				painter.draw(c,Sprites.NAMES[i],frame))
	await RenderingServer.frame_post_draw
	var pixels := viewport.get_texture().get_image()
	var proof := Image.create_empty(1440,1024,false,Image.FORMAT_RGBA8)
	for frame in 8:
		if frame!=2 and "--frames" not in OS.get_cmdline_user_args(): continue
		proof.fill(Color("171329"))
		for i in Sprites.NAMES.size():
			var at := Vector2(i%2*8+frame,i/2)*Sprites.SIZE
			proof.blend_rect(pixels,Rect2i(at,Sprites.SIZE),Vector2i(Vector2(i%6,i/6)*Sprites.SIZE))
		if frame==2: proof.save_png("res://tests/results/mutation_sprites.png")
		if "--frames" in OS.get_cmdline_user_args():
			proof.save_png("res://tests/results/mutation_pose_%d.png"%frame)
	pixels.fix_alpha_edges()
	pixels.generate_mipmaps()
	var texture := ImageTexture.create_from_image(pixels)
	var error := ResourceSaver.save(texture,"res://art/terrain/mutations.res",ResourceSaver.FLAG_COMPRESS)
	print(Sprites.NAMES.size()," animations, ",Sprites.NAMES.size()*8," frames, save ",error)
	viewport.queue_free()
	await process_frame
	quit(error)
