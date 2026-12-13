extends SceneTree

const CLIPS := ["idle","walk","flight","bite","mortar","sweep","breath","dive","nest","siphon","meltdown","defeat"]
const LABELS := ["IDLE","STRIDE","FLIGHT","PLASMA BITE","NEON MORTAR","TAIL SWEEP","SPECTRUM BREATH","SONIC DIVE","CRYSTAL NEST","POWER SIPHON","REACTOR MELTDOWN","DEFEAT"]
const TIMES := [23,34,31,25,56,33,107,90,50,50,114,33]
var clip := 0

func _initialize():
	call_deferred("_run")

func _run():
	root.content_scale_size = Vector2i(960,480)
	RenderingServer.set_default_clear_color(Color("101021"))
	var stage := Node2D.new()
	root.add_child(stage)
	var boss := preload("res://scenes/characters/rgb01.tscn").instantiate()
	stage.add_child(boss)
	boss.set_process(false)
	boss.scale = Vector2.ONE*.88
	var hud := Node2D.new()
	root.add_child(hud)
	stage.draw.connect(func():
		var font := ThemeDB.fallback_font
		stage.draw_string(font,Vector2(37,42),"PINK NEON    /    RGB-01",HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("ff62ae"))
		stage.draw_string(font,Vector2(37,42),"BOSS    /    03",HORIZONTAL_ALIGNMENT_RIGHT,885,16,Color("59eef2"))
		for i in range(-8,12):
			for s in [-1,1]:
				stage.draw_line(Vector2(i*113,64),Vector2(i*113+678*s,418),Color("1f2238"),1,true)
	)
	hud.draw.connect(func():
		var font := ThemeDB.fallback_font
		hud.draw_rect(Rect2(0,425,960,55),Color("151527"))
		var color: Color = boss.SPECTRUM[clip%5]
		hud.draw_string(font,Vector2(0,460),LABELS[clip],HORIZONTAL_ALIGNMENT_CENTER,960,18,color)
	)
	var file := FileAccess.open("res://tests/results/rgb01.stream",FileAccess.WRITE)
	var index := 0
	for j in CLIPS.size():
		clip = j
		hud.queue_redraw()
		boss.play_action(CLIPS[j],"s" if j in [0,8] else "e" if j in [4,6,7] else "se")
		for k in TIMES[j]:
			boss.scale = Vector2.ONE*.87
			boss.position = Vector2(480,331)
			if j == 1:
				boss.position += Vector2(3,1)*(k-33)
			if j in [2,7]:
				boss.position.y = 361
				boss.scale = Vector2.ONE*.78
			if j == 7:
				var t: float = (k%30)/30.
				boss.facing = "w" if k >= 30 and k < 60 else "e"
				boss.position.x += (smoothstep(.22,.84,t)-.5)*(512 if boss.facing == "e" else -512)
			if j in [4,6]:
				boss.position = Vector2(311,292)
				boss.scale = Vector2.ONE*.76
			if j in [8,10]:
				boss.position.y = 277
				boss.scale = Vector2.ONE*.72
			if j == 9:
				boss.position.x = 558
			if j == 10 and k == 100:
				boss.elapsed = 5.4
			boss._process(.04)
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if index in [6,38,74,96,143,186,277,324,427,466,545,630]:
				frame.save_jpg("res://tests/results/rgb01%d.jpg" % index,.97)
			frame.convert(Image.FORMAT_RGB8)
			var bytes := frame.save_webp_to_buffer(true,.72)
			file.store_32(bytes.size())
			file.store_buffer(bytes)
			index += 1
	file.close()
	quit()
