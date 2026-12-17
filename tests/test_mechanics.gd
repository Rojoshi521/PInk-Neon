extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	root.get_node("Settings").menu_music = false
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var capture := "--preview" in OS.get_cmdline_user_args()
	if capture:
		menu.fade.color.a = 0
		await _capture("menu")
	var click := InputEventMouseButton.new()
	click.position = menu.get_global_transform() * menu.ITEMS[2].rect.get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	await process_frame
	var g = menu.guide
	assert(g and menu.busy)
	g._switch(0)
	g.detail.get_node("Prestiges").pressed.emit()
	await process_frame
	var gallery = g.get_child(-1)
	gallery.choose(1)
	await process_frame
	assert(gallery.details and gallery.hero==g.entries[0].id)
	for step in 2:
		var back := InputEventKey.new()
		back.keycode = KEY_ESCAPE
		back.pressed = true
		root.push_input(back,true)
		await process_frame
		assert(menu.guide==g and menu.busy)
		if step==0: assert(not gallery.details)
	assert(not is_instance_valid(gallery))
	var director = load("res://scripts/run/cell_director.gd")
	for id in director.ENEMY_SCENES.keys() + director.CellDB.BossCells.SPECS.keys():
		assert(g.Data.TACTICS.has(id))
	var events = g.Data.event_entries(60.)
	assert(events.size()==10 and events[0].stats[0][1]=="6%" and events[0].stats[2][1]=="40%")
	var total := 0
	for i in g.tabs.size():
		g.tabs[i].pressed.emit()
		await process_frame
		print("Guide ",i," count ",g.entries.size())
		for j in g.entries.size():
			g._select(j)
			await process_frame
			var body = g.detail.get_child(-1)
			if i==g.Data.SYNERGY_TAB:
				assert(g.entries.size()==6)
				var row = g.entries[j]
				for k in 4:
					var card = g.detail.get_node("Tier%d" % k)
					var bonus = card.get_child(-1)
					assert(bonus.position.x+bonus.size.x<card.size.x and bonus.position.y+bonus.size.y<card.size.y)
					assert(card.find_children("*","Label",true,false).any(func(l): return l.text==row.spectrum.text[k]))
					assert(card.find_children("*","Label",true,false).any(func(l): return l.text=="%d POINTS" % root.get_node("Run").Synergies.TIERS[k]))
			elif not body is RichTextLabel or body.text.is_empty() or "{n}" in body.text:
				push_error("Bad entry "+str(g.entries[j].id))
			if i==0:
				var rider = g.entries[j]
				var hero = root.get_node("Run").CHARACTERS[rider.id]
				assert(body.text.contains("BASE ATTACK") and body.text.contains("HOW TO PLAY"))
				assert(body.text.count("First pink chip")==hero.passives.size())
				for passive_id in hero.passives:
					assert(body.text.contains(passive_id.capitalize().to_upper()))
				for line in g.Data.Riders.attack_lines(rider.id):
					assert(ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x <= 1008,rider.name)
			if i==6:
				assert(g.entries.size()==10 and body.text.contains("boss rounds"))
				assert(not body.get_v_scroll_bar().visible, g.entries[j].name)
			if i==9:
				assert(g.entries.size()==8 and not g.entries[j].found and g.entries[j].name.contains("???"))
			if i==7:
				assert(g.entries.size()==24 and g.entries[j].price!="")
				assert(g.scroll.get_v_scroll_bar().visible)
				assert(not body.get_v_scroll_bar().visible,g.entries[j].name)
			if capture and (i>=6 or j==0 or (i==1 and j in [4,25,33,34,35]) or (i==3 and j==10)):
				await _capture("guide%d_%d" % [i,j])
			total += 1
		g.search.text_changed.emit("no_matching_item")
		assert(g.entries.size() == 0)
		g.search.text_changed.emit("")
	g._switch(g.Data.SYNERGY_TAB)
	g.search.text_changed.emit("blood rush")
	assert(g.entries.size()==1 and g.entries[0].id=="red")
	root.get_node("Run").discover_room("clinic")
	g.catalog[9]=g.Data.journal_entries()
	g._switch(9)
	g.search.text_changed.emit("clinic")
	assert(g.entries.size()==1 and g.entries[0].found)
	if capture:
		await _capture("journal")
	g._switch(10)
	assert(g.entries.size()==7 and not g.entries[0].found)
	for id in load("res://scripts/run/districts.gd").DATA:
		root.get_node("Run").discover_district(id)
	g.catalog[10] = g.Data.district_entries()
	g._switch(10)
	for i in 7:
		g._select(i)
		assert(g.entries[i].found)
		await process_frame
	if capture: await _capture("district_journal")
	g._switch(7)
	g.search.text_changed.emit("reroll")
	assert(g.entries.size()==2)
	g.search.text_changed.emit("corporate vault")
	assert(g.entries.size()==1 and g.entries[0].id=="vault")
	g._switch(6)
	g.search.text_changed.emit("lightning")
	assert(g.entries.size()==1 and g.entries[0].id=="storm")
	g._switch(3)
	g.search.text_changed.emit("legendary gold")
	assert(g.entries.size()==15)
	g._switch(1)
	g.search.text_changed.emit("boss")
	assert(g.entries.size() == director.CellDB.BossCells.SPECS.size())
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape,true)
	await process_frame
	assert(not menu.busy and menu.guide == null)
	menu.music.stop()
	menu.queue_free()
	await create_timer(.15).timeout
	print("Guide entries checked ",total)
	quit()

func _capture(id: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/"+id+".png")
