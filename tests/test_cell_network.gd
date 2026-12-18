extends SceneTree

const Layout = preload("res://scripts/map/map_layout.gd")
const PB = Layout.PieceBuilder
const CB = PB.CellBuilder
const Network = CB.CellDB.Network
var failures := 0
var variants := {}


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _run() -> void:
	root.get_node("Run").loadout_done = true
	var signatures := {}
	for cell in CB.CellDB.all_cells():
		if cell.get("handmade",false) or cell.has("base_level"):
			continue
		var code: String = cell.levels
		var issues := PackedStringArray()
		check(Network.measure(cell.props,issues) == code and issues.is_empty(),code + " workshop signature")
		variants[code] = PB.from_cell(cell)
		signatures[cell.signature] = true
		var built := CB.build(cell)
		root.add_child(built)
		var ports := [0,0,0,0]
		for w in built.get_children():
			if not w is CB.WalkableScript:
				continue
			check(not w.route_to(null).is_empty(), code + " unreachable " + str(w.name))
			for i in 4:
				var dir: Vector2 = Network.AXES[i]
				var edge := Vector2(3,3) + dir * 3.5
				var at := CB.tile_pos(edge.x,edge.y)
				var inner := at - CB.tile_pos(dir.x,dir.y)*.01
				if w.height_at(inner) > 0:
					ports[i] += 1
					for offset in [-.49,0,.49]:
						var t: Vector2 = edge + dir.orthogonal()*offset
						var p := CB.tile_pos(t.x,t.y)
						check(w.height_at(p + inner - at) > 0 and is_equal_approx(w.edge_height(p),int(code[i])*CB.Elevation.STEP), code+" wrong height or width")
		for i in 4:
			check(ports[i] == int(code[i] != "0"), code+" port count")
		built.free()
	check(variants.size() == 625 and signatures.size() == 16, "Incomplete library")
	var layout := Layout.new()
	layout.place(variants["3241"],Vector2i.ZERO)
	layout.place(variants["4322"],Vector2i.RIGHT)
	layout.place(variants["4233"],Vector2i.DOWN)
	check(layout.can_attach(variants["2424"],Vector2i.ONE), "Valid corner rejected")
	check(not layout.can_attach(variants["2423"],Vector2i.ONE), "Ignored second neighbor")
	for i in 4:
		var axis := Vector2i(Network.AXES[i])
		for level in range(1,5):
			var piece: Dictionary = variants[str(level).repeat(4)]
			for other in 5:
				check(Layout.joined(piece,variants[str(other).repeat(4)],axis) == (level == other), "Bad join")
			await _cross(piece,axis,level)
	await _through_route()
	print("%d level combinations, %d signatures, 16 player crossings, %d failures" % [variants.size(),signatures.size(),failures])
	quit(1 if failures else 0)


func _cross(piece: Dictionary, axis: Vector2i, level: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var a := PB.build(piece)
	var b := PB.build(piece)
	world.add_child(a)
	b.position = CB.tile_pos(axis.x*PB.SIZE,axis.y*PB.SIZE)
	world.add_child(b)
	var player = load("res://scenes/player.tscn").instantiate()
	world.add_child(player)
	await physics_frame
	var seam := Vector2(3,3) + Vector2(axis) * 3.5
	var mid := CB.tile_pos(seam.x,seam.y)
	var step := CB.tile_pos(axis.x,axis.y)
	player.position = mid - step * .6
	for w in get_nodes_in_group("walkable"):
		if a.is_ancestor_of(w) and w.height_at(player.position) > 0:
			player.on_piece = w
	player._update_height()
	var dir := step.normalized()
	var horizontal := "move_right" if dir.x > 0 else "move_left"
	var vertical := "move_down" if dir.y > 0 else "move_up"
	Input.action_press(horizontal,absf(dir.x))
	Input.action_press(vertical,absf(dir.y))
	var crossed := false
	for frame in 120:
		await physics_frame
		if not player.on_piece:
			break
		if b.is_ancestor_of(player.on_piece):
			crossed = absf(player.height - level*CB.Elevation.STEP) < 5
			break
	Input.action_release(horizontal)
	Input.action_release(vertical)
	check(crossed, "Failed crossing %s L%d" % [axis,level])
	world.free()



# Up the right curb from street level, across a level-four seam, down
# the opposite curb and back through the same crossing at street level.
func _through_route() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var a := PB.build(variants["3441"])
	var b := PB.build(variants["4342"])
	b.position = CB.tile_pos(PB.SIZE,0)
	world.add_child(a)
	world.add_child(b)
	var player = load("res://scenes/player.tscn").instantiate()
	player.position = CB.tile_pos(5.68,0)
	world.add_child(player)
	await physics_frame
	for target in [Vector3(5.68,3,4),Vector3(6.5,3,4),Vector3(7.32,3,4),Vector3(7.32,6,0),
			Vector3(9.7,6,0),Vector3(9.7,3,0),Vector3(5,3,0)]:
		var goal := CB.tile_pos(target.x,target.y)
		for frame in 400:
			var delta: Vector2 = goal - player.position
			if delta.length() < 7:
				break
			var dir := delta.normalized()
			Input.action_press("move_right",maxf(dir.x,0))
			Input.action_press("move_left",maxf(-dir.x,0))
			Input.action_press("move_down",maxf(dir.y,0))
			Input.action_press("move_up",maxf(-dir.y,0))
			await physics_frame
		for action in ["move_left","move_right","move_up","move_down"]:
			Input.action_release(action)
		check(player.position.distance_to(goal) < 7 and absf(player.height - target.z*CB.Elevation.STEP) < 5,
			"Missed %s at %s height %f" % [target,CB.tile_of(player.position),player.height])
	world.free()
