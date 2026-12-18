extends SceneTree

const Art = preload("res://scripts/run/city_symbols.gd")
var failed := 0
var preview := "--preview" in OS.get_cmdline_user_args()


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failed += 1


func capture(m, label: String):
	m.symbols.queue_redraw()
	await process_frame
	await process_frame
	if preview:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var scale := Vector2(img.get_size())/root.get_visible_rect().size
		var rect := Rect2i((m.position-Vector2(12,14))*scale,(m.SIZE+Vector2(24,28))*scale)
		img.get_region(rect).save_png("res://tests/results/large_"+label+".png")


func _run():
	var run = root.get_node("Run")
	run.new_run()
	run.loadout_done = true
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.event_chance = 0.
	d.rival_chance = 0.
	if preview:
		for kind in d.ENEMY_SCENES:
			d._enemy_scene(kind)
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT:
		await process_frame
	var m = scene.get_node("HUD/Minimap")
	var player = d._player()
	player.invulnerable = 999.
	for foe in d.alive:
		foe.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	for i in 33:
		var sites: Dictionary = d.layout.site_offers(rng,d.newest,"microchips" if i%3==0 else "")
		var key: Vector2i = sites.keys()[rng.randi_range(0,sites.size()-1)]
		d._attach(sites[key][0],key,i==32)
	await d._rebake_nav()
	await process_frame
	m.refresh()
	m.set_process(false)
	m.marks = m.marks.filter(func(a): return not Art.hostile(a.kind))
	var here: Vector2 = player.global_position
	var target: Dictionary = Art.mark("elite",here+Vector2(-920,120),108.,"Elite")
	target.primary = true
	m.marks.append(target)
	m.marks.append(Art.mark("rival",here+Vector2(430,-280),0.,"Rival"))
	m.marks.append(Art.mark("supply",here+Vector2(5600,400),0.,"Supply drop"))
	m.marks.back().event = true
	for block in m.blocks:
		var center: Vector2 = block.global_position+d.CellBuilder.tile_pos(3,3)
		for i in 3:
			var drop := Art.mark("loot",center+Vector2(rng.randf_range(-550,550),rng.randf_range(-240,240)),0.,"Pickup")
			if i>0:
				drop.scrap = 2
			m.marks.append(drop)
	m.marks.append(Art.mark("loot",target.pos,target.lift,"Pickup"))
	print("Blocks ",m.blocks.size(),"  markers ",m.marks.size(),"  factor ",m.factor)
	check(m.auto_zoom and m.factor>1.,"Large city did not zoom in")
	check(m.project(here,player.height).is_equal_approx(m.CENTER),"Player not centered")
	var count: int = m.marks.size()
	await capture(m,"auto")
	for mode in ["auto","fit"]:
		var visible_marks: Array = m.Layout.arrange(m)
		check(visible_marks.any(func(i): return i.mark==target),"Missing elite in "+mode)
		check(visible_marks.any(func(i): return i.mark.kind=="rival"),"Missing rival in "+mode)
		check(visible_marks.any(func(i): return i.mark.get("event",false) and i.outside==(mode=="auto")),"Event should point offscreen only in auto")
		check(visible_marks.size()<count/2 and m.marks.size()==count,"Clutter or lost atlas data")
		for item in visible_marks:
			check(m.CLIP.has_point(item.at),"Outside map")
			if item.mark.kind=="loot":
				check(item.at.distance_to(m.project(target.pos,target.lift))>14.,"Loot overlaps objective")
				for other in visible_marks:
					if Art.hostile(other.mark.kind):
						check(item.at.distance_to(other.at)>14.,"Loot overlaps visible threat")
		if mode=="auto":
			m._step_zoom(false)
	check(m.factor==1. and not m.auto_zoom,"One step to full city")
	await capture(m,"fit")
	m._step_zoom(true)
	check(m.auto_zoom and m.factor==m.street_zoom,"One step back to auto")
	m._step_zoom(true)
	check(m.factor>m.street_zoom,"Manual zoom")
	m._step_zoom(false)
	check(m.factor==m.street_zoom and m.auto_zoom,"Manual zoom returns to auto")
	# Moving inside a block should scroll the cached floor beneath the rider.
	# Use the center of a drawn surface to verify its hover target follows.
	player.set_physics_process(false)
	await capture(m,"restored")
	var details = m.pen.details
	var sample := {}
	var point := Vector2.ZERO
	for region in details.regions:
		if region.name.is_empty():
			continue
		var center: Vector2 = (region.poly[0]+region.poly[2])*.5
		if m.CLIP.grow(-20.).has_point(center) and details.at_pixel(center)==region:
			point = center
			sample = region
			break
	check(not sample.is_empty(),"No hoverable terrain near player")
	var stop := {}
	for icon in details.travel_icons:
		if details.at_pixel(icon.point)==icon:
			stop = icon
			break
	check(not stop.is_empty(),"No cached transit tooltip")
	var delta := Vector2(72.,36.)
	player.global_position += delta
	m.refresh()
	var shifted: Vector2 = point-delta*m.zoom*m.factor
	if stop:
		check(details.at_pixel(stop.point+details.region_offset)==stop,"Travel tooltip drift during pan")
	check(details.at_pixel(shifted)==sample and not details.region_offset.is_zero_approx(),"Terrain hover drift during pan")
	check((m.terrain.position+m.CLIP.position).is_equal_approx(details.region_offset),"Floor and hit regions diverged")
	scene.queue_free()
	for i in 5:
		await process_frame
	print("Large minimap failures ",failed)
	quit(int(failed>0))
