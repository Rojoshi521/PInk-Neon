extends Node2D
## Goes on the node that holds the level's terrain (World). When the player walks behind a
## piece of terrain - a building, stairs, a lamp, rubbish - that piece turns partly
## see-through so you can still see him, and turns solid again when he comes out.
##
## Pieces made of several strips (walls, big structures) fade together: strips carry a
## "piece" tag (metadata) naming the piece they belong to.

@export_range(0.0, 1.0) var hidden_alpha := 0.26   ## How see-through hidden-behind terrain gets.
@export var fade_speed := 9.0                       ## How quickly it fades in and out.

var _by_grid := {}
var _active: Dictionary
var _filter_city := false
var _visible_groups := []
var _groups := {}     # piece name -> [nodes]


func _ready() -> void:
	rescan()
	# map pieces added during a run (cell-built maps) are picked up too
	child_entered_tree.connect(func(_n): _rescan_soon(), CONNECT_DEFERRED)


var _rescan_queued := false

func _rescan_soon() -> void:
	if _rescan_queued:
		return
	_rescan_queued = true
	await get_tree().process_frame
	_rescan_queued = false
	rescan()


## Collects the pieces that can fade. Map cells (nodes marked "container") are looked into.
func rescan() -> void:
	_groups.clear()
	_by_grid.clear()
	_collect(self, "")
	_select_groups()


func set_active_cells(cells: Dictionary) -> void:
	_filter_city = true
	_active = cells
	_select_groups()


func _select_groups() -> void:
	_visible_groups.clear()
	for grid in _by_grid:
		if grid == null or not _filter_city or _active.has(grid):
			_visible_groups.append_array(_by_grid[grid])


func _collect(parent: Node, prefix: String, grid = null) -> void:
	for c in parent.get_children():
		if not (c is Node2D):
			continue
		if c.get_meta("container", false):
			_collect(c, prefix + String(c.name) + "/", c.get_meta("grid") if c.has_meta("grid") else grid)
			continue
		var key := String(c.get_meta("piece", ""))
		if key == "":
			if c is Sprite2D or c.has_node("Sprite"):
				key = prefix + String(c.name)
			else:
				continue
		elif prefix != "":
			key = prefix + key
		if not _groups.has(key):
			_groups[key] = []
			if not _by_grid.has(grid):
				_by_grid[grid] = []
			_by_grid[grid].append(_groups[key])
		_groups[key].append(c)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var raised: float = player.get("height") if player.get("height") != null else 0.0
	var on_piece = player.get("on_piece")
	if player.get("_vault_lift")!=null:
		raised += player._vault_lift
	# The player's body on screen.
	var body := Rect2(player.global_position + Vector2(-44, -202 - raised), Vector2(88, 198))
	var feet_y := player.global_position.y
	var director = get_tree().get_first_node_in_group("run_director")
	# Workshop playtests use a station hub without city routes.
	var routes = director.get("routes") if director else null
	var wall = routes.active_wall() if routes else null
	var step := fade_speed * delta
	for group in _visible_groups:
		var hide := false
		for n in group:
			if not is_instance_valid(n) or n==on_piece:
				continue
			var ahead: bool = n.global_position.y>feet_y
			if not ahead and not is_instance_valid(wall): continue
			var bounds := _screen_rect(n)
			if (ahead and bounds.intersects(body)) or (is_instance_valid(wall) and wall.blocked_by(bounds)):
				hide = true
				break
		var target := hidden_alpha if hide else 1.0
		for n in group:
			if is_instance_valid(n):
				n.modulate.a = move_toward(n.modulate.a, target, step)


func _screen_rect(n: Node2D) -> Rect2:
	var s: Node2D = n if n is Sprite2D else n.get_node_or_null("Sprite")
	if s == null or not s.has_method("get_rect"):
		return Rect2()
	return s.global_transform * s.get_rect()
