extends Node2D
## A walk-around test level for the map cells: builds a random map of pieces the way a run grows
## one (scripts/map/map_layout.gd), with a wall round it, and lets you walk it. No enemies.
##
##   N         new map (new seed)
##   Esc       back to the main menu
##
## Open scenes/levels/map_test.tscn and run it (F6), or set MAP_SEED in the environment for a
## particular map.

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const MapLayout = preload("res://scripts/map/map_layout.gd")

@export var pieces := 9
@export var first_landmark := ""
@export var map_seed := 0          ## 0 = random

var layout: MapLayout
var _label: Label
var _seed := 0


func _ready() -> void:
	var run := get_node_or_null("/root/Run")
	if run:
		run.loadout_done = true
	_label = Label.new()
	_label.position = Vector2(24, 96)
	_label.add_theme_color_override("font_color", Color(1, 0.75, 0.9))
	_label.add_theme_font_size_override("font_size", 22)
	$HUD.add_child(_label)
	var env := OS.get_environment("MAP_SEED")
	_seed = int(env) if env != "" else (map_seed if map_seed != 0 else randi())
	build()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_N:
			if not first_landmark.is_empty():
				var cell := CellDB.get_cell(first_landmark)
				var landmarks := CellDB.cells_of(cell.theme, "landmark")
				first_landmark = landmarks[(landmarks.find(cell) + 1) % landmarks.size()].id
			_seed = randi()
			build()
		elif event.physical_keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


## Builds a fresh map from the current seed and puts the player at the start.
func build() -> void:
	var world: Node2D = $World
	for c in world.get_children():
		if c.get_meta("map_part", false):
			world.remove_child(c)
			c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	layout = MapLayout.new()
	var themes := CellDB.themes()
	if first_landmark.is_empty():
		layout.place(PieceBuilder.generate(themes[rng.randi() % themes.size()], rng), Vector2i.ZERO)
	else:
		var first := CellDB.get_cell(first_landmark)
		layout.place({"theme": first.theme, "layout": "landmark",
			"cells": [{"id":first.id, "at":Vector2i.ZERO}]}, Vector2i.ZERO)
	var order := [Vector2i.ZERO]
	while layout.pieces.size() < pieces:
		var offer := layout.offer(rng, 3)
		if offer.is_empty():
			break
		var pick: Dictionary = offer[rng.randi() % offer.size()]
		var spots := layout.spots_for(pick)
		if spots.is_empty():
			continue
		var at: Vector2i = spots[rng.randi() % spots.size()]
		layout.place(pick, at)
		order.append(at)
	var floors := []
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	var k := 0
	for at in order:
		var node := PieceBuilder.build(layout.pieces[at], _seed + k * 31)
		node.get_node("Rim").connect_piece(at, layout)
		var o := MapLayout.tile_origin(at)
		node.position = CellBuilder.tile_pos(o.x, o.y)
		node.set_meta("map_part", true)
		node.set_meta("grid", at)
		world.add_child(node)
		var ring := PackedVector2Array()
		for p in PieceBuilder.outline():
			ring.append(p + node.position)
		floors.append(ring)
		lo = Vector2i(mini(lo.x, at.x), mini(lo.y, at.y))
		hi = Vector2i(maxi(hi.x, at.x), maxi(hi.y, at.y))
		k += 1
	world.add_child(_walls(lo, hi))
	# the player at the first piece's first cell
	var first: Dictionary = layout.pieces[Vector2i.ZERO]
	var cell := CellDB.get_cell(first.cells[0].id)
	var p0: Vector2 = Vector2(first.cells[0].at) + cell.spot
	var player := get_node_or_null("Player") as Node2D
	if player:
		player.global_position = CellBuilder.tile_pos(p0.x, p0.y)
		if "on_piece" in player:
			player.on_piece = null
	var nav := $EnemyNavigation
	nav.keep_away = CellBuilder.NAV_KEEP_AWAY
	nav.floor_outline = floors[0]
	nav.extra_floor = floors.slice(1)
	nav.call_deferred("rebake")


# A wall round the edge of every piece side that doesn't touch another piece.
func _walls(lo: Vector2i, hi: Vector2i) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "MapEdge"
	body.set_meta("map_part", true)
	body.collision_mask = 0
	for x in range(lo.x - 1, hi.x + 2):
		for y in range(lo.y - 1, hi.y + 2):
			if layout.has_piece(Vector2i(x, y)):
				continue
			var a := Vector2(x * PieceBuilder.SIZE - 0.5, y * PieceBuilder.SIZE - 0.5)
			var b := a + Vector2(CellDB.BIG)
			var cp := CollisionPolygon2D.new()
			cp.polygon = PackedVector2Array([CellBuilder.tile_pos(a.x, a.y), CellBuilder.tile_pos(b.x, a.y), CellBuilder.tile_pos(b.x, b.y), CellBuilder.tile_pos(a.x, b.y)])
			body.add_child(cp)
	return body


func _process(_delta: float) -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null or layout == null:
		return
	var t := CellBuilder.tile_of(player.global_position)
	var g := Vector2i(floori((t.x + 0.5) / float(PieceBuilder.SIZE)), floori((t.y + 0.5) / float(PieceBuilder.SIZE)))
	var where := "-"
	if layout.has_piece(g):
		var p: Dictionary = layout.pieces[g]
		var local := t - Vector2(MapLayout.tile_origin(g))
		for c in p.cells:
			var cell := CellDB.get_cell(c.id)
			var rel: Vector2 = local - Vector2(c.at)
			if rel.x >= -0.5 and rel.y >= -0.5 and rel.x < cell.size.x - 0.5 and rel.y < cell.size.y - 0.5:
				where = "%s  (%s)" % [cell.name, cell.theme_title]
	_label.text = "MAP TEST   seed %d   %d pieces   N: new map   Esc: menu\nStanding in: %s" % [_seed, layout.pieces.size(), where]
	if not first_landmark.is_empty():
		_label.text = "%s     [N] Next block     [Esc] Menu" % CellDB.get_cell(first_landmark).name
