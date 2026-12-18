extends SceneTree
## --fixed-fps 60 --script res://tests/test_light_patterns.gd [-- --preview]
const CB = preload("res://scripts/map/cell_builder.gd")
const Piece = preload("res://scripts/map/piece_builder.gd")
const Patterns = CB.Patterns
const Network = CB.CellDB.Network
const HUES := ["pink","red","orange","green","blue","purple"]
var errors := 0


class Target extends Node2D:
	var dead := false
	var height := 0.
	var hits := []

	func light_hit(hue, lamp):
		hits.append([hue,lamp])


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		errors += 1


func sample(i: int) -> Node2D:
	var cell := Network.make_cell("street","0000")
	var p := Vector2(3,3)
	var props := []
	match i:
		1: p = Vector2(1.58,4.42)
		9,11: p = Vector2(3,.62)
		10,12: p = Vector2(.52,3)
		13: p = Vector2(.52,.52)
		14,16: props.append(["rise:square2",3,3,1,1])
		15: props.append(["rise:steps4",3,3,1,1])
		17,18,19:
			props.append(["rise:walk3",1.5,3,1,1,true])
			props.append(["rise:walk3",4.5,3,1,3,true])
			p.x = 2
	props.append([Patterns.NAMES[i],p.x,p.y,0,false,0 if i==18 else 1])
	cell.props = props
	return CB.build(cell,731)


func gallery() -> void:
	for page in 2:
		var stage := Node2D.new()
		root.add_child(stage)
		var bg := ColorRect.new()
		bg.color = Color("0c0b1c")
		bg.z_index = -50
		bg.size = Vector2(1920,1080)
		stage.add_child(bg)
		for k in 10:
			var i := page*10+k
			var node := sample(i)
			var pos := Vector2(192+384*(k%5),235+500*floori(k/5.))
			node.scale = Vector2.ONE*.173
			node.position = pos-CB.tile_pos(3,3)*node.scale
			stage.add_child(node)
			var label := Label.new()
			label.position = pos+Vector2(-190,128)
			label.size.x = 380
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size",23)
			label.text = "%02d   %s" % [i+1,Patterns.NAMES[i]]
			stage.add_child(label)
			for lamp in node.get_children():
				if lamp is CB.PatternLight:
					var hue: String = HUES[(k+page*2)%6]
					label.modulate = lamp.LIGHT[hue].lightened(.5)
					lamp.set_grid(false,hue)
					lamp._time = .8+k*.47
		for frame in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/lights_%d.png" % (page+1))
		stage.free()


func verify(lamp: CB.PatternLight, hue: String) -> void:
	check(lamp.colour==hue and lamp.is_lit(),lamp.kind+" wrong color or not lit "+hue)
	check(lamp._sprite.material.get_shader_parameter("tube")==lamp.LIGHT[hue] and lamp._light.color==lamp.LIGHT[hue],lamp.kind+" wrong sprite")
	for part in lamp._parts:
		check(part.material==lamp._sprite.material,lamp.kind+" stale moving part")
	for field in lamp.fields:
		check(field.tint==lamp.LIGHT[hue] and field.modulate.a>.99,lamp.kind+" wrong field")


func check_combat(lamps: Array) -> void:
	var target := Target.new()
	root.add_child(target)
	target.add_to_group("npc")
	var effects := preload("res://scripts/light_effects.gd").new()
	root.add_child(effects)
	for lamp in lamps:
		target.global_position = lamp.zone_center()
		target.height = target.global_position.y-lamp.projected_center().y
		for hue in HUES:
			lamp.set_grid(false,hue)
			target.hits.clear()
			effects._physics_process(.01)
			check(target.hits==[[hue,lamp]],lamp.kind+" missed or stale combat color "+hue)
		target.hits.clear()
		target.height += 54.
		effects._physics_process(4.)
		check(target.hits.is_empty(),lamp.kind+" combat hit on another floor")
		target.height -= 54.
		lamp.set_grid(true,"")
		effects._physics_process(4.)
		check(target.hits.is_empty(),lamp.kind+" combat hit during blackout")
		lamp.set_grid(false,"")
	effects.free()
	target.free()


func _run() -> void:
	if "--preview" in OS.get_cmdline_user_args():
		await gallery()
		quit()
		return
	var seen := {}
	for cell in Network.library():
		var piece := Piece.from_cell(cell)
		var result := Piece.resolve_cell(piece,cell.id)
		for pr in result.props:
			if pr[0] in Patterns.NAMES:
				seen[pr[0]] = seen.get(pr[0],0)+1
		check(Piece.light_and_cover(cell).x==Piece.light_and_cover(result).x,"count "+cell.id)
	print("Generated placements ",seen)
	check(seen.size()==20,"Some fixtures are unreachable")
	var lamps := []
	for i in 20:
		var node := sample(i)
		node.position = Vector2(i*3000,50)
		root.add_child(node)
		for lamp in node.get_children():
			if lamp is CB.PatternLight:
				lamps.append(lamp)
				lamp._wait = 180.
				check(lamp.colours==HUES,"Missing colors")
				if i in [17,19]:
					check(lamp.fields.size()==2,"Disconnected bridge")
				if lamp.kind in CB.PatternLight.WALLS:
					var post = lamp.get_node("Hitbox").get_child(0)
					var start: Vector2 = post.position
					lamp.open_street(true,true)
					check(lamp.recessed and not lamp.get_node("Sprite").visible and post.shape.size.y==46.,"Wall still covers crossing")
					lamp.open_street(false,false)
					check(post.position==start and post.shape.size.y==205. and lamp.get_node("Sprite").visible,"Lost wall fixture")
					lamp.open_street(true,true)
				for j in 90:
					lamp._time = j*.13
					lamp._animate()
					check(not lamp.zone_points().is_empty(),lamp.kind+" no lit area")
					for field in lamp.fields:
						for p in field.samples:
							var u: Vector2 = field.ground.affine_inverse()*p
							var h: float = field.lift+field.slope*u.x
							check(lamp.covers(node.to_global(p),h),lamp.kind+" sample outside field")
							check(not lamp.covers(node.to_global(p),h+54.),lamp.kind+" leaks across floors")
				if i==4:
					check(not lamp.covers(node.to_global(CB.tile_pos(3,3))),"Eclipse has no safe center")
				if i in [17,18]:
					var at := node.to_global(CB.tile_pos(3,3))
					check(lamp.covers(at,0.)==(i==18) and lamp.covers(at,162.)==(i==17),"Underpass/deck mismatch")
	check(lamps.size()==20,"Missing fixtures")
	check_combat(lamps)
	# Every directed pair, including reselecting the current color.
	for source in HUES:
		for hue in HUES:
			for lamp in lamps:
				lamp.set_grid(false,source)
				lamp.set_grid(false,"")
				lamp.force_colour(hue,2.)
			await create_timer(.75).timeout
			for lamp in lamps:
				verify(lamp,hue)
	for lamp in lamps:
		lamp.force_colour("blue",2.)
	await create_timer(.1).timeout
	for lamp in lamps:
		lamp.force_colour("purple",2.)
	await create_timer(.7).timeout
	for lamp in lamps:
		verify(lamp,"purple")
		lamp.force_colour("green",2.)
		lamp.set_grid(true,"red")
	await create_timer(.75).timeout
	for lamp in lamps:
		check(not lamp.is_lit() and lamp._fx.self_modulate.a==0.,lamp.kind+" blackout")
		for hue in HUES:
			lamp.set_grid(false,hue)
			verify(lamp,hue)
		lamp.switch_off(.4)
		lamp.set_grid(false,"blue")
		check(not lamp.is_lit(),lamp.kind+" powered during damage")
	await create_timer(1.).timeout
	for lamp in lamps:
		verify(lamp,"blue")
		lamp.set_grid(false,"")
		lamp._wait = 0.
		lamp._forced_time = 0.
	await create_timer(.8).timeout
	for lamp in lamps:
		check(lamp.colour!="blue",lamp.kind+" no automatic change")
		verify(lamp,lamp.colour)
		lamp.hit(lamp.light_health,lamp.global_position,Vector2.LEFT)
		lamp.set_grid(false,"pink")
		check(lamp.destroyed and not lamp.is_lit() and not lamp.visible and not lamp.is_in_group("light_fixture"),lamp.kind+" revived")
		for field in lamp.fields:
			check(not field.visible,lamp.kind+" orphan glow")
		lamp.get_parent().free()
	print("20 lights, 720 color selections, grid locks, interrupted flickers, damage and automatic switching. Failures ",errors)
	quit(int(errors>0))
