extends SceneTree
const Gear = preload("res://scripts/run/equipment_db.gd")


func _initialize():
	call_deferred("_run")


func capture(file: String):
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/"+file+".png")


func click(point: Vector2):
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _run():
	var run = root.get_node("Run")
	root.get_node("Settings").loading = true
	root.get_node("Settings").menu_music = false
	root.get_node("MenuAudio").silent_simulation = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var menu = current_scene
	await create_timer(.9).timeout
	# Open on a cold launch, before loading any play scene.
	for i in 3:
		click(menu.get_global_transform()*menu.ITEMS[2].rect.get_center())
		await process_frame
		var guide = menu.guide
		assert(guide and guide.entries.size()==6)
		for j in 6:
			guide._select(j)
			var id = guide.entries[j].id
			var body = guide.detail.get_child(-1)
			for item in Gear.STARTERS[id]:
				assert(body.text.contains(Gear.get_eq(item).name))
		guide._select(1)
		await process_frame
		if i==0: await capture("Snapshot-Mechanics")
		var slot = guide.detail.get_child(-2).get_child(1)
		click(slot.get_global_transform()*(slot.size*.5))
		await process_frame
		assert(guide.category==5 and guide.entries[guide.index].id=="stasis_projector")
		guide.search.text_changed.emit("Snapshot")
		assert(guide.entries.size()==3)
		guide.closed.emit()
		await process_frame
		assert(not menu.busy and not menu.guide)
	var seen := {}
	for hero in run.CHARACTERS:
		var kit: Array = Gear.STARTERS[hero]
		assert(kit.size()==3)
		menu.roster.focus_seat(hero)
		await process_frame
		if hero=="photographer": await capture("Snapshot-Hover")
		for i in 3:
			var id = kit[i]
			assert(not seen.has(id) and not Gear.get_eq(id).is_empty())
			seen[id] = true
			var icon = menu.roster.preview.gear.get_child(i).get_child(0)
			assert(icon.item_id==id)
			run.new_run(hero)
			var screen = load("res://scripts/run/loadout_screen.gd").new()
			root.add_child(screen)
			await process_frame
			var a = screen.get_child(0)
			assert(a.kind=="augment" and a.choices.size()==3)
			a.choose(0)
			await process_frame
			var picker = screen.get_child(-1)
			assert(picker.kind=="equipment" and picker.choices==kit)
			if hero=="photographer" and i==0:
				await create_timer(.5).timeout
				await capture("Snapshot-Equipment")
			picker.choose(i)
			await process_frame
			assert(run.loadout_done and run.equipment==id and not paused)
	assert(seen.size()==Gear.EQUIPMENT.size())
	print("Cold menu, repeated guide visits, gadget links, previews and 18 starting picks passed")
	quit()
