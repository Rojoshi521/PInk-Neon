extends SceneTree
## Run with a renderer. Capture the built cells at two points in their cycles.
const CB = preload("res://scripts/map/cell_builder.gd")
const Boss = CB.CellDB.BossCells
const ORDER := ["rampage","prism","rgb01","pinch","madame_static","crescendo","sold_out","rummage","toxolotl","zero"]
const DEST := "res://tests/results/"


func _initialize():
	call_deferred("_run")


func _run():
	var districts = load("res://scripts/run/districts.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	RenderingServer.set_default_clear_color(Color("0b0b1b"))
	var view := SubViewport.new()
	view.size = Vector2i(1600,1240)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.world_2d = World2D.new()
	root.add_child(view)
	view.canvas_transform = Transform2D(0,Vector2.ONE*.51,0,Vector2(800,450))
	var atlas := Image.create_empty(2160,1674,false,Image.FORMAT_RGBA8)
	for i in ORDER.size():
		var id: String = ORDER[i]
		var cell: Dictionary = districts.Field.cell(id,districts.DATA[id]) if id=="zero" else Boss.make(id)
		var built := CB.build(cell)
		view.add_child(built)
		var stage = built.get_node("Stage")
		var label := CanvasLayer.new()
		built.add_child(label)
		var title := "The Architect" if id=="zero" else String(Boss.SPECS[id][0])
		var venue := "District 00" if id=="zero" else String(Boss.SPECS[id][1])
		_caption(label,title,48,66,Color("fff2ea"))
		_caption(label,venue.to_upper(),36,134,stage.LIGHTS[id][0])
		if id=="zero":
			var rig := preload("res://scripts/architect_rig.gd").new()
			built.add_child(rig)
			rig.position = CB.tile_pos(2.35,4.65)
			rig.pose("idle",.5,false,0.,.1)
		else:
			Boss.preview(cell,built)
		for frame in 2:
			for j in 3: await process_frame
			await RenderingServer.frame_post_draw
			var picture := view.get_texture().get_image()
			if frame==0:
				picture.save_png(DEST+"arena_"+id+".png")
				if i<9:
					picture.convert(atlas.get_format())
					picture.resize(720,558,Image.INTERPOLATE_LANCZOS)
					atlas.blit_rect(picture,Rect2i(0,0,720,558),Vector2i(i%3*720,i/3*558))
			else:
				picture.save_png(DEST+"arena_"+id+"_motion.png")
			if frame==0: stage._process(.9)
		built.free()
	atlas.save_png(DEST+"arena_gallery.png")
	quit()


func _caption(layer: CanvasLayer, text: String, size: int, y: int, hue: Color):
	var caption := Label.new()
	caption.text = text
	caption.position = Vector2(64,y)
	caption.add_theme_font_size_override("font_size",size)
	caption.add_theme_color_override("font_color",hue)
	layer.add_child(caption)
