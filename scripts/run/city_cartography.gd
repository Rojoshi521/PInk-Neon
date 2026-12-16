extends RefCounted
const CB = preload("res://scripts/map/cell_builder.gd")
const CYAN := Color("56ede4")
const INK := Color("0b081a")
const GOLD := Color("ffda60")
var terrain: CanvasItem
var view

func _polygon(points: PackedVector2Array, color: Color, edge: Color) -> void:
	terrain.draw_colored_polygon(points, color)
	points.append(points[0])
	terrain.draw_polyline(points, edge, 1.25, true)

func _deck(base: PackedVector2Array, top: PackedVector2Array, level: float, ramp := false) -> void:
	var tint := Color("#332c54").lerp(Color("#4dcedc"),clampf(level/6.0,0,1))
	for i in 4:
		var j := (i+1)%4
		var delta := base[j] - base[i]
		# Only the two faces facing the viewer are visible.
		if delta.x >= 0:
			continue
		var wall := PackedVector2Array([base[i],base[j]])
		if not base[j].is_equal_approx(top[j]):
			wall.append(top[j])
		if not base[i].is_equal_approx(top[i]):
			wall.append(top[i])
		if wall.size() > 2:
			_polygon(wall,tint.darkened(.58 if delta.y < 0 else .4),INK)
	_polygon(top,Color("#a97657") if ramp else tint, CYAN if level > 0 else Color("#9986d6"))
	if ramp:
		for t in [.2,.4,.6,.8]:
			terrain.draw_line(top[0].lerp(top[1],t),top[3].lerp(top[2],t),GOLD,1.4,true)

func draw(map, canvas: CanvasItem, viewport, layer := -1) -> void:
	terrain = canvas
	view = viewport
	for block in map.blocks:
		var level: int = block.get_meta("piece",{}).get("base_level",0)
		var lift := level * CB.Elevation.STEP
		var base := PackedVector2Array()
		var top := PackedVector2Array()
		for corner in map._outline():
			base.append(view.project(block.global_position + corner))
			top.append(view.project(block.global_position + corner,lift))
		if layer<0 or level==layer:
			_deck(base,top,level)
			var tiles: int = CB.CellDB.BossCells.SIZE.x if map.arena_id else CB.CellDB.Network.SIZE
			for i in range(1,tiles):
				var t := float(i)/tiles
				for j in 2:
					terrain.draw_line(top[j].lerp(top[j+1],t),top[(j+3)%4].lerp(top[j+2],t),Color("#ffffff19"),.75,true)
			for body in block.find_children("Footprint*", "CollisionPolygon2D", true, false):
				if body.disabled:
					continue
				var poly := PackedVector2Array()
				for corner in body.polygon:
					poly.append(view.project(body.to_global(corner),lift))
				if poly.size() >= 3:
					terrain.draw_colored_polygon(poly,Color("#161329"))
			if not map.arena_id and map.visited.has(block.get_meta("grid")):
				terrain.draw_colored_polygon(top,Color("3fedce13"))
		else:
			terrain.draw_polyline(PackedVector2Array([top[0],top[1],top[2],top[3],top[0]]),Color("6b618955"),1.,true)
		for surface in map._surfaces(block):
			var art = surface.get_node("Sprite")
			if layer>=0 and (layer*CB.Elevation.STEP<surface.base_height or layer*CB.Elevation.STEP>surface.height):
				continue
			base.clear()
			top.clear()
			for i in 4:
				base.append(view.project(art.to_global(art.base[i])))
				top.append(view.project(art.to_global(art.top[i])))
			_deck(base,top,surface.height/CB.Elevation.STEP,art.start_level != art.level)
