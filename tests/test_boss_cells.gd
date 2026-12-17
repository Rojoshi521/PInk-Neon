extends SceneTree
const Workshop = preload("res://Cell_Workshop.tscn")
const DB = preload("res://scripts/map/cell_db.gd")
const Survey = preload("res://scripts/map/cell_survey.gd")

func _initialize():
	call_deferred("_run")

func _run():
	var editor = Workshop.instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	var canvas = editor.canvas
	var errors := 0
	for id in DB.BossCells.SPECS:
		var cell := DB.get_cell("boss/"+id)
		editor._new_cell(cell.size,cell)
		await physics_frame
		var survey := Survey.new()
		await survey.inspect(canvas.cell,canvas.built)
		survey.finish()
		var stage = canvas.built.get_node("Stage")
		if stage.arena!=id or stage.z_index>=-6 or stage.t<=0.:
			survey.fails.append(["stage",id])
		if not stage.find_children("*","CollisionObject2D",true,false).is_empty():
			survey.fails.append(["stage collision",id])
		for obj in canvas.built.get_children():
			if obj is Survey.CellBuilder.WalkableScript and obj.route_to(null).is_empty():
				survey.fails.append(["elevation",obj.name])
		if not editor.publish.disabled or editor._snapshot().size != Vector2i(9,9):
			errors += 1
		print(id, " walkable ",roundi(survey.space*100),"% ",survey.fails)
		errors += survey.fails.size()
		canvas.choose("start")
		canvas.click(Vector2(4,4),true)
		if canvas.cell.boss_spot != Vector2(4,4) or canvas.cell.spot != cell.spot:
			errors += 1
		canvas.history(false)
		canvas.play()
		await physics_frame
		if not canvas.rim or not canvas.boundary or canvas.built.get_node("BossStart").position != Survey.CellBuilder.tile_pos(cell.boss_spot.x,cell.boss_spot.y):
			errors += 1
		canvas.stop()
		await process_frame
	print("Arena failures ",errors)
	quit(1 if errors else 0)
