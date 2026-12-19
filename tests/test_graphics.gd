extends SceneTree
const Graphics = preload("res://scripts/graphics.gd")
var failed := 0

func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		push_error(note)
		failed += 1


func _run():
	var settings = root.get_node("Settings")
	settings.loading = true
	root.get_node("MenuAudio").silent_simulation = true
	var panel = load("res://scenes/options_panel.tscn").instantiate()
	root.add_child(panel)
	current_scene = panel
	panel.open()
	await process_frame
	check(panel.graphics_button.visible and panel.graphics_button.size.y>20,"Missing Graphics button")
	panel.graphics_button.pressed.emit()
	await process_frame
	check(panel.graphics.visible and not panel.sound.visible and panel.graphics.get_rect().end.y<=1080,"Graphics page")
	var selected := {}
	var levels := {"kick_strength":35,"hitstop":0,"hit_flash":70}
	for key in levels:
		var slider = panel.graphics.find_child(key,true,false)
		slider.value = levels[key]
		check(settings.get(key)==levels[key] and slider.is_visible_in_tree(),"Feedback slider "+key)
	var row := 0
	for key in Graphics.TITLES:
		for level in 3:
			panel.quality_buttons[key][level].pressed.emit()
			check(Graphics.level(key)==level, "Did not apply "+key)
		selected[key] = (row+2)%3
		panel.quality_buttons[key][selected[key]].pressed.emit()
		row += 1
	if "--preview" in OS.get_cmdline_user_args():
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/graphics.png")
	var path := "res://tests/results/quality.cfg"
	settings.loading = false
	settings.save(path)
	settings.loading = true
	for key in levels: settings.set(key,100)
	for key in Graphics.TITLES:
		Graphics.set_level(key,1)
	settings.load_settings(path)
	settings.loading = true
	for key in selected:
		check(Graphics.level(key)==selected[key],"Setting did not round trip "+key)
	for key in levels:
		check(settings.get(key)==levels[key],"Feedback did not round trip "+key)
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	panel._unhandled_input(escape)
	check(not panel.graphics.visible and panel.graphics_button.has_focus(),"Escape did not restore focus")
	panel.close()
	panel.queue_free()
	await process_frame
	print("Graphics controls, persistence and focus failures ",failed)
	quit(int(failed>0))
