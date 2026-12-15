extends SceneTree
const Aug = preload("res://scripts/run/augment_db.gd")


func _initialize():
	call_deferred("_run")


func _capture(file: String):
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/"+file+".png")


func _run():
	var run = root.get_node("Run")
	var offers = load("res://scripts/run/offer_picker.gd")
	root.get_node("Settings").loading = true
	root.get_node("Settings").menu_music = false
	root.get_node("MenuAudio").silent_simulation = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var menu = current_scene
	await create_timer(.9).timeout
	var seen := {}
	for hero in run.CHARACTERS:
		run.new_run(hero)
		var kit: Array = Aug.BY_RIDER[hero]
		assert(kit.size()==5)
		menu.roster.focus_seat(hero)
		await process_frame
		var hover = menu.roster.preview.augments
		assert(hover.get_child_count()==5)
		for i in 5:
			var id = kit[i]
			assert(not seen.has(id) and not Aug.get_aug(id).is_empty())
			seen[id] = true
			assert(hover.get_child(i).get_child(0).item_id==id)
		await _capture("Augments-"+hero)
		for mask in 31:
			var held := []
			for j in 5:
				if mask & (1<<j): held.append(kit[j])
			for swap in [true,false]:
				var choices = offers.roll("augment",3,held,swap)
				var eligible = kit.filter(func(id): return id not in held and (id not in Aug.NEEDS_ANOTHER or held.size()>int(swap)))
				assert(choices.size()==mini(3,eligible.size()))
				for id in choices: assert(id in eligible and choices.count(id)==1)
	assert(seen.size()==Aug.AUGMENTS.size())
	menu.choose("mechanics")
	await process_frame
	var guide = menu.guide
	for i in 6:
		guide._switch(0)
		guide._select(i)
		await process_frame
		var hero = guide.entries[i].id
		var kit: Array = Aug.BY_RIDER[hero]
		var strip = guide.detail.get_node("Augments")
		for j in 5:
			assert(strip.get_child(j).get_child(0).item_id==kit[j])
			assert(guide.detail.get_child(-1).text.contains(Aug.get_aug(kit[j]).name))
		await _capture("Kit-"+hero)
		var slot = strip.get_child(i%5)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = slot.get_global_transform()*(slot.size*.5)
		click.pressed = true
		root.push_input(click,true)
		click.pressed = false
		root.push_input(click,true)
		await process_frame
		assert(guide.category==4 and guide.entries[guide.index].id==kit[i%5])
		guide.search.text_changed.emit(run.CHARACTERS[hero].name)
		assert(guide.entries.size()==5)
	print("30 unique augments, hover, Mechanics, links, search and 372 offer combinations passed")
	quit()
