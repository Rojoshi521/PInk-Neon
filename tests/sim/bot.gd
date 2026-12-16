extends Node
## Plays a run on a cell-built map (scenes/levels/cell_run.tscn) through the real player, the
## way a reasonable player would: picks the nearest enemy, closes in along the enemies' own
## pathfinding when it has no shot, backs off when they get close, otherwise strafes and fires;
## uses its augments and equipment when enemies are in range; walks to the chest, opens it, and
## picks chips and map pieces at random. Used by tests/sim/sim_runs.gd.

const Walkable = preload("res://scripts/walkable.gd")

var player: CharacterBody2D
var director: Node
var rng := RandomNumberGenerator.new()

var _strafe := 1.0
var _strafe_t := 0.0
var _ability_t := 0.0
var _fire_toggle := false
var _last_pos := Vector2.ZERO
var _stuck_t := 0.0
var _side_t := 0.0
var _stuck_count := 0
var _escape := Vector2.RIGHT
var _progress_origin := Vector2.INF
var _progress_time := 0.0
var _wide_route := false
var _path: PackedVector2Array = []
var _path_t := 0.0
var _path_goal := Vector2.INF
var _interact_t := 0.0
var _chest_for: Node = null
var _chest_spots: Array = []
var _chest_try := 0
var _chest_t := 0.0

## What happened, for the run record.
var damage_taken := 0.0
var _last_hp := -1.0
var shots := 0
var abilities_used := 0
var range_factor := 0.8
var tactical_mobility := false
var wait_for_drop_from := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# act before the player each frame, so a fresh click (semi-automatic pistol) registers
	process_physics_priority = -100


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or director == null or not is_instance_valid(director):
		return
	if player.dead:
		_release_all()
		return
	var hp: float = player.health + player.shield
	if _last_hp >= 0.0 and hp < _last_hp:
		damage_taken += _last_hp - hp
	_last_hp = hp
	if director.unlocks.visible:
		_release_all()
		director.unlocks.action.pressed.emit()
		return
	if is_instance_valid(director.picker) and director.picker.get_script()==director.PrestigeMenu:
		_release_all()
		if not director.picker.closing: director.picker.choose(rng.randi_range(0,2))
		return
	# pickers pause the game: choose at random
	if director.picker != null and is_instance_valid(director.picker):
		_release_all()
		if director.picker.get_script() == director.PiecePicker and not director.picker.sites.is_empty():
			var sites: Array = director.picker.sites.keys()
			director.picker.select_site(sites[rng.randi() % sites.size()])
		if director.picker._cards.is_empty():
			return
		director.picker.choose(rng.randi() % director.picker._cards.size())
		return
	if is_instance_valid(director.stations.menu):
		director.stations.close()
		return
	if get_tree().paused:
		return
	if player.weapon() == "":
		player.weapon_index = maxi(1, player.weapon_slots.find(get_meta("weapon", "rifle")))
	match director.phase:
		director.Phase.FIGHT:
			_fight(delta)
		director.Phase.CHEST:
			_go_to_chest(delta)
		_:
			_release_all()


# ---------------------------------------------------------------- fighting

func _fight(delta: float) -> void:
	# the target: the nearest enemy we have a clear shot at, else the nearest one
	var pos: Vector2 = player.global_position
	var target: Node2D = null
	var nearest: Node2D = null
	var bd := INF
	var nd := INF
	for e in (director.stations.guards if director.stations.encounter != "" else director.alive):
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		var dd: float = pos.distance_to(e.global_position)
		if dd < nd:
			nd = dd
			nearest = e
		if dd < bd and dd < 1100.0 and _clear_shot(pos, e):
			bd = dd
			target = e
	var sees := target != null
	if target == null:
		target = nearest
	if target == null:
		_move(Vector2.ZERO)
		_set_fire(false)
		return
	var tpos: Vector2 = target.global_position
	var d := pos.distance_to(tpos)
	var th: float = target.get("height") if target.get("height") != null else 0.0
	player.aim_override = tpos + Vector2(0, -th - 100.0)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = rng.randf_range(0.6, 1.6)
		_strafe = -_strafe if rng.randf() < 0.6 else _strafe
	var want := Vector2.ZERO
	if not sees:
		# nothing to shoot: go and find them
		Input.action_release("aim")
		want = _path_dir(tpos, delta)
	else:
		# shooting: aim down the sights (far more accurate), strafe so their slow bullets miss,
		# back off if they get close, close in if they're far
		Input.action_press("aim")
		var to := (tpos - pos).normalized()
		if d < 300.0:
			want = (-to + to.orthogonal() * _strafe * 0.7).normalized()
		elif d > 700.0:
			want = _path_dir(tpos, delta)
		else:
			want = (to.orthogonal() * _strafe + to * (0.25 if d > 550.0 else 0.0)).normalized()
	_move(_unstick(want, delta))
	_set_fire(sees and d < player.weapon_range() * range_factor)
	# someone right on top of us: dash away
	Input.action_release("dash")
	if nearest and nd < 170.0 and player.dash_charges > 0 and player.dash_timer <= 0.0:
		_move((pos - nearest.global_position).normalized())
		Input.action_press("dash")
	# abilities and equipment, a little apart from each other
	_ability_t -= delta
	if _ability_t <= 0.0 and d < 700.0 and sees:
		_ability_t = 0.45
		_use_one()
	if player.abilities and player.abilities.overdrive_ready:
		player.abilities.try_overdrive()


func _use_one() -> void:
	var ab = player.abilities
	if ab == null:
		return
	var order := [0, 1, 2, 3, 4]
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for i in order:
		if ab.slots[i] == "" or ab.charges[i] <= 0 or player._vaulting:
			continue
		var before: int = ab.charges[i]
		var original_aim = player.aim_override
		if tactical_mobility and ab.slots[i] in ["blink","kinetic_slam","thruster_pack"]:
			var foe := _nearest_enemy()
			if not foe:
				continue
			var offset := foe.global_position - player.global_position
			if ab.slots[i] == "kinetic_slam":
				if offset.length() > 380:
					continue
				player.aim_override = foe.global_position - Vector2(0,80+player.height)
			elif offset.length() > 280:
				continue
			elif ab.slots[i] == "blink":
				player.aim_override = player.global_position - offset.normalized()*320 - Vector2(0,80+player.height)
		if i == ab.EQ:
			ab.use_equipment()
		else:
			ab.use(i)
		player.aim_override = original_aim
		if ab.charges[i] < before:
			if has_method("record_cast"):
				call("record_cast",ab.slots[i])
			abilities_used += 1
			return


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var bd := INF
	for e in director.alive:
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		var d: float = player.global_position.distance_squared_to(e.global_position)
		if d < bd:
			bd = d
			best = e
	return best


# Nothing solid in between on the floor (the same test the enemies use to see the player).
func _clear_shot(from: Vector2, target: Node2D) -> bool:
	var space := player.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(from, target.global_position, 1, [player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var c: Node = hit.collider
	return c == target or c.is_in_group("npc")


func _set_fire(on: bool) -> void:
	if not on:
		Input.action_release("fire")
		return
	var stats: Dictionary = player.weapon_stats[player.weapon()]
	if stats.automatic:
		Input.action_press("fire")
	else:
		# semi-automatic: a fresh click each shot
		_fire_toggle = not _fire_toggle
		if _fire_toggle:
			Input.action_press("fire")
		else:
			Input.action_release("fire")
	shots += 1


# ---------------------------------------------------------------- the chest

func _go_to_chest(delta: float) -> void:
	_set_fire(false)
	Input.action_release("aim")
	var chest: Node2D = director.chest
	if chest == null or not is_instance_valid(chest):
		_move(Vector2.ZERO)
		return
	# A falling chest cannot be opened yet. Avoid stepping off a ledge to
	# find an approach point when the current position is already in reach.
	if chest._near or (get_node("/root/Run").round_num >= wait_for_drop_from and chest.within_reach(player)):
		_move(Vector2.ZERO)
		if not chest._near:
			return
		_interact_t -= delta
		if _interact_t <= 0.0:
			_interact_t = 0.3
			var ev := InputEventAction.new()
			ev.action = "interact"
			ev.pressed = true
			chest._unhandled_input(ev)     # (simulated key presses don't reach nodes when headless)
		return
	# head for open floor beside the chest (it can land right behind a prop); if that doesn't
	# work out, try another side
	var map := player.get_world_2d().navigation_map
	if _chest_spots.is_empty() or _chest_for != chest:
		_chest_for = chest
		_chest_spots.clear()
		_chest_try = 0
		_chest_t = 0.0
		for k in 8:
			var want: Vector2 = chest.global_position + Vector2.RIGHT.rotated(k * TAU / 8.0) * Vector2(70.0, 35.0)
			var p := NavigationServer2D.map_get_closest_point(map, want)
			if p.distance_to(want) < 30.0:
				_chest_spots.append(p)
		_chest_spots.sort_custom(func(a, b): return a.distance_to(player.global_position) < b.distance_to(player.global_position))
		if _chest_spots.is_empty():
			_chest_spots.append(NavigationServer2D.map_get_closest_point(map, chest.global_position))
	_chest_t += delta
	if _chest_t > 3.0:
		_chest_t = 0.0
		_chest_try += 1
	var goal: Vector2 = _chest_spots[_chest_try % _chest_spots.size()]
	_move(_unstick(_path_dir(goal, delta), delta))


# ---------------------------------------------------------------- moving

# The way to go toward a point, along the enemies' navigation (refreshed every half second).
func _path_dir(goal: Vector2, delta: float, destination: Node = null) -> Vector2:
	var pos: Vector2 = player.global_position
	# Ground paths don't describe how to leave a landing. Feed screen-space
	# input through the same stair guidance used by a human player.
	var deck = player.on_piece
	if deck and deck.district and deck.height_at(goal) < 0.0 and (not destination or not destination.modular):
		var exit_route: Array = deck.route_to_ground()
		if exit_route.size() > 1:
			var exit_edge: Vector2 = deck.connections[exit_route[1]]
			if pos.distance_to(exit_edge) < 110.0:
				return pos.direction_to(exit_edge.move_toward(exit_route[1].global_position,40.0))
			goal = exit_edge.move_toward(deck.global_position,65.0)
	if destination and destination != deck:
		if deck and deck.modular and destination.modular:
			var connected: Array = deck.route_to(destination)
			if connected.size() > 1:
				var seam: Vector2 = deck.connections[connected[1]]
				if not deck.district or pos.distance_to(seam) < 110.0:
					return pos.direction_to(seam.move_toward(connected[1].global_position, 40.0))
				goal = seam.move_toward(deck.global_position, 65.0)
		elif not deck:
			if destination.modular:
				var down: Array = destination.route_to_ground()
				if not down.is_empty():
					destination = down.back()
			goal = destination.entry_point()
			if pos.distance_to(goal) < 75.0:
				return destination.drawn_up_dir(pos)
	if deck and not deck.district and deck.height_at(goal) < 0.0:
		_path_t = 0.0
		if deck.modular:
			var route: Array = deck.route_to_ground()
			if route.size() > 1:
				var edge: Vector2 = deck.connections[route[1]]
				return pos.direction_to(edge.move_toward(route[1].global_position, 24.0))
		if not deck.on_landing(pos) or pos.distance_to(deck.high_global()) < 35.0:
			return -deck.drawn_up_dir(pos)
		return pos.direction_to(deck.high_global())
	_path_t -= delta
	if _path_t <= 0.0 or _path_goal.distance_to(goal) > 120.0 or _path.is_empty():
		_path_t = 0.5
		_path_goal = goal
		var map := player.get_world_2d().navigation_map
		_path = NavigationServer2D.map_get_path(map, pos, goal, not _wide_route)
		# off the walkable mesh (squeezed somewhere narrow): get back onto it first
		var on_mesh := NavigationServer2D.map_get_closest_point(map, pos)
		if pos.distance_to(on_mesh) > 12.0 and (_path.is_empty() or _path[_path.size() - 1].distance_to(goal) > 80.0):
			_path = PackedVector2Array([on_mesh])
	var turn_distance := clampf(player.walk_speed * delta * .65, 14.0, 38.0)
	while _path.size() > 1 and pos.distance_to(_path[0]) < turn_distance:
		_path.remove_at(0)
	if _path.is_empty():
		return (goal - pos).normalized()
	return (_path[0] - pos).normalized()


# Caught on a corner: step sideways for a moment.
func _unstick(want: Vector2, delta: float) -> Vector2:
	Input.action_release("vault")
	if want == Vector2.ZERO:
		return want
	var pos: Vector2 = player.global_position
	# Catch oscillation at corners as well as complete immobility.
	if pos.distance_to(_progress_origin) > 100.0:
		_progress_origin = pos
		_progress_time = 0.0
	_progress_time += delta
	if _progress_time > 2.0:
		_progress_time = 0.0
		_path_t = 0.0
		_wide_route = not _wide_route
		_stuck_count = 3
		_side_t = 0.65
		_escape = want.orthogonal() * _strafe
		if player.get_slide_collision_count() > 0:
			var normal: Vector2 = player.get_last_slide_collision().get_normal()
			_escape = (normal * .5 + normal.orthogonal() * _strafe).normalized()
		if player.on_piece or player.get_slide_collision_count() > 0:
			Input.action_press("vault")
			return want
	_stuck_t += delta
	if _stuck_t > 0.3:
		if pos.distance_to(_last_pos) < 6.0 and _side_t <= 0.0:
			_stuck_count += 1
			_side_t = 0.35 if _stuck_count < 3 else 0.6
			_escape = Vector2.RIGHT.rotated(rng.randf() * TAU)
			_strafe = -_strafe
		elif pos.distance_to(_last_pos) >= 20.0:
			_stuck_count = 0
		_last_pos = pos
		_stuck_t = 0.0
	if _side_t > 0.0:
		_side_t -= delta
		if _stuck_count >= 3:
			# wedged in a corner: try a random way out each time
			return _escape
		return (want * 0.3 + want.orthogonal() * _strafe).normalized()
	return want


func _move(dir: Vector2) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if dir.x > 0.01:
		Input.action_press("move_right", dir.x)
	if dir.x < -0.01:
		Input.action_press("move_left", -dir.x)
	if dir.y > 0.01:
		Input.action_press("move_down", dir.y)
	if dir.y < -0.01:
		Input.action_press("move_up", -dir.y)


func _release_all() -> void:
	Input.action_release("vault")
	_move(Vector2.ZERO)
	for a in ["fire", "aim", "sprint", "dash", "crouch"]:
		Input.action_release(a)
