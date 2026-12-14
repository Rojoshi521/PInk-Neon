extends Node2D
const Metro = preload("res://scripts/metro_ui.gd")
## Positions in the city are already projected at 2:1. Lift each corner by
## the same vertical offset used in the world, then scale both axes equally.
const CB = preload("res://scripts/map/cell_builder.gd")
const SIZE := Vector2(348,244)
const CENTER := Vector2(174,135)
const INK := Color("#0b081a")
const CYAN := Color("#56ede4")
const GOLD := Color("#ffda60")
const PINK := Color("#ff579f")
@onready var director = $"../../CellDirector"
@onready var actor = $"../../Player"
@onready var world = $"../../World"
var terrain := Node2D.new()
var piece_count := -1
var arena_id := 0
var bounds := Rect2()
var zoom := 1.0
var show_map := true
var blocks := []

func _ready() -> void:
	terrain.show_behind_parent = true
	terrain.draw.connect(_draw_terrain)
	add_child(terrain)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		show_map = not show_map
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	position = Vector2(get_viewport_rect().size.x - SIZE.x - 24, 74)
	visible = show_map and director.phase in [director.Phase.FIGHT, director.Phase.CHEST]
	if not visible:
		return
	var key: int = director.arena.get_instance_id() if director.arena else 0
	if key != arena_id or piece_count != director.order.size():
		arena_id = key
		piece_count = director.order.size()
		_rebuild()
	queue_redraw()

func _rebuild() -> void:
	blocks.clear()
	if arena_id:
		blocks.append(director.arena)
	else:
		for piece in world.get_children():
			if piece.has_meta("grid"):
				blocks.append(piece)
	blocks.sort_custom(func(a,b): return a.global_position.y < b.global_position.y)
	var first := true
	for block in blocks:
		var origin: Vector2 = block.global_position
		var high: float = block.get_meta("piece",{}).get("base_level",0) * CB.Elevation.STEP
		for corner in _outline():
			var at: Vector2 = origin + corner
			bounds = Rect2(at, Vector2.ZERO) if first else bounds.expand(at)
			first = false
			bounds = bounds.expand(at - Vector2(0,high))
		for surface in _surfaces(block):
			for point in surface.get_node("Sprite").top:
				bounds = bounds.expand(surface.get_node("Sprite").to_global(point))
	zoom = minf((SIZE.x-36)/maxf(1,bounds.size.x), (SIZE.y-64)/maxf(1,bounds.size.y))
	terrain.queue_redraw()

func _outline() -> PackedVector2Array:
	return CB.outline(CB.CellDB.BossCells.SIZE if arena_id else CB.CellDB.Network.FULL)

func _surfaces(block: Node) -> Array:
	var list := []
	for part in block.find_children("Elevation*", "Node2D", true, false):
		if part.is_in_group("elevation"):
			list.append(part)
	list.sort_custom(func(a,b): return a.global_position.y < b.global_position.y)
	return list

func project(point: Vector2, lift := 0.0) -> Vector2:
	return CENTER + (point - Vector2(0,lift) - bounds.get_center()) * zoom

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

func _draw_terrain() -> void:
	Metro.frame(terrain,Rect2(Vector2.ZERO,SIZE),10)
	terrain.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#785ea7"),false,1.5)
	terrain.draw_rect(Rect2(0,0,SIZE.x,32),Color("#261a3a"))
	terrain.draw_rect(Rect2(0,0,5,32),PINK)
	var font := ThemeDB.fallback_font
	terrain.draw_string(Metro.font(),Vector2(15,22),("DISTRICT" if director.districts.active!="" else "ARENA") if arena_id else "CITY MAP",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
	terrain.draw_string(font,Vector2(SIZE.x-81,22),"[M]  HIDE",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#d3bfe8"))
	for block in blocks:
		var level: int = block.get_meta("piece",{}).get("base_level",0)
		var lift := level * CB.Elevation.STEP
		var base := PackedVector2Array()
		var top := PackedVector2Array()
		for corner in _outline():
			base.append(project(block.global_position + corner))
			top.append(project(block.global_position + corner,lift))
		_deck(base,top,level)
		var tiles: int = CB.CellDB.BossCells.SIZE.x if arena_id else CB.CellDB.Network.SIZE
		for i in range(1,tiles):
			var t := float(i)/tiles
			for j in 2:
				terrain.draw_line(top[j].lerp(top[j+1],t),top[(j+3)%4].lerp(top[j+2],t),Color("#ffffff19"),.75,true)
		for body in block.find_children("Footprint*", "CollisionPolygon2D", true, false):
			if body.disabled:
				continue
			var poly := PackedVector2Array()
			for corner in body.polygon:
				poly.append(project(body.to_global(corner),lift))
			if poly.size() >= 3:
				terrain.draw_colored_polygon(poly,Color("#161329"))
		for surface in _surfaces(block):
			var art = surface.get_node("Sprite")
			base.clear()
			top.clear()
			for i in 4:
				base.append(project(art.to_global(art.base[i])))
				top.append(project(art.to_global(art.top[i])))
			_deck(base,top,surface.height/CB.Elevation.STEP,art.start_level != art.level)

func _draw() -> void:
	if not is_instance_valid(actor):
		return
	var level := roundi(actor.height/CB.Elevation.STEP)
	draw_string(ThemeDB.fallback_font,Vector2(130,22),"LEVEL %d" % level,HORIZONTAL_ALIGNMENT_LEFT,-1,16,CYAN)
	if not arena_id:
		for machine in director.stations.machines:
			if is_instance_valid(machine) and not machine.get_meta("spent",false):
				var pos := project(machine.global_position,machine.get_meta("floor_lift",0.0))
				draw_rect(Rect2(pos-Vector2(6,6),Vector2(12,12)),INK)
				draw_rect(Rect2(pos-Vector2(4,4),Vector2(8,8)),CYAN,false,2)
	for foe in get_tree().get_nodes_in_group("npc"):
		if foe.dead or foe.get("_hidden") == true or foe.get("_hijacked") == true:
			continue
		var point := project(foe.global_position,foe.height)
		if not Rect2(Vector2(6,35),SIZE-Vector2(12,41)).has_point(point):
			continue
		if foe.is_in_group("corrupted_rival"):
			var diamond := PackedVector2Array([point+Vector2.UP*10,point+Vector2.RIGHT*10,point+Vector2.DOWN*10,point+Vector2.LEFT*10,point+Vector2.UP*10])
			draw_colored_polygon(diamond.slice(0,4),INK)
			draw_polyline(diamond,Color.WHITE,2.)
			draw_circle(point,5.,Color("#ff2546"))
			continue
		var radius := 7.0 if foe.get("boss_id") != null else 4.5
		draw_circle(point,radius+1.7,INK)
		draw_circle(point,radius,Color("#ff4c60"))
	var here := project(actor.global_position,actor.height)
	if not arena_id:
		for room in director.secrets.rooms:
			var door = room.markers[0]
			if not room.spent and door.seen:
				var marker := project(door.global_position,door.lift)
				if marker.distance_to(here)<24:
					marker.y += 24 if marker.y<CENTER.y else -24
				draw_circle(marker,11,INK)
				draw_string(ThemeDB.fallback_font,marker+Vector2(-6,7),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,20,door.tint)
	if arena_id and director.districts.active=="sky" and is_instance_valid(director.districts.field):
		var field = director.districts.field
		var target := project(field.to_global(field.target()))
		draw_circle(target,10,INK)
		draw_circle(target,7,GOLD)
	if director.events.supply_available:
		var drop := project(director.events.point,director.events.lift)
		if drop.distance_to(here)<24:
			var offset := Vector2(24 if here.x<CENTER.x else -24,0)
			draw_line(drop,drop+offset,Color("59ffce"),2,true)
			drop += offset
		draw_circle(drop,11,INK)
		draw_line(drop-Vector2(7,0),drop+Vector2(7,0),Color("59ffce"),4)
		draw_line(drop-Vector2(0,7),drop+Vector2(0,7),Color("59ffce"),4)
	if is_instance_valid(director.chest):
		var at := project(director.chest.global_position,director.chest.lift)
		# Chest drops are deliberately close to the player. Keep the gold
		# marker readable even when both points project to the same pixel.
		if here.distance_to(at) < 23:
			var offset := Vector2(0,-24 if at.y > CENTER.y else 24)
			draw_line(at,at+offset,GOLD,2,true)
			at += offset
		draw_circle(at,10,INK)
		draw_colored_polygon(PackedVector2Array([at+Vector2.UP*9,at+Vector2.RIGHT*9,at+Vector2.DOWN*9,at+Vector2.LEFT*9]),GOLD)
	var dir: Vector2 = actor.facing_vector()
	var side := dir.orthogonal()
	var arrow := PackedVector2Array([here+dir*12,here-dir*8+side*8,here-dir*4,here-dir*8-side*8])
	draw_circle(here,13,INK)
	draw_colored_polygon(arrow,Color.WHITE)
	draw_circle(here,3,PINK)
