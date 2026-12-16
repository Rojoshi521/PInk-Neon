extends SceneTree
func _initialize(): call_deferred("_go")
var recording: FileAccess

func _record(count: int):
	for i in count:
		await process_frame
		if i%3: continue
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.resize(960,540,Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		var data := image.save_webp_to_buffer(true,.87)
		recording.store_32(data.size())
		recording.store_buffer(data)

func _go():
	var run=root.get_node("Run")
	var menu=load("res://scripts/run/prestige_menu.gd")
	run.new_run("volt")
	run.augments=["blink"]
	run.equipment="extraction_beacon"
	run.loadout_done=true
	root.get_node("MenuAudio").silent_simulation=true
	var m=menu.new()
	m.hero="volt"
	root.add_child(m)
	if "--record" in OS.get_cmdline_user_args():
		recording = FileAccess.open("res://tests/results/prestige_frames.bin",FileAccess.WRITE)
	for j in 6:
		for k in 12: await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/results/Paths-"+m.hero+".png")
		if recording:
			m._highlight(j%3)
			await _record(129)
		for i in 3:
			var click := InputEventMouseButton.new()
			click.position = m.cards[i].get_global_transform()*(m.cards[i].size*.5)
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			root.push_input(click,true)
			click.pressed = false
			root.push_input(click,true)
			await process_frame
			assert(m.details and m.details.form==m.DB.PATHS[m.hero][i])
			var id = m.details.form
			for stat in m.DB.FORMS[id][5]:
				assert(stat in m.details.NOTES)
				assert(is_equal_approx(m.DB.bonus(id,stat,true),m.DB.FORMS[id][5][stat]*1.25))
			if DisplayServer.get_name()!="headless" and id in ["deadeye","juggernaut","master","phantom"]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/results/Prestige-"+id+".png")
			m._browse(1)
			assert(m.details.form==m.DB.PATHS[m.hero][(i+1)%3])
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			root.push_input(escape,true)
			await process_frame
			assert(not m.details and m.cards[i].visible and run.prestige=="")
		m._browse(1)
	assert(m.DB.format_bonus("crit",m.DB.bonus("deadeye","crit",true))=="+18.75%")
	assert(m.DB.format_bonus("armor",m.DB.bonus("juggernaut","armor",true))=="+25")
	assert(m.DB.format_bonus("dash_cd",m.DB.bonus("phantom","dash_cd",true))=="-27.5%")
	m._finish()
	await process_frame
	assert(run.prestige=="" and not paused)
	var p=load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.position=Vector2(960,640)
	m=menu.new()
	m.hero=run.character
	m.reward=true
	root.add_child(m)
	m._highlight(0)
	if recording: await _record(54)
	for i in (2 if recording else 56): await process_frame
	assert(paused)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/Choose-Prestige.png")
	m.choose(0)
	if recording: await _record(69)
	await m.closed
	if recording: recording.close()
	await process_frame
	await process_frame
	assert(not paused and run.prestige=="shogun")
	assert(p.motion.costume.form=="shogun")
	assert(not run.choose_prestige("dragon"))
	p.queue_free()
	await process_frame
	run.new_run("protagonist")
	assert(run.prestige=="" and not run.choose_prestige("shogun"))
	assert(run.choose_prestige("deadeye") and not run.transcendent)
	run.add_chips(["gunsmith","gunsmith","gunsmith","marksman","marksman","marksman","technician","technician","technician","capacitor","capacitor","capacitor"])
	assert(run.transcendent)
	run.new_run("hotwire")
	assert(not run.transcendent and run.prestige=="")
	print("Gallery and transformation passed")
	quit()
