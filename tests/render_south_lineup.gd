extends SceneTree
## Render the live south idle poses at a common scale, without running combat.
const ENEMIES := ["guard_h1","guard_h2","guard_h3","guard_h4","light_addict","overseer","mirror","lamplighter","chemist","rusher", "blind_seer", "clipper", "inventor",
	"hacker","techie","mercenary","celebrity","billionaire","hermit","ruffian","shinobi", "gearhead", "contractor", "surge", "brute", "wretch", "rat", "ferret", "cat", "pigeon", "toad", "crab", "moth"]
const PINK := Color("ff539e")
const PAPER := Color("fff7ff")
const STEP := 192  # Keep the 2x single-row render within 16384 pixels.


func _initialize():
	call_deferred("_run")


func _run():
	var regular_count: int = root.get_node("Run").CHARACTERS.size()+ENEMIES.size()
	var slots := regular_count+6 # bosses take two spaces each
	var wrap := ceili(slots*.5)
	for cols in [wrap,regular_count]:
		var view := SubViewport.new()
		var dims := Vector2i(64+STEP*(cols if cols == wrap else slots),91+344*ceili(float(regular_count)/cols)+68)
		view.size = dims*2
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		view.canvas_transform = Transform2D(0,Vector2.ONE*2,0,Vector2.ZERO)
		var stage := Node2D.new()
		view.add_child(stage)
		var actors := []
		var names := []
		var run = root.get_node("Run")
		for hero in run.CHARACTERS.values():
			var sprite := AnimatedSprite2D.new()
			sprite.offset = Vector2(0,-210)
			sprite.scale = Vector2(.4,.4)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sprite.sprite_frames = load(hero.frames)
			sprite.animation = "idle_s"
			sprite.frame = 0
			stage.add_child(sprite)
			actors.append(sprite)
			names.append(hero.name)
		for id in ENEMIES:
			var npc = load("res://scenes/characters/"+id+".tscn").instantiate()
			stage.add_child(npc)
			npc.process_mode = Node.PROCESS_MODE_DISABLED
			npc.nameplate.hide()
			npc.facing = "s"
			npc.anim_action = "idle"
			npc._update_animation(0)
			npc.sprite.pause()
			actors.append(npc)
			names.append("Henchman "+id.right(1) if id.begins_with("guard") else npc.display_name)
		for i in actors.size():
			actors[i].position = Vector2(32+STEP*(.5+i%cols),352+344*floori(float(i)/cols)+(68 if i >= cols or cols == regular_count else 0))
		var boss := preload("res://scenes/characters/rampage.tscn").instantiate()
		stage.add_child(boss)
		boss.process_mode = Node.PROCESS_MODE_DISABLED
		boss.position = Vector2(32+STEP*(regular_count-cols+1 if cols == wrap else regular_count+1),actors.back().position.y)
		actors.append(boss)
		names.append("Rampage")
		var prism := preload("res://scenes/characters/prism.tscn").instantiate()
		stage.add_child(prism)
		prism.process_mode = Node.PROCESS_MODE_DISABLED
		prism.position = boss.position+Vector2(STEP*2,0)
		actors.append(prism)
		names.append("DJ Prism")
		var rgb := preload("res://scenes/characters/rgb01.tscn").instantiate()
		stage.add_child(rgb)
		rgb.process_mode = Node.PROCESS_MODE_DISABLED
		rgb.position = prism.position+Vector2(STEP*2,0)
		actors.append(rgb)
		names.append("RGB-01")
		var captions := Node2D.new()
		stage.add_child(captions)
		captions.draw.connect(func():
			for i in actors.size():
				var pos: Vector2 = actors[i].position
				var width := STEP*2 if actors[i] in [boss,prism,rgb] else STEP
				captions.draw_string(ThemeDB.fallback_font,pos+Vector2(-width*.5,39),names[i],HORIZONTAL_ALIGNMENT_CENTER,width,20,PAPER)
		)
		stage.draw.connect(func():
			var font := ThemeDB.fallback_font
			stage.draw_rect(Rect2(Vector2.ZERO,dims),Color("101022"))
			stage.draw_string(font,Vector2(41,51),"PINK NEON",HORIZONTAL_ALIGNMENT_LEFT,-1,29,PINK)
			stage.draw_string(font,Vector2(224,51)," /   CHARACTER LINEUP",HORIZONTAL_ALIGNMENT_LEFT,-1,25,PAPER)
			stage.draw_string(font,Vector2(0,48),"SOUTH   /   IDLE                 %d CHARACTERS" % actors.size(),HORIZONTAL_ALIGNMENT_RIGHT,dims.x-45,16,Color("aaaad0"))
			for i in actors.size():
				var pos: Vector2 = actors[i].position
				var width := STEP*2 if actors[i] in [boss,prism,rgb] else STEP
				var extra := 68 if pos.y == boss.position.y else 0
				var left := pos.x-width*.5
				var accent := Color("61e6ea") if i < 3 else PINK
				stage.draw_rect(Rect2(left+4,pos.y-278-extra,width-8,327+extra),Color("1c1c34"))
				stage.draw_rect(Rect2(left+4,pos.y-278-extra,width-8,3),accent)
				for j in range(0,251,50):
					stage.draw_line(Vector2(left+12,pos.y-j),Vector2(left+24,pos.y-j),Color("565574"),1)
				stage.draw_line(Vector2(left+4,pos.y),Vector2(left+width-4,pos.y),Color("555377"),1)
				if i < 3:
					stage.draw_set_transform(pos,0,Vector2(1,.4))
					stage.draw_circle(Vector2.ZERO,40,Color(0,0,0,.45))
					stage.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		)
		for i in 4:
			await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var path := "res://tests/results/south_lineup" + ("_wide" if cols == regular_count else "")
		frame.save_png(path+".png")
		if cols == wrap:
			frame.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
			frame.save_png(path+"_preview.png")
		view.queue_free()
		await process_frame
	quit()
