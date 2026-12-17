extends SceneTree
## Run headless to check the catalog. Add -- --preview with a renderer
## to capture the street, utility yard and walkable set at gameplay scale.
const Palette = preload("res://scripts/workshop/terrain_palette.gd")
const CB = Palette.CB
const Art = CB.City
var pal := Palette.new()
var failed := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		failed += 1
		push_error(note)


func sample(items: Array) -> Node2D:
	var cell: Dictionary = Palette.DB.get_cell("street/0000").duplicate(true)
	cell.handmade = true
	cell.props = []
	cell.special = {}
	for entry in items:
		var pr: Array = pal.templates[entry[0]].duplicate(true)
		pr[1] = entry[1]
		pr[2] = entry[2]
		if entry[3]:
			if pr[0].begins_with("city:"):
				if pr.size()==6:
					pr.append(true)
				else:
					pr[6] = true
			else:
				pr[4] = true
		cell.props.append(pr)
	return CB.build(cell,31)


func _run():
	var count := 0
	for key in pal.categories:
		var icon := pal.thumbnail(key)
		check(is_instance_valid(icon),key+" palette sprite")
		var barrel_key: String = "drum" if key == "Barrel" else key.trim_prefix("city:")
		if Art.BARRELS.has(barrel_key):
			check_barrel(icon,barrel_key,false)
		icon.free()
		if key in ["HalfWall", "FloorLight"]:
			for flip in [false, true]:
				var stage := sample([[key,3,3,flip]])
				root.add_child(stage)
				var lamp = stage.find_child(key+"*",true,false)
				var parts: Array = lamp._art_sprites()
				for piece in parts:
					check(piece.texture == Art.MODELS.get_meta(Palette.LIGHT_ART[key]).texture, key+" art")
					check(piece.flip_h == flip and piece.material == parts[0].material, key+" light slices")
				for hue in lamp.LIGHT:
					lamp._set_colour(hue)
					check(parts[0].material.get_shader_parameter("tube") == lamp.LIGHT[hue], key+" "+hue)
				stage.free()
			continue
		if not (key.begins_with("city:") or key.begins_with("p:") or key.begins_with("t:") or key in Art.COVER):
			continue
		for flip in [false,true]:
			var node := sample([[key,3,3,flip]])
			var sprite := node.find_child("Sprite",true,false) as Sprite2D
			check(sprite!=null and sprite.texture!=null,key+" missing sprite")
			check(node.get_meta("info").errors.is_empty(),key+" build")
			if key == "Barrel" or Art.BARRELS.has(barrel_key):
				check_barrel(sprite,barrel_key if key != "Barrel" else "",flip,true)
			if sprite and sprite.has_meta("model"):
				var data: Dictionary = Art.MODELS.get_meta(sprite.get_meta("model"))
				check(sprite.scale.x==sprite.scale.y and sprite.flip_h==flip,key+" projection")
				var foot := CB._model_base(sprite)
				for i in 4:
					var edge := foot[(i+1)%4]-foot[i]
					check(absf(absf(edge.x)-2.*absf(edge.y))<.01,key+" edge slope")
				if flip and data.has("sign"):
					check(sprite.material.get_shader_parameter("mirrored_sign"),key+" reversed lettering")
				var layout := CB._layout(sprite)
				if layout.has("body"):
					var stairs = node.find_child("Stairs*",true,false)
					var top: Vector2 = (layout.top[0]+layout.top[1])*.5
					check(stairs.on_landing(sprite.global_position+top+Vector2(0,-.1)),key+" landing")
					check(stairs.height>0 and stairs.stairs_outline.size()==4,key+" stairs")
				elif layout.has("path") and key!="p:walkway_bridge":
					var surface = sprite.get_parent().get_node("Walkable")
					check(surface.high_point.is_equal_approx(layout.path[1]),key+" slope")
					check(is_equal_approx(surface.height,layout.path[1].y-layout.path[2].y),key+" height")
				count += 1
			elif key.begins_with("p:") or key.begins_with("t:"):
				check(key.get_file() in ["terrain_12","walkway_08"],key+" still uses original tile")
			node.free()
	if "--preview" in OS.get_cmdline_user_args():
		await gallery()
	print(pal.categories.size()," palette entries, ",count," projected placements, ",failed," failures")
	quit(int(failed>0))


func check_barrel(sprite: Sprite2D, key: String, flip: bool, placed := false):
	var model: String = sprite.get_meta("model","")
	if key.is_empty():
		check(model in ["drum","chemical","fuel","toxic"], "Generic barrel variant")
	else:
		check(model == key, key+" variant")
	if not Art.BARRELS.has(model):
		return
	var entry: Dictionary = Art.MODELS.get_meta(model)
	check(sprite.texture == entry.texture and not sprite.region_enabled,model+" cell model")
	check(sprite.flip_h == flip and is_equal_approx(sprite.scale.x,sprite.scale.y),model+" projection")
	if placed:
		var center: Vector2 = entry.anchor
		if flip:
			center.x = sprite.texture.get_width()-center.x
		check((sprite.get_rect().position+center).length()<.01,model+" floor anchor")


func gallery():
	var vp := SubViewport.new()
	vp.size = Vector2i(1560,930)
	vp.world_2d = World2D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var pages := {
		"street":[["city:ramen",1,1,false],["city:arcade",4,1,true],["city:diner",1,4,false],["city:coupe",3.7,3.7,false],["city:patrol",5.35,3.8,false],["city:vending",2.5,1.5,false],["city:phone",.6,2.65,true],["kit:bench",2.2,5.5,false],["HalfWall",4.9,5.55,true],["FloorLight",2.25,2.5,false]],
		"yard":[["city:factory",1.1,1,false],["city:workshop",4.8,.9,true],["t:fences/fences_chain",.25,3.75,false],["t:trash/trash_box_stack",1.1,3.6,false],["city:dumpster",1.6,4.7,true],["Barrel",2.5,4.8,false],["city:generator",2.1,3.1,false],["city:truck",4.6,3.2,true],["city:cage",3.85,5.4,false],["t:fences/fences_jersey_yellow",5.1,5.2,false],["kit:cooler",3,.75,false]],
		"access":[["p:bldg_fire_escape",2.55,2.45,false],["city:tower",.7,5.,false],["city:van",5.5,3.3,true],["t:fences/fences_chain_rust",4.6,5.4,true]],
	}
	for name in pages:
		var stage := sample(pages[name])
		var zoom: float = {"street":.69, "yard":.58, "access":.52}[name]
		stage.scale = Vector2.ONE * zoom
		stage.position = Vector2(780,886 - 1000 * zoom)
		vp.add_child(stage)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://tests/results/terrain_"+name+".png")
		stage.free()
	vp.free()
