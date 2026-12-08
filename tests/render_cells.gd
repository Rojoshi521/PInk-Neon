extends SceneTree
## Draws the built map cells with their collision on top, one picture per theme:
##   tests/results/cells_<theme>.png
## Red = solid (blocks walking), yellow = climbable / stairs ground blockers, cyan = landing,
## green dots = floor the player fits on, pink outline = the cell, white dot = player start,
## thick bars on a side = walled off.
##
## Needs a window (not --headless):
##   Godot --path <project> --script res://tests/render_cells.gd
## Only one theme: set CELL_THEME=alley (etc.); only some cells: CELL=part_of_id.

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const VW := 3200
const VH := 1800

var vp: SubViewport


func _initialize() -> void:
	var run := root.get_node_or_null("Run")
	if run:
		run.loadout_done = true
	vp = SubViewport.new()
	vp.size = Vector2i(VW, VH)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var only_theme := OS.get_environment("CELL_THEME")
	var only := OS.get_environment("CELL")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	for theme in CellDB.themes():
		if only_theme != "" and theme != only_theme:
			continue
		var cells := []
		for c in CellDB.cells_of(theme):
			if only == "" or String(c.id).contains(only):
				cells.append(c)
		if cells.is_empty():
			continue
		var scene := _sheet(cells)
		vp.add_child(scene)
		for i in 8:
			await physics_frame
		var overlay := scene.get_node("Overlay")
		overlay.queue_redraw()
		for i in 20:
			await process_frame
		var name: String = theme if only == "" else theme + "_" + only.replace("/", "_")
		vp.get_texture().get_image().save_png("res://tests/results/cells_%s.png" % name)
		print("saved ", name)
		scene.queue_free()
		await process_frame
	quit()


func _sheet(cells: Array) -> Node2D:
	var scene := Node2D.new()
	var cm := CanvasModulate.new()
	cm.color = Color(0.9, 0.9, 0.9)
	scene.add_child(cm)
	var bd := Polygon2D.new()
	bd.z_index = -12
	bd.color = Color(0.03, 0.02, 0.04)
	bd.polygon = PackedVector2Array([Vector2(-40000, -40000), Vector2(40000, -40000), Vector2(40000, 40000), Vector2(-40000, 40000)])
	scene.add_child(bd)
	var world := Node2D.new()
	world.y_sort_enabled = true
	scene.add_child(world)
	# lay the cells out in rows
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	var maxw := 9000.0 if cells.size() > 4 else 6000.0
	var max_x := 0.0
	var placed := []
	for c in cells:
		var s: Vector2i = c.size
		var cw := (s.x + s.y) * 128.0
		var ch := (s.x + s.y) * 64.0
		if x > 0.0 and x + cw > maxw:
			x = 0.0
			y += row_h
			row_h = 0.0
		var origin := Vector2(x + s.y * 128.0, y + 560.0)
		var node := CellBuilder.build(c, 1)
		node.position = origin
		world.add_child(node)
		placed.append([c, node])
		x += cw + 220.0
		max_x = maxf(max_x, x - 220.0)
		row_h = maxf(row_h, 560.0 + ch + 200.0)
	var w := max_x
	var h := y + row_h
	var z := minf(VW / (w + 200.0), VH / (h + 100.0))
	var cam := Camera2D.new()
	cam.zoom = Vector2(z, z)
	cam.position = Vector2(w / 2.0, h / 2.0)
	scene.add_child(cam)
	cam.make_current()
	var ov := Overlay.new()
	ov.name = "Overlay"
	ov.z_index = 100
	ov.placed = placed
	ov.zoom = z
	scene.add_child(ov)
	return scene


class Overlay extends Node2D:
	var placed := []
	var zoom := 1.0

	func _draw() -> void:
		var space := get_world_2d().direct_space_state
		var circle := CircleShape2D.new()
		circle.radius = 30.0
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = circle
		q.collision_mask = 1 | 4 | 16
		var font := ThemeDB.fallback_font
		for pc in placed:
			var cell: Dictionary = pc[0]
			var node: Node2D = pc[1]
			var o := node.position
			var s: Vector2i = cell.size
			# walkable floor samples
			for jj in s.y * 4:
				for ii in s.x * 4:
					var t := Vector2(-0.5 + (ii + 0.5) / 4.0, -0.5 + (jj + 0.5) / 4.0)
					var p := o + CellBuilder.tile_pos(t.x, t.y)
					q.transform = Transform2D(0.0, Vector2(1, 0.5), 0.0, p)
					if space.intersect_shape(q, 1).is_empty():
						draw_circle(p, 7.0, Color(0.2, 1.0, 0.4, 0.55))
			# collision
			_draw_shapes(node)
			# outline + blocked sides
			var ol := CellBuilder.outline(s)
			var pts := PackedVector2Array()
			for p in ol:
				pts.append(o + p)
			pts.append(pts[0])
			draw_polyline(pts, Color(1.0, 0.35, 0.8, 0.9), 5.0)
			var corners := {"nw": [3, 0], "ne": [0, 1], "se": [1, 2], "sw": [2, 3]}
			for seg in CellDB.segments(cell):
				if seg.open:
					continue
				var a: Vector2 = pts[corners[seg.side][0]]
				var b: Vector2 = pts[corners[seg.side][1]]
				var n := (s.y if seg.side in ["nw", "se"] else s.x) / 3
				var a2 := a.lerp(b, float(seg.index) / n)
				var b2 := a.lerp(b, float(seg.index + 1) / n)
				draw_line(a2, b2, Color(1, 0.9, 0.2), 16.0)
			var sp := o + CellBuilder.tile_pos(cell.spot.x, cell.spot.y)
			draw_circle(sp, 16.0, Color.WHITE)
			var label: String = cell.name
			var at := o + CellBuilder.tile_pos(s.x - 0.5, s.y - 0.5) + Vector2(0, 70)
			var fs := 56
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string_outline(font, at - Vector2(tw / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color.BLACK)
			draw_string(font, at - Vector2(tw / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.95))

	func _draw_shapes(n: Node) -> void:
		for c in n.get_children():
			if c is CollisionPolygon2D and not (c.get_parent() is Area2D):
				var body := c.get_parent() as CollisionObject2D
				var col := Color(1, 0.15, 0.15, 0.55)
				if body and body.collision_layer == 4:
					col = Color(1, 0.85, 0.1, 0.45)
				elif body and body.collision_layer == 16:
					col = Color(1, 0.6, 0.0, 0.45)
				var poly := PackedVector2Array()
				for p in c.polygon:
					poly.append(to_local(c.global_transform * p))
				if poly.size() >= 3:
					draw_colored_polygon(poly, col)
			if c.has_method("on_landing") and c.flat_outline.size() >= 3:
				var fl := PackedVector2Array()
				for p in c.flat_outline:
					fl.append(to_local(c.to_global(p)))
				fl.append(fl[0])
				draw_polyline(fl, Color(0.2, 0.9, 1.0), 4.0)
			_draw_shapes(c)
