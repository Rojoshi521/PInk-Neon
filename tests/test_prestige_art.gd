extends SceneTree
func _initialize(): call_deferred("_go")
func _go():
	var run=root.get_node("Run")
	var db=load("res://scripts/run/prestige_db.gd")
	RenderingServer.set_default_clear_color(Color("121021"))
	var actors=[]
	for h in db.PATHS:
		for id in db.PATHS[h]:
			var a=load("res://scripts/run/prestige_menu.gd").Model.new()
			a.sprite_frames=load(run.CHARACTERS[h].frames)
			var i=actors.size()
			a.position=Vector2(160+320*(i%6),310+352*(i/6))
			a.offset=Vector2(0,-210)
			a.scale=Vector2.ONE*.57
			a.play("idle_s")
			root.add_child(a)
			a.sprite=a
			a.build={"prestige":id,"transcendent":false}
			a.add_child(a.rig)
			a.rig.scale=Vector2.ONE*2
			a.rig.configure(h,a.sprite_frames)
			a.rig.step(a,0.,"idle",Vector2.DOWN,-1.)
			var artist = a.rig.illustration
			for rank in [true,false]:
				a.build.transcendent = rank
				a.rig.step(a,0.,"idle",Vector2.DOWN,-1.)
				assert(artist.ascended==rank)
				for key in artist.panels:
					assert(artist.texture(key)==artist.art.get_frame_texture(key+artist.alternate,0),id+" "+key)
				if id=="queen":
					a.rig.step(a,0.,"idle",Vector2(1,1).normalized(),-1.)
					assert(artist.pose()=="idle")
			var form=a.rig.costume
			actors.append(a)
			var l=Label.new()
			root.add_child(l)
			l.position=a.position+Vector2(-150,6)
			l.size=Vector2(300,30)
			l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			l.text=db.FORMS[id][0].to_upper()
			l.add_theme_font_override("font",load("res://scripts/metro_ui.gd").font())
			l.add_theme_font_size_override("font_size",19)
			l.modulate=form.neon
	await process_frame
	for i in 30:
		for a in actors: a.rig.step(a,.016,"idle",Vector2.DOWN,-1.)
		await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/Prestiges.png")
	print("Rendered ",actors.size()," paths")
	quit()
