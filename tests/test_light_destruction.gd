extends SceneTree
const CB = preload("res://scripts/map/cell_builder.gd")
const Lamp = preload("res://scripts/lamp_colors.gd")
var failures := 0

func _initialize():
	call_deferred("_run")


func check(condition: bool, msg: String):
	if not condition:
		failures += 1
		push_error(msg)


func _run():
	var lamps := []
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var types := CB.LIGHT_PROPS+["LampOff"]
	var palette = load("res://scripts/workshop/terrain_palette.gd").new()
	for id in palette.categories:
		if palette.categories[id]=="Decorative lights" or id in ["detail:strip","t:walkway/walkway_08"]: types.append(id)
	for kind in types:
		var cell := CB.CellDB.Network.make_cell("street","0000")
		var prop: Array = palette.templates.get(kind,[kind,3,3,0,false,0]).duplicate()
		prop[1] = 3
		prop[2] = 3
		cell.props = [prop]
		var node := CB.build(cell,322)
		node.position.x = 3500.*lamps.size()
		stage.add_child(node)
		for child in node.get_children():
			if child is Lamp:
				lamps.append(child)
	check(lamps.size()==types.size(),"Missing lights")
	await physics_frame
	await physics_frame
	var script = load("res://scripts/effects/bullet.gd")
	for light in lamps:
		var area = light.get_node("Hitbox")
		var aim: Vector2 = light.global_position-Vector2(0,28)
		var found = Lamp.target_at(light,aim)
		if not found:
			for shape in area.get_children():
				if shape is CollisionShape2D or shape is CollisionPolygon2D:
					aim = shape.global_position if shape is CollisionShape2D else shape.to_global(shape.polygon[0].lerp(shape.polygon[2],.5))
					found = Lamp.target_at(light,aim)
					if found: break
		check(found==area,"Cannot aim at "+light.name)
		light.switch_off(.25)
		var shot = script.new()
		shot.info = {"player":true,"weapon":"pistol","kind":"bullet"}
		shot.damage = light.light_health
		shot.direction = Vector2.RIGHT
		shot.light_target = found
		shot.speed = 2100.
		shot.height = 100.
		shot.position = aim-Vector2(350.,0.)
		stage.add_child(shot)
	for i in 40: await physics_frame
	for light in lamps:
		light.set_grid(false,"green")
		light.force_colour("pink",3.)
		check(light.destroyed and not light.is_lit() and not light.visible,"Shot failed on "+light.name)
		check(light.collision_layer==0 and light.get_node("Hitbox").collision_layer==0,"Solid remains on "+light.name)
		check(not light.has_node("Footprint"),"Left footprint "+light.name)
	check(not has_group("light_fixture"),"Live fixtures after shots")
	print("Aimed shots against ",lamps.size()," fixtures during blackout, failures ",failures)
	stage.queue_free()
	for i in 4: await process_frame
	quit(int(failures>0))
