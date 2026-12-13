extends SceneTree

const CLIPS := ["idle","walk","vinyl","pulse","lasers","bass","spotlight","mirror","blackout","defeat"]
const LABELS := ["IDLE","STRIDE","VINYL SLICE","PRISMATIC PULSE","LASER LIGHT SHOW","BASS DROP","SPOTLIGHT","MIRROR MIX","BLACKOUT","DEFEAT"]
const TIMES := [25,35,45,34,78,65,69,68,88,38]
var clip := 0

func _initialize():
	call_deferred("_run")

func _run():
	root.content_scale_size = Vector2i(960,480)
	RenderingServer.set_default_clear_color(Color("101021"))
	var stage := Node2D.new()
	root.add_child(stage)
	var boss := preload("res://scenes/characters/prism.tscn").instantiate()
	stage.add_child(boss)
	boss.set_process(false)
	boss.scale = Vector2.ONE*1.03
	var hud := Node2D.new()
	root.add_child(hud)
	stage.draw.connect(func():
		var font := ThemeDB.fallback_font
		stage.draw_string(font,Vector2(37,42),"PINK NEON    /    DJ PRISM",HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("ff62ae"))
		stage.draw_string(font,Vector2(37,42),"BOSS    /    02",HORIZONTAL_ALIGNMENT_RIGHT,885,16,Color("59eef2"))
		for i in range(-8,12):
			for s in [-1,1]:
				stage.draw_line(Vector2(i*113,64),Vector2(i*113+678*s,418),Color("1f2238"),1,true)
	)
	hud.draw.connect(func():
		var font := ThemeDB.fallback_font
		hud.draw_rect(Rect2(0,425,960,55),Color("151527"))
		var color: Color = boss.COLORS[clip%3]
		hud.draw_string(font,Vector2(0,460),LABELS[clip],HORIZONTAL_ALIGNMENT_CENTER,960,18,color)
	)
	var file := FileAccess.open("res://tests/results/prism.stream",FileAccess.WRITE)
	var index := 0
	for j in CLIPS.size():
		clip = j
		hud.queue_redraw()
		boss.play_action(CLIPS[j],"s" if j in [0,4,5,7,8] else "se")
		for k in TIMES[j]:
			boss.scale = Vector2.ONE*(.87 if j in [4,5,6,8] else 1.)
			boss.position = Vector2(480,333)
			if j == 1:
				boss.position += Vector2(2,.75)*(k-34)
			if j in [2,3,6]:
				boss.position = Vector2(355,288 if j == 6 else 336)
			if j in [4,5,8]:
				boss.position.y = 258
			if j == 6 and k == 32:
				boss.elapsed = 2.94
			if j == 8:
				stage.self_modulate = Color.WHITE.lerp(Color("443451"),boss.dark)
			else:
				stage.self_modulate = Color.WHITE
			boss._process(.04)
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if index in [6,45,88,122,180,250,328,384,456,526]:
				frame.save_jpg("res://tests/results/prism%d.jpg" % index,.97)
			frame.convert(Image.FORMAT_RGB8)
			var bytes := frame.save_webp_to_buffer(true,.80)
			file.store_32(bytes.size())
			file.store_buffer(bytes)
			index += 1
	file.close()
	quit()
