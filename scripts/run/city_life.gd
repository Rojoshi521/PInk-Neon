extends Node2D
## Cosmetic state belongs to this run. The blocks remain in the world even
## while the player visits a separate boss arena or district.
const Block = preload("res://scripts/run/living_block.gd")
const Patrol = preload("res://scripts/run/city_patrol.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
var blocks := {}
var director
var clock := 0.
var redraw_in := 0.
var victories := []


func _ready():
	director = get_parent()
	add_to_group("city_life")
	set_process(DisplayServer.get_name()!="headless")


func register(node: Node2D):
	var grid: Vector2i = node.get_meta("grid")
	var block := Block.new()
	block.name = "StreetLife"
	node.add_child(block)
	blocks[grid] = block
	block.setup(node,director.terrain,hash(grid)^director.rng.seed,blocks.size()-1)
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
			current.back.queue_redraw()


func _process(delta: float):
	clock += delta
	redraw_in -= delta
	if redraw_in>0 or director.arena:
		return
	redraw_in = 1./30.
	var bounds := get_canvas_transform().affine_inverse()*get_viewport_rect()
	var player = director._player()
	if not player:
		return
	for grid in blocks:
		var block: Node2D = blocks[grid]
		var window := Rect2(block.global_position+Vector2(-1330,-720-block.lift),Vector2(2660,1850))
		if window.intersects(bounds):
			block.animate(clock,player,director.phase==director.Phase.FIGHT and director.districts.active=="")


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
