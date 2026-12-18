extends RefCounted
const CB = preload("res://scripts/map/cell_builder.gd")
const CYAN := Color("56ede4")
const INK := Color("0b081a")
const GOLD := Color("ffda60")
var terrain: CanvasItem
var view
var details := preload("res://scripts/run/map_details.gd").new()
const Lamps = preload("res://scripts/lamp_colors.gd")
var lamps := []
var visit_regions := {}


func begin(canvas: CanvasItem, viewport):
	terrain = canvas
	view = viewport
	details.regions.clear()
	details.icons.clear()
	lamps.clear()
	visit_regions.clear()

func _polygon(points: PackedVector2Array, color: Color, edge: Color) -> void:
	terrain.draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	terrain.draw_polyline(outline, edge, 1.25, true)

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
			details.area(wall,"Raised floor","",CYAN,roundi(level))
	_polygon(top,Color("#a97657") if ramp else tint, CYAN if level > 0 else Color("#9986d6"))
	if ramp:
		for t in [.2,.4,.6,.8]:
			terrain.draw_line(top[0].lerp(top[1],t),top[3].lerp(top[2],t),GOLD,1.4,true)

func draw(map, canvas: CanvasItem, viewport, layer := -1) -> void:
	begin(canvas,viewport)
	var patches := {}
	if map.arena_id:
		patches[Vector2i.ZERO] = map.director.terrain.tiles.values()
	else:
		for tile in map.director.terrain.tiles.values():
			var grid := Vector2i((Vector2(tile.key)/CB.CellDB.Network.SIZE).floor())
			if not patches.has(grid):
				patches[grid] = []
			patches[grid].append(tile)
	for block in map.blocks:
		draw_block(map,block,layer,patches.get(block.get_meta("grid",Vector2i.ZERO),[]))


func draw_block(map, block: Node2D, layer := -1, patches := []) -> void:
	var level: int = block.get_meta("piece",{}).get("base_level",0)
	var lift := level * CB.Elevation.STEP
	var tiles: int = CB.CellDB.BossCells.SIZE.x if map.arena_id else CB.CellDB.Network.SIZE
	var top := draw_floor(block.global_position,map._outline(),level,tiles,layer)
	for cell in ([block] if map.arena_id else block.get_children()):
		if cell.has_meta("cell_id"):
			for lamp in cell.get_children():
				if lamp is Lamps and not lamp.decorative and (layer<0 or roundi(lamp.mount_lift/CB.Elevation.STEP)==layer):
					lamps.append(lamp)
	if layer<0 or level==layer:
		for body in block.find_children("Footprint*", "CollisionPolygon2D", true, false):
			if body.disabled:
				continue
			var poly := PackedVector2Array()
			for corner in body.polygon:
				poly.append(view.project(body.to_global(corner),lift))
			if poly.size() >= 3:
				var prop := body.get_parent()
				if prop is CB.Barrel:
					_barrel(poly,prop.kind,level)
					continue
				var title := "Cover"
				var note := "Blocks movement"
				if prop.has_meta("street_kit"):
					title = CB.Kit.PARTS[prop.get_meta("street_kit").trim_prefix("kit:")][0]
				elif prop.has_meta("station"):
					title = details.Stations.info(prop.get_meta("station"))[0]
				if prop.is_in_group("vaultable"):
					note = "Vault over this obstacle"
				_polygon(poly,Color("161329"),Color("746988"))
				details.area(poly,title,note,Color("b1a2ca"),level)
		if not map.arena_id:
			var grid: Vector2i = block.get_meta("grid")
			if view == map:
				visit_regions[grid] = top
			elif map.visited.has(grid):
				terrain.draw_colored_polygon(top,Color("3fedce13"))
		draw_patches(patches,block.global_position if map.arena_id else Vector2.ZERO)
	for surface in map._surfaces(block):
		var art = surface.get_node("Sprite")
		if layer>=0 and (layer*CB.Elevation.STEP<surface.base_height or layer*CB.Elevation.STEP>surface.height):
			continue
		draw_surface(art.global_transform,art.base,art.top,surface.height/CB.Elevation.STEP,art.start_level!=art.level)


func draw_floor(origin: Vector2, outline: PackedVector2Array, level: int, tiles: int, layer := -1) -> PackedVector2Array:
	var base := PackedVector2Array()
	var top := PackedVector2Array()
	for corner in outline:
		base.append(view.project(origin+corner))
		top.append(view.project(origin+corner,level*CB.Elevation.STEP))
	if layer<0 or level==layer:
		_deck(base,top,level)
		details.area(top,"","",CYAN,level)
		# Sub-tile grid lines merge into the terrain at overview scale.
		if (top[1].x-top[3].x)/tiles<10.:
			return top
		for i in range(1,tiles):
			var t := float(i)/tiles
			for j in 2:
				terrain.draw_line(top[j].lerp(top[j+1],t),top[(j+3)%4].lerp(top[j+2],t),Color("#ffffff19"),.75,true)
	else:
		terrain.draw_polyline(PackedVector2Array([top[0],top[1],top[2],top[3],top[0]]),Color("6b618955"),1.,true)
	return top


func draw_surface(transform: Transform2D, bottom: PackedVector2Array, roof: PackedVector2Array, level: float, ramp: bool):
	var base := PackedVector2Array()
	var top := PackedVector2Array()
	for i in 4:
		base.append(view.project(transform*bottom[i]))
		top.append(view.project(transform*roof[i]))
	_deck(base,top,level,ramp)
	details.area(top,"Ramp" if ramp else "Platform","Walk between levels" if ramp else "Raised walking surface",GOLD if ramp else CYAN,roundi(level))


func draw_patches(patches: Array, origin := Vector2.ZERO):
	const Paint = preload("res://scripts/map/terrain_paint.gd")
	for tile in patches:
		var points := PackedVector2Array()
		var center := origin+CB.tile_pos(tile.key.x,tile.key.y)
		for corner in CB.outline(Vector2i.ONE):
			points.append(view.project(center+corner*.92,tile.lift))
		var tint := Color(Paint.COLORS.get(tile.kind,"c9c1de"))
		_polygon(points,Color(tint,.54),tint)
		var info: Array = details.LEGEND.get(tile.kind,[String(tile.kind).capitalize(),""])
		details.area(points,info[0],info[1],tint,roundi(tile.lift/CB.Elevation.STEP))
		var radius := (points[1].x-points[3].x)*.5
		if radius>=9:
			_terrain_icon(tile,points[0].lerp(points[2],.5),minf(12.,radius*.4))


func _terrain_icon(tile: Dictionary, p: Vector2, r: float):
	var w := clampf(r*.29,1.25,2.7)
	var right := Vector2.RIGHT*r
	var up := Vector2.UP*r*.8
	match tile.kind:
		"water","steam","heat":
			for side in [-1,1]:
				var a: Vector2 = p+up*side*.42
				var b := right*.85
				if tile.kind!="water":
					a = p+right*side*.4
					b = up
				terrain.draw_polyline([a-b,a-b*.3+b.orthogonal()*.23,a+b*.3-b.orthogonal()*.23,a+b],INK,w,true)
		"shock":
			terrain.draw_polyline([p+up+right*.3,p-right*.35,p+right*.35,p-up-right*.3],INK,w,true)
		"clinic","garden":
			terrain.draw_line(p-up,p+up,INK,w*1.6,true)
			terrain.draw_line(p-right*.8,p+right*.8,INK,w*1.6,true)
		"belt","rail":
			var axis := CB.tile_pos(tile.axis.x,tile.axis.y).normalized()*r
			terrain.draw_line(p-axis,p+axis,INK,w,true)
			if tile.kind=="belt":
				terrain.draw_polyline([p+axis.orthogonal()*.55,p+axis,p-axis.orthogonal()*.55],INK,w,true)
		"vent":
			terrain.draw_polyline([p-right*.7-up*.3,p+up,p+right*.7-up*.3],INK,w,true)
			terrain.draw_line(p-up,p+up,INK,w,true)
		"gravity","flux","hole":
			terrain.draw_arc(p,r*.66,0,TAU,16,INK,w,true)
			if tile.kind=="gravity":
				terrain.draw_circle(p,r*.22,INK)
		"glass","ice":
			terrain.draw_line(p-right*.5-up,p+right*.5+up,INK,w,true)
			terrain.draw_line(p+right*.5-up,p-right*.5+up,INK,w,true)
		"oil","slime":
			terrain.draw_circle(p-right*.36,r*.39,INK)
			terrain.draw_circle(p+right*.44+up*.32,r*.23,INK)


func _feature_radius(dense: bool) -> float:
	var scale_px: float = view.project(Vector2(CB.TILE_W,0)).x-view.project(Vector2.ZERO).x
	if dense and scale_px<10.:
		return clampf(scale_px*.24,1.,2.)
	return clampf(scale_px*.33,2.2,5.)


func travel(c: CanvasItem, map, layer: int, dense: bool):
	var r := _feature_radius(dense)
	var compact := r <= 2.
	if not map.arena_id:
		var routes = map.director.routes
		for link in routes.links:
			if not details.TRAVEL.has(link.kind):
				continue
			var a: Vector2 = view.project(link.a.pos,link.a.lift)
			var b: Vector2 = view.project(link.b.pos,link.b.lift)
			var tint := Color(routes.Colors[link.kind])
			if not compact and layer<0 and link.kind in ["Zip line","Grind"] and a.distance_to(b)>r*3:
				c.draw_dashed_line(a,b,Color(tint,.75),1.6,5.)
			for stop in [link.a,link.b] if link.both else [link.a]:
				if layer>=0 and roundi(stop.lift/CB.Elevation.STEP)!=layer:
					continue
				var pos: Vector2 = view.project(stop.pos,stop.lift)
				c.draw_rect(Rect2(pos-Vector2.ONE*(r+1),Vector2.ONE*(r+1)*2),INK)
				c.draw_rect(Rect2(pos-Vector2.ONE*r,Vector2.ONE*r*2),tint,false,1.6)
				details.icon(pos,r+2,link.kind,details.TRAVEL[link.kind],tint,stop.lift)


func features(c: CanvasItem, map, layer := -1, clip := Rect2(), cached_travel := false):
	details.icons.clear()
	if not cached_travel:
		travel(c,map,layer,clip.has_area())
	var r := _feature_radius(clip.has_area())
	var compact := r <= 2.
	for lamp in lamps:
		if not is_instance_valid(lamp) or lamp.destroyed:
			continue
		var p: Vector2 = view.project(lamp.global_position)
		if clip.has_area() and not clip.has_point(p):
			continue
		var hue: String = lamp.colour if lamp.is_lit() else "offline"
		var color: Color = Lamps.LIGHT.get(hue,Color("9586a5"))
		if compact:
			color.a = .6
		c.draw_circle(p,r+(.65 if compact else 1.5),INK)
		c.draw_circle(p,r,color,hue!="offline",1.3 if hue=="offline" else -1.,true)
		var title: String = lamp.kind if lamp is CB.PatternLight else "Streetlight"
		details.icon(p,r+2,title,hue.capitalize(),color,lamp.mount_lift)


func _barrel(poly: PackedVector2Array, key: String, level: int):
	var spec: Dictionary = CB.Barrel.Burst.TYPES[key]
	var tint := Color(spec.color)
	_polygon(poly,tint.darkened(.52),tint)
	var title := "Transformer" if key=="transformer" else key.capitalize()+" barrel"
	details.area(poly,title,"Shoot to break. "+spec.note,tint,level)


func preview_cover(cell: Dictionary, origin: Vector2, level: int):
	for prop in cell.props:
		var key: String = prop[0]
		var span: Vector2
		var title: String
		if key.begins_with("kit:"):
			span = CB.Kit.footprint(key,prop[4])
			title = CB.Kit.PARTS[key.trim_prefix("kit:")][0]
		elif key.begins_with("city:") and not details.Stations.kind(key):
			span = CB.city_span(prop)
			title = key.trim_prefix("city:").capitalize()
		else:
			continue
		var poly := PackedVector2Array()
		for dir in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var tile: Vector2 = Vector2(prop[1],prop[2])+dir*span*.5
			poly.append(view.project(origin+CB.tile_pos(tile.x,tile.y),level*CB.Elevation.STEP))
		if key.trim_prefix("city:") in CB.City.BARRELS and not CB.scenery_only(prop):
			var transformer: bool = cell.get("name")=="Power Substation" and key=="city:drum"
			_barrel(poly,"transformer" if transformer else key.trim_prefix("city:"),level)
		else:
			_polygon(poly,Color("161329"),Color("746988"))
			details.area(poly,title,"Cover",Color("b1a2ca"),level)


func preview_markers(cell: Dictionary, origin: Vector2, level: int, piece: Dictionary, unit: float):
	const Symbols = preload("res://scripts/run/city_symbols.gd")
	var lift := level*CB.Elevation.STEP
	for prop in cell.props:
		var station := details.Stations.kind(prop[0])
		var world := origin+CB.tile_pos(prop[1],prop[2])
		if station:
			var data := details.Stations.info(station)
			var pos: Vector2 = view.project(world,lift)
			Symbols.icon(terrain,pos,"shop",unit>130)
			details.icon(pos,10,data[0],data[4],CYAN,lift)
		elif prop[0] in CB.LIGHT_PROPS:
			var height := CB.light_level(cell,prop)*CB.Elevation.STEP
			var pos: Vector2 = view.project(world,height)
			var hue: String = prop.back().get("hue","") if prop.back() is Dictionary else ""
			var tint: Color = Lamps.LIGHT.get(hue,Color("f6e7ff"))
			var r := clampf(unit*.04,2.,5.)
			terrain.draw_circle(pos,r+1.5,INK)
			terrain.draw_circle(pos,r,tint,false,1.6,true)
			var title: String = prop[0] if prop[0] in CB.Patterns.NAMES else "Streetlight"
			details.icon(pos,r+2,title,hue.capitalize() if hue else "Color varies",tint,height)
	if piece.has("metro_tile"):
		var tile: Vector2i = piece.metro_tile
		var pos: Vector2 = view.project(origin+CB.tile_pos(tile.x,tile.y),lift)
		Symbols.icon(terrain,pos,"station",unit>130)
		details.icon(pos,10,"Subway station","Travel between connected stations",GOLD,lift)
