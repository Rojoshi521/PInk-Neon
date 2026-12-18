extends Node2D
## Cosmetic state belongs to this run. The blocks remain in the world even
## while the player visits a separate boss arena or district.
const Block = preload("res://scripts/run/living_block.gd")
const Patrol = preload("res://scripts/run/city_patrol.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
var blocks := {}
var director
var clock := 0.
const Graphics = preload("res://scripts/graphics.gd")
var rain := ShaderMaterial.new()
var _particles := -1
var active := {}
var _camera := Rect2()
var _focus := Vector2i.ZERO
var _changed := true
var _arena := false
var victories := []


func _ready():
	director = get_parent()
	rain.shader = preload("res://scripts/shaders/street_rain.gdshader")
	add_to_group("city_life")
	set_process(DisplayServer.get_name()!="headless")


func register(node: Node2D):
	var grid: Vector2i = node.get_meta("grid")
	var block := Block.new()
	block.name = "StreetLife"
	node.add_child(block)
	blocks[grid] = block
	_changed = true
	block.setup(node,director.terrain,hash(grid)^director.rng.seed,blocks.size()-1,rain)
	block.rain_density(Graphics.particles)
	# Rebuild the tunnel ends when adjoining blocks extend the rail.
	for at in [grid,grid+Vector2i.DOWN]:
		for pos in [at,at+Vector2i.LEFT,at+Vector2i.RIGHT]:
			if not blocks.has(pos):
				continue
			var current = blocks[pos]
			current.exposed = not blocks.has(pos+Vector2i.UP)
			for i in 2:
				var near: Vector2i = pos+[Vector2i.LEFT,Vector2i.RIGHT][i]
				current.portals[i] = not blocks.has(near) or blocks.has(near+Vector2i.UP) or blocks[near].lift!=current.lift
			current.refresh_rail()


# Only hide the artwork. Cells stay in the physics and navigation maps,
# and pickups, lamp timers, hazards and enemies keep their normal updates.
func update_active(player, bounds: Rect2):
	var focus := Patrol.block(player.global_position)
	if not _changed and _arena == (director.arena != null) and focus == _focus \
			and bounds.size.is_equal_approx(_camera.size) and bounds.position.distance_squared_to(_camera.position) < 96.*96.:
		return
	_arena = director.arena != null
	_camera = bounds
	_focus = focus
	var visible_area := bounds.grow(384.)
	var next := {}
	if not _arena:
		for grid in blocks:
			var block = blocks[grid]
			var offset: Vector2i = (grid - focus).abs()
			if maxi(offset.x, offset.y) <= 1 or visible_area.intersects(block.window):
				next[grid] = block
	if _changed or next != active:
		for grid in blocks:
			if _changed or active.has(grid) != next.has(grid):
				blocks[grid].get_parent().visible = next.has(grid)
		active = next
		director._world().set_active_cells(active)
	_changed = false


func _process(delta: float):
	clock += delta
	var player = director._player()
	if not player:
		return
	var bounds := get_canvas_transform().affine_inverse()*get_viewport_rect()
	update_active(player, bounds)
	if _arena:
		return
	if _particles != Graphics.particles:
		_particles = Graphics.particles
		for block in blocks.values():
			block.rain_density(_particles)
	if _particles>0:
		rain.set_shader_parameter("elapsed",clock)
	var rate := 1. if Graphics.ambient==2 else (.65 if Graphics.ambient==1 else .33)
	var combat: bool = director.phase==director.Phase.FIGHT and director.districts.active==""
	for grid in active:
		var block = active[grid]
		if not bounds.intersects(block.window):
			continue
		# Carriages crossing a seam must use the same frame on both blocks.
		if Graphics.ambient==2 or floori(clock*30.*rate)!=floori((clock-delta)*30.*rate):
			block.update_train(clock,bounds)
		var distance: int = (grid - _focus).length_squared()
		var hz := rate*(30. if distance == 0 else (15. if distance <= 2 else 8.))
		# Offset the animation ticks so entering a new street doesn't force
		# the entire viewport to redraw on the same frame.
		if floori((clock+block.phase)*hz) != floori((block.clock+block.phase)*hz):
			block.animate(clock,player,combat)


# Clip cosmetic impacts to the actual ray travel so a pane behind cover
# never breaks. The display and window don't intercept combat rays.
func shot(from: Vector2, to: Vector2, height: float):
	if director.arena:
		return
	var a := Patrol.block(from)
	var b := Patrol.block(to)
	if blocks.has(a):
		blocks[a].shot(from,to,height)
	if a!=b and blocks.has(b):
		blocks[b].shot(from,to,height)


func blast(point: Vector2, radius: float, lift := -1.):
	if director.arena or not blocks.has(Patrol.block(point)):
		return
	var primary = blocks[Patrol.block(point)]
	if lift<0:
		lift = primary.surface_height(point)
	primary.scorch(point,clampf(radius*.58,32.,136.),lift)
	for block in blocks.values():
		if absf(block.lift-lift)<28 and block.global_position.distance_squared_to(point)<pow(1520.+radius,2):
			block.damage_near(point,radius)


func debris(point: Vector2, lift: float):
	var grid := Patrol.block(point)
	if not director.arena and blocks.has(grid):
		blocks[grid].scorch(point,65.,lift,true)


func victory(id: String):
	var title: String = "ARCHITECT" if id=="architect" else CB.CellDB.BossCells.SPECS[id][0].to_upper()
	if title in victories:
		return
	victories.append(title)
	# Boss arenas are temporary. Tag the street the player will return to.
	var grid := Patrol.block(director.return_position)
	if not blocks.has(grid):
		grid = director.newest
	blocks[grid].tag(title)
	if grid!=director.newest:
		blocks[director.newest].tag(title)
