extends SceneTree
## Compare the same rigs that run in combat against the original enemies.
## Run with a graphics driver and --script res://tests/preview_street_rigs.gd
const Catalog = preload("res://scripts/run/difficulty.gd")
const Human = preload("res://scripts/streets/human_rig.gd")
const ROWS := [
	["h1","bouncer","butcher","ruffian","graffiti_artist","skater"],
	["techie","courier","paramedic","billionaire","gambler","magician"],
	["gearhead","welder","tax_collector","clipper","traffic_controller","locksmith"],
	["blind_seer","conductor","marionettist","overseer","undertaker","chemist"]]
const ICE := Color("6dede0")
const PINK := Color("ff539a")
const INK := Color("111023")
var world := Node2D.new()
var cast := []
var names := []
var mode := "s"

func _initialize():
	call_deferred("_render")


func _render():
	var view := SubViewport.new()
	view.size = Vector2i(3480,2592)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform = Transform2D(0,Vector2.ONE*2,0,Vector2.ZERO)
	view.add_child(world)
	world.draw.connect(_background)
	for row in ROWS:
		for id in row:
			var actor = load(Catalog.ENEMY_SCENES[id]).instantiate()
			actor.process_mode = Node.PROCESS_MODE_DISABLED
			world.add_child(actor)
			actor.nameplate.hide()
			actor.remove_from_group("npc")
			actor.position = Vector2(195+270*(cast.size()%6),343+299*(cast.size()/6))
			if actor.sprite is Human:
				actor.effects.hide()
				for doll in actor.moves.dolls: doll.hide()
			cast.append(actor)
			names.append("Henchman 1" if id=="h1" else actor.display_name)
	for direction in ["s","se","e","ne","n","windup","active","walk"]:
		mode = direction
		for actor in cast:
			actor.facing = "se" if mode in ["windup","active","walk"] else mode
			actor.anim_action = "idle"
			if actor.sprite is Human:
				actor.action = mode if mode in ["windup","active"] else ""
				actor.elapsed = .065 if mode=="active" else actor.windup*.93
				if mode=="active" and actor.kind=="butcher": actor.elapsed=.58
				if mode=="walk": actor.velocity=Vector2(180,136)
			actor._update_animation(.14 if mode=="walk" else 0.)
			actor.sprite.pause()
		world.queue_redraw()
		for i in 2: await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var path := "res://tests/results/StreetRigs_"+mode
		frame.save_png(path+".png")
		frame.resize(1740,1296,Image.INTERPOLATE_LANCZOS)
		frame.save_png(path+"_small.png")
	quit()


func _background():
	var font := ThemeDB.fallback_font
	world.draw_rect(Rect2(0,0,1740,1296),INK)
	world.draw_string(font,Vector2(35,56),"PINK NEON",0,-1,34,PINK)
	world.draw_string(font,Vector2(275,56),"STREET ROSTER    /    "+("SOUTH" if mode=="s" else mode.to_upper()),0,-1,29,Color.WHITE)
	world.draw_string(font,Vector2(1150,54),"ORIGINAL",0,-1,22,ICE)
	world.draw_string(font,Vector2(1310,54),"REVISED",0,-1,22,PINK)
	world.draw_string(font,Vector2(1460,54),"50 PX PER TICK",0,-1,21,Color("b8afce"))
	for i in cast.size():
		var p: Vector2 = cast[i].position
		var tint := PINK if cast[i].sprite is Human else ICE
		world.draw_rect(Rect2(p-Vector2(134,245),Vector2(268,293)),Color("1d1d35" if (i/3)%2==0 else "19192f"))
		for step in range(0,201,50):
			world.draw_line(p+Vector2(-134,-step),p+Vector2(134,-step),Color("64637b" if step==0 else "35354b"))
			if i%6==0:
				world.draw_string(font,p+Vector2(-189,5-step),str(step),HORIZONTAL_ALIGNMENT_RIGHT,44,15,Color("b2b1d1"))
		world.draw_dashed_line(p+Vector2(-134,-106),p+Vector2(134,-106),Color("556686"),.8,6.)
		world.draw_string(font,p+Vector2(-134,35),names[i],HORIZONTAL_ALIGNMENT_CENTER,268,21,tint)
