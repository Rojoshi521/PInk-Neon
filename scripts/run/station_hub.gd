extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
## One controller per playable world. Palette thumbnails and piece previews
## never register. All mutable offers / spent flags belong to the placed prop.
const DB = preload("res://scripts/run/station_db.gd")
const CB = preload("res://scripts/map/cell_builder.gd")
const Chips = preload("res://scripts/run/chip_db.gd")
const Pickup = preload("res://scripts/run/scrap_pickup.gd")
const Nav = preload("res://scripts/enemy_navigation.gd")
const Menu = preload("res://scripts/run/station_menu.gd")
const RARE := ["darkwalker", "chain_reaction", "barrier", "vampire"]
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
var _gain := 0
var _gain_time := 0.
var menu: Control
var hud: Control
var next_color := ""
var next_power := ""
var next_bounty := ""
var bounty := ""
var elapsed := 0.0
var combo_goals := []
var baseline := []
var danger_failed := false
var extra_kills := 0
var initial_dashes := 0
var chest_bonus := 0
var affected := []
var encounter := ""
var guards := []
var zone: Node2D
var held := 0.0
var message := ""
var time_left := 0.0


func setup(actor: Node2D, world: Node2D, owner_director: Node = null) -> void:
	layer = 15
	player = actor
	Run.scrap_collected.connect(_show_gain)
	terrain = world
	director = owner_director
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	add_child(hud)
	if director:
		economy = true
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
	if not _available() or not encounter.is_empty():
		return null
	var distance := 148.0
	var found: Node2D
	for body in machines:
		if not is_instance_valid(body) or body.get_meta("spent",false):
			continue
		if absf(player.height - body.get_meta("floor_lift",0.)) > 50.:
			continue
		# Measure to the edge of the actual footprint, even on resized props.
		var foot := body.get_node_or_null("Footprint") as CollisionPolygon2D
		if not foot:
			continue
		var point := CB.tile_of(foot.to_local(player.global_position))
		var polygon := foot.polygon
		var d := INF
		for i in polygon.size():
			var a := CB.tile_of(polygon[i - 1])
			var b := CB.tile_of(polygon[i])
			d = minf(d, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) * 181.0)
		if d < distance:
			found = body
			distance = d
	return found


func _by_chest() -> bool:
	return director and is_instance_valid(director.chest) and director.chest.ready_to_open(player) and director.chest.within_reach(player)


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
			MenuAudio.play("denied")
			notice("Finish the encounter to continue.")
		return
	if use and director and is_instance_valid(director.chest) and director.chest.try_open(player):
		return
	if director and director.events.can_collect():
		get_viewport().set_input_as_handled()
		director.events.collect()
		return
	if director and director.secrets.near:
		get_viewport().set_input_as_handled()
		director.secrets.interact()
		return
	var station := nearest()
	if station:
		get_viewport().set_input_as_handled()
		open(station)
	elif use and director and is_instance_valid(director.chest):
		# E always advances a cleared area when no local action has priority.
		director.chest.try_open(player,true)


func open(station: Node2D) -> void:
	if menu or station.get_meta("spent", false) or get_tree().paused:
		return
	get_tree().paused = true
	hud.hide()
	menu = Menu.new()
	add_child(menu)
	menu.setup(self, station)
	MenuAudio.play("station_"+menu.kind)


func close(cancelled := true) -> void:
	if menu:
		if cancelled:
			MenuAudio.play("back")
		menu.hide()
		menu.queue_free()
		menu = null
		hud.show()
		get_tree().paused = false


func _exit_tree() -> void:
	if menu:
		get_tree().paused = false


func notice(text: String) -> void:
	message = text
	time_left = 4.0


func _show_gain(amount: int):
	_gain = amount + (_gain if _gain_time>0. else 0)
	_gain_time = 1.2


func _process(delta: float) -> void:
	_gain_time = maxf(0.,_gain_time-delta)
	time_left -= delta
	if bounty!="" or "wholesale" in combo_goals:
		elapsed += delta
		if bounty == "danger" and player.health >= player.max_health*.30:
			danger_failed = true
	if encounter in ["vault","corporate"]:
		var d: Vector2 = (player.global_position - zone.global_position) * Vector2(1,2)
		if d.length() <= ZONE_RADIUS:
			held += delta
		elif encounter == "corporate":
			player.remove_meta("corporate_lock")
			notice("Corporate Vault failed   /   Left the ring")
			MenuAudio.play("denied")
			_clear_guards()
			zone.queue_free()
			zone = null
			encounter = ""
			return
		if guards.is_empty() and held >= (60. if encounter=="corporate" else HOLD_SECONDS):
			_finish_encounter()
	hud.queue_redraw()


func _line(text: String, center: Vector2, color: Color, size := 21) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := center - Vector2(w * .5,0)
	Metro.frame(hud,Rect2(at - Vector2(36, size+5), Vector2(w+50,size+15)),7)
	Metro.stop(hud,at-Vector2(19,7),color,8)
	hud.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_hud() -> void:
	if not economy or not _available():
		return
	var viewport := hud.get_viewport_rect().size
	var x := viewport.x * .5
	var balance := Vector2(viewport.x-(110 if director else 322),48)
	_line("%d SCRAP" % Run.scrap,balance,GOLD)
	if _gain_time>0.:
		var font := ThemeDB.fallback_font
		var text := "+%d" % _gain
		var at := balance+Vector2(-190, -6.*(1.-_gain_time/1.2))
		var alpha := minf(1.,_gain_time*3.)
		hud.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_RIGHT,76,20,6,Color(0,0,0,alpha))
		hud.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_RIGHT,76,20,Color(GOLD,alpha))
	var event_active: bool = director != null and director.events.active != "" and director._banner_t < .4
	if event_active:
		var events = director.events
		var data: Array = events.EVENTS[events.active]
		_line(data[0]+"   /   "+events.status(),Vector2(x,143),data[2],17)
	var station := nearest()
	if director and director.events.can_collect():
		_line("[B]   "+director.events.EVENTS[director.events.active][0],Vector2(x,viewport.y-202),MINT)
	elif director and director.secrets.near:
		var key := "B" if _by_chest() else "E"
		_line("[%s]   %s" % [key,director.secrets.hint()],Vector2(x,viewport.y-202),director.secrets.near.tint)
	elif station:
		var key := "B" if _by_chest() else "E"
		_line("[%s]   %s" % [key, DB.info(station.get_meta("station"))[0]], Vector2(x,viewport.y-202), MINT)
	var info := ""
	if encounter == "corporate":
		Menu.Corporate.status(hud,Vector2(x,202 if event_active else 148),held,guards.size())
	elif encounter in ["vault", "beacon"]:
		info = "ELITE BEACON    /    Defeat the elite" if encounter == "beacon" else "VAULT    /    Hold the ring %.1f / 8s    /    %d guards" % [minf(held,HOLD_SECONDS), guards.size()]
	elif bounty != "":
		if bounty in Run.Gold.CONTRACTS:
			info = "%s   /   %s" % [Run.Gold.CONTRACTS[bounty][0],("%.1f s" % elapsed) if _eligible() else "Failed"]
		elif bounty == "fast":
			info = "BOUNTY    /    Clear in 40s    /    %.1fs" % elapsed
		else:
			info = "BOUNTY    /    No dashes" if Run.dashes == initial_dashes else "BOUNTY    /    Dash used"
	elif next_bounty != "":
		info = "NEXT BOUNTY    /    " + (Run.Gold.CONTRACTS[next_bounty][0] if next_bounty in Run.Gold.CONTRACTS else ("No dashes" if next_bounty == "steady" else "Clear in 40s"))
	if "wholesale" in combo_goals and elapsed<=20.:
		info += ("    •    " if info else "")+"Clear in %.1fs   +30 Scrap" % (20.-elapsed)
	if "stakes" in combo_goals and Run.hits_taken==baseline[0]:
		info += ("    •    " if info else "")+"Stay unhit   +40 Scrap"
	if info != "":
		_line(info, Vector2(x,194 if event_active else 148), PINK, 19)
	if time_left > 0.0:
		_line(message, Vector2(x,viewport.y-252), GOLD, 20)


func start_round(new_piece: Node2D, blackout := false) -> void:
	time_left = 0.
	bounty = next_bounty
	next_bounty = ""
	elapsed = 0.0
	initial_dashes = Run.dashes
	baseline = [Run.hits_taken,Run.augments_used,Run.light_buffs]
	danger_failed = player.health >= player.max_health*.30
	extra_kills = 0
	if next_power == "bonus":
		chest_bonus += 1
	var lamps := []
	for lamp in get_tree().get_nodes_in_group("light_fixture"):
		if terrain.is_ancestor_of(lamp) and lamp.has_method("set_grid") and (blackout or not lamp.is_broken()):
			lamps.append(lamp)
	# If several lights are active, leave one working on the new piece.
	lamps.sort_custom(func(a,b): return new_piece.is_ancestor_of(a) and not new_piece.is_ancestor_of(b))
	for i in lamps.size():
		var lamp = lamps[i]
		var dark := next_power == "dark" and (i > 0 or lamps.size() == 1)
		var tint := next_color if new_piece.is_ancestor_of(lamp) else ""
		if blackout and tint=="":
			dark = true
		if dark or tint != "":
			lamp.set_grid(dark, tint)
			affected.append(lamp)
	next_power = ""
	next_color = ""


func end_round() -> void:
	combo_goals.clear()
	Pickup.bank(player)
	for lamp in affected:
		if is_instance_valid(lamp):
			lamp.set_grid(false, "")
	affected.clear()
	if bounty != "":
		if bounty in Run.Gold.CONTRACTS and _eligible() and (bounty!="elite" or extra_kills>=3):
			_legendary("BOUNTY COMPLETE")
		elif (bounty == "steady" and initial_dashes == Run.dashes) or (bounty == "fast" and elapsed < BOUNTY_TIME):
			reward("Bounty complete")
		else:
			MenuAudio.play("denied")
			notice("Bounty missed")
		bounty = ""


func reward(reason: String) -> void:
	MenuAudio.play("reward")
	var pool := RARE.filter(Run.can_take)
	if pool.is_empty():
		Run.scrap += 30
		notice(reason + "   /   Rare set complete   +30 Scrap")
	else:
		var id: String = pool.pick_random()
		Run.add_chip(id)
		MenuAudio.chips([id],.32)
		notice("%s   /   Rare chip   %s ×%d" % [reason, Chips.get_chip(id).name, Run.copies(id)])


func on_enemy_down(npc: Node) -> void:
	if npc.get_meta("extra_elite",false):
		extra_kills += 1
	var salvage: bool = director and director.city_perks.has("salvage") and not director.arena
	Pickup.drop_for(npc, player, economy, 3 if salvage else 0)
	if guards.has(npc):
		guards.erase(npc)
		if guards.is_empty() and encounter == "beacon":
			_finish_encounter()
		elif guards.is_empty() and encounter == "practice":
			end_round()
			encounter = ""


func _finish_encounter() -> void:
	Pickup.bank(player)
	if zone:
		zone.queue_free()
		zone = null
	if encounter == "corporate":
		player.remove_meta("corporate_lock")
		_legendary("CORPORATE VAULT")
	else:
		reward("Vault unlocked" if encounter == "vault" else "Elite defeated")
	encounter = ""


func _draw_zone() -> void:
	if zone:
		var tint := GOLD if encounter=="corporate" else MINT
		zone.draw_circle(Vector2.ZERO, ZONE_RADIUS, Color(tint,.08))
		zone.draw_arc(Vector2.ZERO, ZONE_RADIUS, 0, TAU, 96, tint, 5, true)
		if encounter=="corporate":
			for i in 48:
				var v := Vector2.from_angle(i*TAU/48.)
				zone.draw_line(v*(ZONE_RADIUS-20),v*(ZONE_RADIUS-5),GOLD,5,true)


func start_encounter(kind: String, station: Node2D) -> bool:
	var nav_map := player.get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(nav_map) == 0:
		return false
	var used := []
	var parent := player.get_parent()
	for i in (1 if kind == "beacon" else 3):
		var spot = null
		if director:
			# The newest district can be many blocks from the activated station.
			for attempt in 48:
				var want := station.global_position + Vector2.RIGHT.rotated(randf()*TAU) * randf_range(480.,850.)
				var point := NavigationServer2D.map_get_closest_point(nav_map,want)
				if point.distance_to(want) > 45 or point.distance_to(player.global_position) < 410:
					continue
				if used.any(func(other): return point.distance_to(other) < 160):
					continue
				var floor_at := CB.WalkableScript.level_height(get_tree(),point)
				if absf(floor_at[0]-player.height) > 45 or not director._reachable(nav_map,player,point):
					continue
				spot = point
				break
			if spot == null:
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
		var enemy_kind := "overseer" if kind in ["beacon","corporate"] else "h1"
		var scene: PackedScene
		if director:
			scene = director._enemy_scene(enemy_kind)
		else:
			scene = load("res://scenes/characters/overseer.tscn" if kind in ["beacon","corporate"] else "res://scenes/characters/guard_h1.tscn")
		var enemy = scene.instantiate()
		enemy.respawn_time = 0.0
		enemy.max_health *= Run.enemy_health_mult()
		enemy.position = spot
		parent.add_child(enemy)
		if director and director.exploration_enabled:
			enemy.patrol = director.Patrol.new(director.order, i)
		guards.append(enemy)
	if guards.is_empty() or (kind=="corporate" and guards.size()<3):
		_clear_guards()
		return false
	encounter = kind
	if kind == "corporate":
		player.set_meta("corporate_lock",true)
	if kind in ["vault","corporate"]:
		held = 0.0
		zone = Node2D.new()
		zone.position = player.global_position if kind=="corporate" else station.global_position
		zone.scale.y = .5
		zone.z_index = -6
		zone.draw.connect(_draw_zone)
		parent.add_child(zone)
	return true


func _clear_guards():
	for guard in guards:
		if is_instance_valid(guard):
			guard.queue_free()
	guards.clear()


func _legendary(title: String):
	preload("res://scripts/run/gold_picker.gd").offer(self,Run.roll_gold(3),title)


func _eligible() -> bool:
	match bounty:
		"clean": return Run.hits_taken==baseline[0]
		"speed": return elapsed<=20.
		"danger": return not danger_failed and player.health<player.max_health*.30
		"lights": return Run.light_buffs==baseline[2]
		"pure": return Run.augments_used==baseline[1]
	return true
