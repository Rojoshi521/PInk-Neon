extends SceneTree
## Render the actual idle artwork without normalizing individual heights.
const DB = preload("res://scripts/run/prestige_db.gd")
const STEP := 216
const ROW := 272
const PAPER := Color("f4f3ff")

func _initialize():
	call_deferred("_render")

func _render():
	var gallery = load("res://scripts/run/prestige_menu.gd")
	var roster = root.get_node("Run").CHARACTERS
	for wide in [false,true]:
		var cols := 24 if wide else 4
		var dims := Vector2i(80+STEP*cols,82+ROW*(24/cols))
		var view := SubViewport.new()
		view.size = dims*3
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		view.canvas_transform = Transform2D(0,Vector2.ONE*3,0,Vector2.ZERO)
		var stage := Node2D.new()
		view.add_child(stage)
		var names := []
		var accents := []
		var models := []
		for hero in DB.PATHS:
			var data = roster[hero]
			for id in [""]+DB.PATHS[hero]:
				var i := models.size()
				var actor = gallery.Model.new()
				actor.sprite_frames = load(data.frames)
				actor.animation = "idle_s"
				actor.frame = 0
				actor.scale = Vector2.ONE*.4
				actor.offset = Vector2(0,-210)
				actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				actor.position = Vector2(46+STEP*(i%cols+.5),302+ROW*(i/cols))
				actor.sprite = actor
				actor.build = {"prestige":id,"transcendent":false}
				stage.add_child(actor)
				actor.add_child(actor.rig)
				actor.rig.scale = Vector2.ONE*2
				actor.rig.configure(hero,actor.sprite_frames)
				actor.rig.step(actor,0.,"idle",Vector2.DOWN,-1.)
				assert(actor.rig.visible==(id!=""))
				if id!="": assert(actor.rig.illustration.view()==0)
				names.append(data.name if id=="" else DB.FORMS[id][0])
				accents.append(data.accent)
				models.append(actor)
		assert(models.size()==24)
		stage.draw.connect(func():
			var font := ThemeDB.fallback_font
			stage.draw_rect(Rect2(Vector2.ZERO,dims),Color("101022"))
			stage.draw_string(font,Vector2(26,41),"PINK NEON",0,-1,23,Color("ff539e"))
			stage.draw_string(font,Vector2(180,41)," /   CHARACTER LINEUP",0,-1,20,PAPER)
			stage.draw_string(font,Vector2(0,39),"SOUTH    /    IDLE      •      6 BASE   +   18 PRESTIGE",2,dims.x-27,14,Color("babbd7"))
			for i in models.size():
				var pos: Vector2 = models[i].position
				var x := pos.x-STEP*.5
				var accent: Color = accents[i]
				stage.draw_rect(Rect2(x,pos.y-238,STEP,ROW-6),Color("262640") if i%4==0 else Color("1b1b32"))
				stage.draw_rect(Rect2(x,pos.y-238,STEP,2),accent)
				for h in range(0,201,50):
					var y := pos.y-h
					stage.draw_line(Vector2(x,y),Vector2(x+STEP,y),Color("66648b") if h==0 else Color("373752"),1.)
					if i%cols==0:
						stage.draw_string(font,Vector2(1,y+4),str(h),2,37,11,Color("999bbd"))
				stage.draw_string(font,Vector2(x,pos.y+21),names[i].to_upper(),1,STEP,15,accent if i%4==0 else PAPER)
		)
		for tick in 4:
			await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var path := "res://tests/results/RosterSouth"
		assert(frame.save_png(path+("_wide" if wide else "")+".png")==OK)
		print("Rendered ",models.size()," south idles at ",frame.get_size())
		if not wide:
			frame.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
			frame.save_png(path+"_preview.png")
		view.queue_free()
		await process_frame
	quit()
