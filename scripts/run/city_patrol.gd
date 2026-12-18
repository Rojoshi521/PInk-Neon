extends RefCounted
## Explore adjacent blocks until the director assigns a shared pursuit route.
## Keep route choices independent of loot and combat random rolls.
const Grid = preload("res://scripts/map/cell_grid.gd")
const Network = preload("res://scripts/map/cell_network.gd")
const Walkable = preload("res://scripts/walkable.gd")
var city: Array
var visited := {}
var sequence := 0
var slot := 0
var rng := RandomNumberGenerator.new()
var checkpoint: Vector2
var elapsed := 0.
var remaining := 0.
var detour := false
var stepping_clear := false
var searching := false
var search_block := Vector2i.ZERO
var search_point := Vector2.INF
var search_surface: Node
var wide_turns := false
var bridge_search := false
var navigation
var _generation := -1
var _deck: Node
var _exit := {}
var _origin := Vector2.INF
var _sample := Vector2.INF
var _stalled := 0.


# Only distribute route queries. Sight, firing, traversal and following
# the agent's existing path continue on every physics tick.
func due(period: int) -> bool:
	return (Engine.get_physics_frames()+slot)%period == 0


func retarget(current: Vector2, goal: Vector2, pos: Vector2) -> bool:
	var shift := current.distance_squared_to(goal)
	if shift >= 160.*160. or pos.distance_squared_to(current)<36.*36.:
		return true # teleports, new ramps, or the end of the old path
	var distance := pos.distance_squared_to(goal)
	return due(2 if distance < 480.*480. else (4 if distance < 1150.*1150. else 8))


# Measure net movement over several search updates. Sliding back and
# forth between the same two props can fool a velocity check.
func stalled(pos: Vector2, interval: float) -> bool:
	if not searching or pos.distance_to(_sample)>100.:
		_sample = pos
		_stalled = 0.
	else:
		_stalled += interval
	return _stalled>=4.5


func travel_distance(pos: Vector2) -> float:
	return pos.distance_to(_exit.from.pos)+_exit.cost


# Compensate for opposing force in transit. Keep knockback, slowing
# effects, sideways drift and the normal pull in close combat.
func against_current(actor: Node2D, direction: Vector2) -> float:
	if _exit.to.is_empty() and actor.global_position.distance_to(search_point)<850.:
		return 0.
	var terrain = navigation.director.terrain
	var tile: Dictionary = terrain.at(actor.global_position,actor.height)
	if not tile or tile.kind!=actor.terrain_kind:
		return 0.
	var force: Vector2 = terrain.force_at(tile,actor.global_position)*terrain.polarity(tile)
	return clampf(-force.dot(direction),0.,210.)


# Navigate the flat approach with the agent, then cross the shared edge
# directly. An actor on a ramp has no navigation polygon underneath it.
func steering(actor: Node2D, point: Vector2) -> Array:
	if not navigation or (stepping_clear and actor.state==actor.State.WANDER):
		return []
	var deck = actor.on_piece
	if (deck and not deck.modular) or point.distance_squared_to(navigation.destination)>200.*200.:
		return []
	var pos := actor.global_position
	# Share a new pursuit destination over four ticks. Never reuse an exit
	# across a deck change or while approaching the actual crossing.
	var refresh: bool = _generation!=navigation.generation
	if refresh and not _exit.is_empty() and _deck==deck and pos.distance_squared_to(_exit.from.pos)>140.*140.:
		refresh = due(4)
	if refresh or _deck!=deck or (_exit.is_empty() and pos.distance_to(_origin)>45.):
		_origin = pos
		_generation = navigation.generation
		_deck = deck
		_exit = navigation.departure(pos,deck)
	if _exit.is_empty():
		return []
	var next: Dictionary = _exit.to
	if not deck:
		actor._climbing = null
	if next.is_empty():
		return [point,deck!=null and not deck.district]
	if not deck or deck.district:
		var approach: Vector2 = _exit.from.pos
		if pos.distance_to(approach)>28. and pos.distance_to(next.pos)>80.:
			return [approach,false]
		if not deck:
			actor._climbing = next.deck
	if next.deck and not next.deck.district:
		return [next.pos.move_toward(next.deck.global_position,40.),true]
	return [next.pos,true]


# Two street segments can be linked only by an elevated walkway. A partial
# ground path ends at the ledge. Find stairs that actually serve both ends.
func _crossing(actor: Node2D) -> Array:
	var map := actor.get_world_2d().navigation_map
	var pos := actor.global_position
	var deck = actor.on_piece
	if (deck and not deck.modular) or (search_surface and not search_surface.modular):
		return []
	if deck and search_surface:
		return [] # _move_to already routes directly between modular surfaces.
	if not deck and not search_surface and _linked(map,pos,search_point):
		return []
	var starts := []
	var ends := []
	if deck:
		starts.append(deck)
	if search_surface:
		ends.append(search_surface)
	for ramp in actor.get_tree().get_nodes_in_group("elevation"):
		if ramp.base_height != 0.0 or ramp.height <= 0.0:
			continue
		var entry: Vector2 = ramp.entry_point()
		if not deck and _linked(map,pos,entry):
			starts.append(ramp)
		if not search_surface and _linked(map,entry,search_point):
			ends.append(ramp)
	var next: Node = null
	var best := INF
	for first in starts:
		for last in ends:
			var route: Array = first.route_to(last)
			if route.is_empty():
				continue
			var cost: float = pos.distance_to(first.global_position) + route.size()*150.0 + last.global_position.distance_to(search_point)
			if cost < best:
				best = cost
				next = last if deck else first
	if next == null or next == deck:
		return []
	return [next.to_global(next.low_point.lerp(next.high_point, .35)),next]


func _linked(map: RID, a: Vector2, b: Vector2) -> bool:
	var path := NavigationServer2D.map_get_path(map,a,b,true)
	return not path.is_empty() and path[0].distance_to(a) < 90.0 and path[-1].distance_to(b) < 90.0

# Choose one connected step, even when the city bends around a missing block.
func search_step(here: Vector2i) -> Vector2i:
	var queue := [here]
	var first := {here:here}
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		if at == search_block:
			return first[at]
		for axis in Network.AXES:
			var neighbor := at + Vector2i(axis)
			if neighbor in city and not first.has(neighbor):
				first[neighbor] = neighbor if at == here else first[at]
				queue.append(neighbor)
	return here

func _init(placed: Array, index: int):
	city = placed
	slot = index
	rng.seed = 977 * placed.size() + index

static func block(pos: Vector2) -> Vector2i:
	var tile := Vector2(pos.x/Grid.W + pos.y/Grid.H, pos.y/Grid.H - pos.x/Grid.W) * .5
	return Vector2i(((tile + Vector2(.5,.5))/Network.SIZE).floor())

func next_stop(actor: Node2D) -> Array:
	var pos := actor.global_position
	var here := block(pos)
	sequence += 1
	visited[here] = sequence
	var next := here
	var best := INF
	stepping_clear = false
	checkpoint = pos
	elapsed = 0.
	remaining = 18.
	# If the shortest path repeatedly clips a prop, try the centres of
	# the navigation edges instead. Restore normal routing outside a search.
	if not searching:
		wide_turns = false
	elif detour:
		wide_turns = not wide_turns
	actor.agent.path_postprocessing = NavigationPathQueryParameters2D.PATH_POSTPROCESSING_EDGECENTERED if wide_turns else NavigationPathQueryParameters2D.PATH_POSTPROCESSING_CORRIDORFUNNEL
	# A path can keep sending the actor into the same corner. Walk a
	# short, collision-tested step clear before requesting another path.
	if detour and actor.get_slide_collision_count() > 0:
		var normal: Vector2 = actor.get_last_slide_collision().get_normal()
		var sign_turn := -1. if rng.randf() < .5 else 1.
		for angle in [.65,-.65,0.,1.35,-1.35]:
			var step := normal.rotated(angle * sign_turn) * 105.
			if actor.test_move(actor.global_transform,step):
				continue
			var landing := Walkable.level_height(actor.get_tree(),pos+step,actor.on_piece)
			if landing[1] == actor.on_piece and block(pos+step) in city:
				stepping_clear = true
				detour = false
				return [pos+step,actor.on_piece]
	if detour:
		_generation = -1
	if searching and (not detour or navigation) and search_point != Vector2.INF and (search_surface == null or is_instance_valid(search_surface)):
		detour = false
		if bridge_search:
			var crossing := _crossing(actor)
			if not crossing.is_empty():
				return crossing
		return [search_point, search_surface]
	if searching and not detour and search_block in city:
		next = search_step(here)
	elif not detour:
		for dir in Network.AXES:
			var neighbor := here + Vector2i(dir)
			if neighbor not in city:
				continue
			var score: float = visited.get(neighbor,0) + rng.randf()
			if score < best:
				next = neighbor
				best = score
	detour = false
	var map := actor.get_world_2d().navigation_map
	var center := Vector2(next * Network.SIZE) + Network.CENTER
	for attempt in 10:
		var tile := center + Vector2(rng.randf_range(-2.4,2.4),rng.randf_range(-2.4,2.4))
		var point := NavigationServer2D.map_get_closest_point(map,Grid.project(tile.x,tile.y))
		if block(point) != next or pos.distance_to(point) < 100.:
			continue
		if actor.on_piece == null:
			var path := NavigationServer2D.map_get_path(map, pos, point, true)
			if path.is_empty() or path[-1].distance_to(point) > 8.0:
				continue
		var floor_at := Walkable.level_height(actor.get_tree(),point)
		if floor_at[1] == null or floor_at[1].district:
			return [point,floor_at[1]]
	return [pos,actor.on_piece]

# Sliding by a pixel per frame can fool an instantaneous speed check.
func blocked(pos: Vector2, delta: float) -> bool:
	elapsed += delta
	remaining -= delta
	if elapsed < 1.6:
		return false
	detour = checkpoint.distance_to(pos) < 35. or remaining <= 0.
	elapsed = 0.
	checkpoint = pos
	return detour
