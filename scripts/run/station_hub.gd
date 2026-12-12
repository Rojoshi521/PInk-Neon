extends CanvasLayer
## One controller per playable world. Palette thumbnails and piece previews
## never register. All mutable offers / spent flags belong to the placed prop.
const DB = preload("res://scripts/run/station_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const Pickup = preload("res://scripts/run/scrap_pickup.gd")
const Nav = preload("res://scripts/enemy_navigation.gd")
const Menu = preload("res://scripts/run/station_menu.gd")
const RARE := ["darkwalker", "chain_reaction", "afterimage", "reboot", "barrier", "vampire", "resuscitation", "overcharge"]
const MINT := Color("65ffff")
const GOLD := Color("ffd17f")
const PINK := Color("ff77bf")
const ZONE_RADIUS := 365.0
const HOLD_SECONDS := 8.0
const BOUNTY_TIME := 40.0

var player: Node2D
var director: Node
var terrain: Node2D
var machines := []
var economy := false
var menu: Control
var hud: Control
var next_color := ""
var next_power := ""
var next_bounty := ""
var bounty := ""
var elapsed := 0.0
var initial_dashes := 0
var chest_bonus := 0
var affected := []
var encounter := ""
var guards := []
var zone: Node2D
var held := 0.0
var message := ""
var time_left := 0.0
var _cursor := Input.MOUSE_MODE_VISIBLE


func setup(actor: Node2D, world: Node2D, owner_director: Node = null) -> void:
	layer = 15
	player = actor
	terrain = world
	director = owner_director
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	add_child(hud)
	if director:
		for cell in CB.CellDB.all_cells():
			if cell.props.any(func(pr): return pr[0].begins_with(DB.PREFIX)):
				economy = true
				break
	else:
		add_to_group("run_director")
		register(terrain)
		# Same navigation system as F5 so optional fights can run in F6.
		if not machines.is_empty():
			var nav := Nav.new()
			nav.keep_away = CB.NAV_KEEP_AWAY
			nav.floor_outline = CB.outline(terrain.get_meta("workshop_size"))
			nav.props_path = NodePath("../" + str(terrain.name))
			terrain.get_parent().add_child(nav)


func register(piece: Node2D) -> void:
	for body in piece.find_children("*", "StaticBody2D", true, false):
		if body.has_meta("station"):
			machines.append(body)
			economy = true


func _available() -> bool:
	return is_instance_valid(player) and not player.dead and (not director or
		director.phase in [director.Phase.FIGHT, director.Phase.CHEST])


func nearest() -> Node2D:
	if not _available() or not encounter.is_empty() or player.height > 50.0:
		return null
	var distance := 148.0
	var found: Node2D
	for body in machines:
		if not is_instance_valid(body) or body.get_meta("spent",false):
			continue
		# Measure to the edge of the actual footprint, even on resized props.
		var delta := CB.tile_of(player.global_position - body.global_position).abs()
		var span: Vector2 = body.get_meta("station_span")
		var d := (delta - span * .5).max(Vector2.ZERO).length() * 181.0
		if d < distance:
			found = body
			distance = d
	return found


func _by_chest() -> bool:
	return director and is_instance_valid(director.chest) and director.chest._near


func _input(event: InputEvent) -> void:
	if not _available() or menu or get_tree().paused:
		return
	var use := event.is_action_pressed("interact")
	var alt: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B
	if not use and not alt:
		return
	if director and director.chest and director.chest._opened:
		return
	if not encounter.is_empty():
		if use:
			get_viewport().set_input_as_handled()
			notice("Finish the encounter to open the chest.")
		return
	if use and _by_chest():
		return
	var station := nearest()
	if station:
		get_viewport().set_input_as_handled()
		open(station)


func open(station: Node2D) -> void:
	if menu or station.get_meta("spent", false) or get_tree().paused:
		return
	_cursor = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	hud.hide()
	menu = Menu.new()
	add_child(menu)
	menu.setup(self, station)


func close() -> void:
	if menu:
		menu.hide()
		menu.queue_free()
		menu = null
		hud.show()
		Input.mouse_mode = _cursor
		get_tree().paused = false


func _exit_tree() -> void:
	if menu:
		Input.mouse_mode = _cursor
		get_tree().paused = false


func notice(text: String) -> void:
	message = text
	time_left = 4.0


func _process(delta: float) -> void:
	time_left -= delta
	if bounty != "":
		elapsed += delta
	if encounter == "vault":
		var d: Vector2 = (player.global_position - zone.global_position) * Vector2(1,2)
		if d.length() <= ZONE_RADIUS:
			held += delta
		if guards.is_empty() and held >= HOLD_SECONDS:
			_finish_encounter()
	hud.queue_redraw()


func _line(text: String, center: Vector2, color: Color, size := 21) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := center - Vector2(w * .5,0)
	hud.draw_rect(Rect2(at - Vector2(14, size+5), Vector2(w+28,size+15)), Color(.04,.025,.10,.9))
	hud.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_hud() -> void:
	if not economy or not _available():
		return
	var viewport := hud.get_viewport_rect().size
	var x := viewport.x * .5
	_line("%d SCRAP" % Run.scrap, Vector2(viewport.x-(110 if director else 322),48), GOLD)
	var station := nearest()
	if station:
		var key := "B" if _by_chest() else "E"
		_line("[%s]   %s" % [key, DB.ITEMS[station.get_meta("station")][0]], Vector2(x,viewport.y-202), MINT)
	var info := ""
	if encounter in ["vault", "beacon"]:
		info = "ELITE BEACON    /    Defeat the elite" if encounter == "beacon" else "VAULT    /    Hold the ring %.1f / 8s    /    %d guards" % [minf(held,HOLD_SECONDS), guards.size()]
	elif bounty != "":
		if bounty == "fast":
			info = "BOUNTY    /    Clear in 40s    /    %.1fs" % elapsed
		else:
			info = "BOUNTY    /    No dashes" if Run.dashes == initial_dashes else "BOUNTY    /    Dash used"
	elif next_bounty != "":
		info = "NEXT BOUNTY    /    " + ("No dashes" if next_bounty == "steady" else "Clear in 40s")
	if info != "":
		_line(info, Vector2(x,148), PINK, 19)
	if time_left > 0.0:
		_line(message, Vector2(x,viewport.y-252), GOLD, 20)


func start_round(new_piece: Node2D) -> void:
	bounty = next_bounty
	next_bounty = ""
	elapsed = 0.0
	initial_dashes = Run.dashes
	chest_bonus = 1 if next_power == "bonus" else 0
	var lamps := []
	for lamp in get_tree().get_nodes_in_group("light_fixture"):
		if terrain.is_ancestor_of(lamp) and lamp.has_method("set_grid") and not lamp.is_broken():
			lamps.append(lamp)
	# If several lights are active, leave one working on the new piece.
	lamps.sort_custom(func(a,b): return new_piece.is_ancestor_of(a) and not new_piece.is_ancestor_of(b))
	for i in lamps.size():
		var lamp = lamps[i]
		var dark := next_power == "dark" and (i > 0 or lamps.size() == 1)
		var tint := next_color if new_piece.is_ancestor_of(lamp) else ""
		if dark or tint != "":
			lamp.set_grid(dark, tint)
			affected.append(lamp)
	next_power = ""
	next_color = ""


func end_round() -> void:
	for lamp in affected:
		if is_instance_valid(lamp):
			lamp.set_grid(false, "")
	affected.clear()
	if bounty != "":
		if (bounty == "steady" and initial_dashes == Run.dashes) or (bounty == "fast" and elapsed < BOUNTY_TIME):
			reward("Bounty complete")
		else:
			notice("Bounty missed")
		bounty = ""


func reward(reason: String) -> void:
	var pool := RARE.filter(func(id): return not Run.has(id))
	if pool.is_empty():
		Run.scrap += 30
		notice(reason + "   /   Rare set complete   +30 Scrap")
	else:
		var id: String = pool.pick_random()
		Run.add_chip(id)
		notice(reason + "   /   Rare chip   " + Chips.get_chip(id).name)


func on_enemy_down(npc: Node) -> void:
	if economy:
		var pickup := Pickup.new()
		pickup.player = player
		pickup.position = npc.position
		npc.get_parent().add_child(pickup)
	if guards.has(npc):
		guards.erase(npc)
		if guards.is_empty() and encounter == "beacon":
			_finish_encounter()
		elif guards.is_empty() and encounter == "practice":
			end_round()
			encounter = ""


func _finish_encounter() -> void:
	if zone:
		zone.queue_free()
		zone = null
	reward("Vault unlocked" if encounter == "vault" else "Elite defeated")
	encounter = ""


func _draw_zone() -> void:
	if zone:
		zone.draw_circle(Vector2.ZERO, ZONE_RADIUS, Color(.12,1,.87,.08))
		zone.draw_arc(Vector2.ZERO, ZONE_RADIUS, 0, TAU, 96, MINT, 5, true)


func start_encounter(kind: String, station: Node2D) -> bool:
	var nav_map := player.get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(nav_map) == 0:
		return false
	var used := []
	var parent := player.get_parent()
	for i in (1 if kind == "beacon" else 3):
		var spot = null
		if director:
			spot = director._spawn_spot(player, nav_map, used)
		else:
			# Workshop cells may be as small as 3 x 3.
			var dim: Vector2i = terrain.get_meta("workshop_size")
			var best := 100.0
			for j in 50:
				var want := CB.tile_pos(randf_range(-.25,dim.x-.75),randf_range(-.25,dim.y-.75))
				var pos := NavigationServer2D.map_get_closest_point(nav_map,want)
				var distance := pos.distance_to(player.global_position)
				if distance > best and not used.any(func(p): return p.distance_to(pos) < 85):
					var path := NavigationServer2D.map_get_path(nav_map,pos,player.global_position,true)
					if not path.is_empty() and path[-1].distance_to(player.global_position) < 80:
						spot = pos
						best = distance
		if spot == null:
			continue
		used.append(spot)
		var enemy_kind := "overseer" if kind == "beacon" else "h1"
		var scene: PackedScene
		if director:
			scene = director._enemy_scene(enemy_kind)
		else:
			scene = load("res://scenes/characters/overseer.tscn" if kind == "beacon" else "res://scenes/characters/guard_h1.tscn")
		var enemy = scene.instantiate()
		enemy.respawn_time = 0.0
		enemy.max_health *= Run.enemy_health_mult()
		enemy.position = spot
		parent.add_child(enemy)
		guards.append(enemy)
	if guards.is_empty():
		return false
	encounter = kind
	if kind == "vault":
		held = 0.0
		zone = Node2D.new()
		zone.position = station.global_position
		zone.scale.y = .5
		zone.z_index = -6
		zone.draw.connect(_draw_zone)
		parent.add_child(zone)
	return true
