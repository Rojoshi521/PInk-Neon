extends SceneTree

const CLIPS := ["idle","walk","slam","shield","overdrive","punch","defeat"]
const LABELS := ["IDLE","HEAVY STRIDE","GROUND SLAM","NEON BULWARK","OVERDRIVE","REACTOR PUNCH","DEFEAT"]
const TIMES := [30,48,37,60,50,54,32]
var clip := 0

func _initialize():
	call_deferred("_run")

func _run():
	root.content_scale_size = Vector2i(960,480)
	RenderingServer.set_default_clear_color(Color("101021"))
	var stage := Node2D.new()
	root.add_child(stage)
	var boss := preload("res://scenes/characters/rampage.tscn").instantiate()
	stage.add_child(boss)
	boss.set_process(false)
	boss.scale = Vector2.ONE*.88
	var hud := Node2D.new()
	root.add_child(hud)
	stage.draw.connect(func():
		var font := ThemeDB.fallback_font
		stage.draw_string(font,Vector2(37,42),"PINK NEON    /    RAMPAGE",HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("ff62ae"))
		stage.draw_string(font,Vector2(37,42),"BOSS    /    01",HORIZONTAL_ALIGNMENT_RIGHT,885,16,Color("59eef2"))
		for i in range(-8,12):
			for s in [-1,1]:
				stage.draw_line(Vector2(i*113,64),Vector2(i*113+678*s,418),Color("1f2238"),1,true)
	)
	hud.draw.connect(func():
		var font := ThemeDB.fallback_font
		hud.draw_rect(Rect2(0,425,960,55),Color("151527"))
		var color: Color = [Color.WHITE,Color.WHITE,Color("ff5298"),boss.BLUE,boss.ORANGE,boss.RED,Color.WHITE][clip]
		hud.draw_string(font,Vector2(0,460),LABELS[clip],HORIZONTAL_ALIGNMENT_CENTER,960,18,color)
	)
	var file := FileAccess.open("res://tests/results/rampage.stream",FileAccess.WRITE)
	var index := 0
	for j in CLIPS.size():
		clip = j
		hud.queue_redraw()
		boss.play_action(CLIPS[j],["s","se","se","se","e","se","se"][j])
		for k in TIMES[j]:
			boss.position = Vector2(460,348)
			if j == 1:
				boss.position += Vector2(2,.75)*(k-47)
			if j == 4:
				boss.position.x = 210+k*10
			boss._process(.04)
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if index in [6,42,94,90,96,135,195,250,256,305]:
				frame.save_jpg("res://tests/results/rampage%d.jpg" % index,.97)
			frame.convert(Image.FORMAT_RGB8)
			var bytes := frame.save_webp_to_buffer(true,.92)
			file.store_32(bytes.size())
			file.store_buffer(bytes)
			index += 1
	file.close()
	quit()
