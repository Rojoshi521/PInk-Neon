extends Node2D
## Runs the roguelike on a map the player builds from cells (docs/map_cells.md):
##
##   round 1      one piece, enemies in it
##   clear it     use the exit on odd rounds or open the chip chest on even rounds
##   then         choose a site for the next wave
##   every 10th   fight a distinct boss in its arena. The fifth boss ends the run.
##
## Who turns up each round: scripts/run/difficulty.gd. The map's open edges are walled off with
## glowing barriers until something is attached there.

signal run_won

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const MapLayout = preload("res://scripts/map/map_layout.gd")
const ChipPicker = preload("res://scripts/run/chip_picker.gd")
const Bonuses = preload("res://scripts/map/cell_bonuses.gd")
var city_perks := {}
var combo_counts := {}
var archive_notice := ""
var archive_notice_time := 0.
var _vegas_chest := false
var bonus_rng := RandomNumberGenerator.new()
const Expansion = preload("res://scripts/map/city_expansion.gd")
var city_nav := preload("res://scripts/run/city_navigation.gd").new()
var life := preload("res://scripts/run/city_life.gd").new()
var mutations := preload("res://scripts/run/mutation_city.gd").new()
var routes := preload("res://scripts/run/city_routes.gd").new()
var terrain := preload("res://scripts/run/street_terrain.gd").new()
var resting := false
var wave_sites := []
const PiecePicker = preload("res://scripts/run/piece_picker.gd")
const Chest = preload("res://scripts/run/chest.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")

const PrestigeMenu = preload("res://scripts/run/prestige_menu.gd")
const OfferPicker = preload("res://scripts/run/offer_picker.gd")

const Difficulty = preload("res://scripts/run/difficulty.gd")
const ArenaBoss = preload("res://scripts/run/arena_boss.gd")
const VICTORY_ROUND := Difficulty.FINAL_ROUND
# Outside the maximum extent of the 27 city cells, within the backdrop.
const ARENA_ORIGIN := Vector2(0,-18000)
var arena: Node2D
var return_position: Vector2
var return_piece: Node
## You start with 1 Neural Augment and choose another (1 of 3) after every this many rounds.
const AUGMENT_EVERY := 5
## Enemies warp in at least this far from the player (pixels) when the map allows it.
const MIN_SPAWN_DISTANCE := 650.0
const ENEMY_SCENES = Difficulty.ENEMY_SCENES
const BARRIER_COLOR := Color(1.0, 0.25, 0.7)

enum Phase { STARTING, FIGHT, CHEST, PICKING, WON, LOST }

## A fixed map seed (0 = a new map every run).
@export var map_seed := 0
## Percentage per city wave after the opener. Boss encounters use their own rules.
const DEFAULT_EVENT_CHANCE := 30.
@export_range(0,100,.5) var event_chance := DEFAULT_EVENT_CHANCE
@export_range(0,100,.5) var secret_chance := 15.
@export_range(0,100,.5) var district_chance := 5.
const Rivals = preload("res://scripts/run/corrupted_rivals.gd")
@export_range(0,100,.5) var rival_chance := Rivals.CHANCE
var rivals := Rivals.new()
var districts := preload("res://scripts/run/districts.gd").new()
var secrets := preload("res://scripts/run/secret_rooms.gd").new()
var events := preload("res://scripts/run/city_events.gd").new()

var music := preload("res://scripts/run/run_music.gd").new()
var phase := Phase.STARTING
var alive: Array = []
var layout: MapLayout
var order: Array = []          # grid spots in the order the pieces were placed
var newest := Vector2i.ZERO    # where this round's enemies come from
var chest: Node2D = null
var picker: Node = null        # the chip or piece picker that's open, if any
var history: Array = []        # one entry per round: {round, spot, theme, layout, cells}
var rng := RandomNumberGenerator.new()
var boss_schedule := {}
var _banner_text := ""
var _banner_sub := ""
var _banner_t := 0.0
var _mastery_messages := []
var _mastery_delay := 0.
var _ui: CanvasLayer
var _walls: StaticBody2D
var stations
var last_piece: Node2D
var _station_round := 2
var _station_pool := []
@export var exploration_enabled := true


var unlocks := preload("res://scripts/run/synergy_unlock.gd").new()


func _ready() -> void:
	add_to_group("run_director")
	Run.mastery.unlocked.connect(_mastery_notice)
	add_child(terrain)
	add_child(life)
	add_child(mutations)
	add_child(routes)
	add_child(unlocks)
	add_child(music)
	add_child(preload("res://scripts/run/city_ambience.gd").new())
	z_index = -7
	z_as_relative = false
	rng.seed = map_seed if map_seed != 0 else randi()
	boss_schedule = Difficulty.boss_schedule(rng.seed)
	_spawn_rng.seed = rng.seed ^ 0x5A17
	events.rng.seed = rng.seed ^ 0xCAFE12
	add_child(events)
	_preload_enemies()
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var banner := Control.new()
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.draw.connect(_draw_banner.bind(banner))
	banner.name = "Banner"
	_ui.add_child(banner)
	layout = MapLayout.new()
	stations = preload("res://scripts/run/station_hub.gd").new()
	add_child(stations)
	stations.setup(_player(), _world(), self)
	add_child(secrets)
	secrets.setup(self)
	add_child(districts)
	districts.setup(self)
	var themes := CellDB.themes()
	var first := PieceBuilder.generate(themes[rng.randi() % themes.size()], rng, true)
	_station_round = rng.randi_range(2,3)
	first.location = "Street"
	first.rarity = "Common"
	bonus_rng.seed = rng.seed ^ 0x51ca
	_attach(first, Vector2i.ZERO)
	var player := _player()
	if player:
		var cell := CellDB.get_cell(first.cells[0].id)
		var p0: Vector2 = Vector2(first.cells[0].at) + cell.spot
		player.global_position = CellBuilder.tile_pos(p0.x, p0.y)
		player.reset_physics_interpolation()
	await _rebake_nav()
	Run.enemy_time = 1.0
	if not Run.loadout_done:
		var ls = load("res://scripts/run/loadout_screen.gd").new()
		add_child(ls)
		await ls.done
		if player and player.abilities:
			player.abilities.refresh()
	_start_round()


const Patrol = preload("res://scripts/run/city_patrol.gd")
const SEARCH_INTERVAL := .75
var search_delay := 0.
var _quiet_time := 0.0
var _last_wave_hp := INF
var wave_nav := preload("res://scripts/run/wave_navigation.gd").new()
var _spawn_rng := RandomNumberGenerator.new()

func _physics_process(delta: float) -> void:
	if phase==Phase.FIGHT and Run.archives.live and not Run.archives.live.player.dead:
		Run.archives.live.advance(delta)
	if arena and phase==Phase.FIGHT:
		_keep_inside_arena()
	if phase==Phase.CHEST and districts.active=="" and events.supply_available:
		events.tick(delta)
	if phase == Phase.FIGHT and districts.active=="" and not picker and not stations.menu:
		Run.advance_combat_clock(delta, _player())
		events.tick(delta)
	if exploration_enabled and not arena and not stations.menu:
		if phase == Phase.FIGHT and districts.active == "":
			_quiet_time += delta
		search_delay -= delta
		if search_delay <= 0:
			search_delay = SEARCH_INTERVAL
			if phase == Phase.FIGHT:
				var wave_hp := 0.0
				for foe in alive:
					if is_instance_valid(foe):
						wave_hp += foe.health
				if wave_hp < _last_wave_hp:
					_quiet_time = 0.0
				_last_wave_hp = wave_hp
				if districts.active=="":
					_focus_search(alive, _quiet_time >= 3., true)
			if not stations.encounter.is_empty():
				_focus_search(stations.guards)

func _focus_search(group: Array, regroup := false, close_distance := false) -> void:
	var actor := _player()
	if not actor or group.is_empty():
		return
	var focus := Patrol.block(actor.global_position)
	var exposed: bool = not actor.dead and not actor.invisible and not actor.steam_hidden and actor.state!="crouch"
	if exposed:
		wave_nav.focus(self,actor)
	for enemy in group:
		if not is_instance_valid(enemy) or not enemy.patrol:
			continue
		var route = enemy.patrol
		# Height can hide a long detour even when the rider looks close.
		var distant: bool = absf(enemy.height-actor.height)>50. or enemy.global_position.distance_to(actor.global_position)>(850. if route.searching else 1250.)
		var active: bool = exposed and (regroup or group.size()<=3 or (close_distance and distant))
		active = active and enemy.scramble_timer<=0. and enemy.confuse_timer<=0. and (not enemy.player or enemy.player==actor)
		var refresh: bool = route.searching!=active or (active and (route.search_surface!=actor.on_piece or enemy.target.distance_to(actor.global_position)>120.))
		route.navigation = wave_nav if active else null
		route.searching = active
		route.search_block = focus
		route.search_point = actor.global_position if active else Vector2.INF
		route.search_surface = actor.on_piece if active else null
		if close_distance and route.stalled(enemy.global_position,SEARCH_INTERVAL) and _quiet_time>=4.5:
			_rejoin_wave(enemy,actor)
		if active and enemy.state==enemy.State.CHASE and enemy.player==actor:
			enemy._see_player_at()
		if active and enemy.state==enemy.State.SEARCH:
			enemy._set_state(enemy.State.WANDER)
			refresh = true
		if refresh and enemy.state==enemy.State.WANDER and not (active and route.stepping_clear and enemy.walking):
			enemy.walking = false
			enemy.pause_timer = 0.


# A shove or moving obstacle can pin a guard outside the mesh. Only
# recover ordinary stragglers when both ends are safely out of view.
func _rejoin_wave(enemy, actor):
	if enemy==events.vehicle or enemy.is_in_group("corrupted_rival") or enemy.dead:
		return
	if enemy.root_timer>0 or enemy.frozen_time>0 or enemy.stasis_timer>0 or enemy.stagger_timer>0:
		return
	var offset: Vector2 = enemy.global_position-actor.global_position
	var canvas := get_canvas_transform()
	var visible_area := get_viewport_rect().grow(220.)
	if offset.length()<1050. or visible_area.has_point(canvas*(enemy.global_position-Vector2.DOWN*(enemy.height+90.))):
		return
	var used := []
	for foe in alive:
		if is_instance_valid(foe):
			used.append(foe.global_position)
	for i in 24:
		var direction := offset.normalized().rotated((i/2+1)*PI/12.*(-1 if i%2 else 1))
		var want: Vector2 = actor.global_position+direction*1200.
		var pos := NavigationServer2D.map_get_closest_point(wave_nav.nav,want)
		if pos.distance_to(want)>270. or _spacing(pos,used)<150.:
			continue
		var floor_at := CellBuilder.WalkableScript.level_height(get_tree(),pos)
		if visible_area.has_point(canvas*(pos-Vector2.DOWN*(floor_at[0]+90.))):
			continue
		if floor_at[1] and not floor_at[1].district:
			continue
		var exit := wave_nav.departure(pos,floor_at[1])
		if exit.is_empty() or not exit.to.is_empty():
			continue
		enemy.global_position = pos
		enemy.on_piece = floor_at[1]
		enemy._climbing = null
		enemy._update_height()
		enemy.reset_physics_interpolation()
		enemy.patrol = Patrol.new(order,alive.find(enemy))
		enemy.walking = false
		enemy.pause_timer = 0.
		search_delay = 0.
		return


func _process(delta: float) -> void:
	if archive_notice_time>0.: archive_notice_time -= delta
	if _mastery_delay>0.: _mastery_delay -= delta
	if _mastery_messages and _mastery_delay<=0. and _player():
		var notice: Array = _mastery_messages.pop_front()
		_player()._say(notice[0],notice[1])
		MenuAudio.play("upgrade")
		_mastery_delay = .78
	if _banner_t > 0.0:
		_banner_t -= delta
	(_ui.get_node("Banner") as Control).queue_redraw()
	queue_redraw()


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _world() -> Node2D:
	return get_parent().get_node("World") as Node2D


# ---------------------------------------------------------------- the map

func street_heading(actor: Node2D, heading: Vector2) -> Vector2:
	if arena or districts.active!="" or not layout: return heading
	if actor.on_piece and actor.on_piece.height!=actor.on_piece.base_height: return heading
	var tile := CellBuilder.tile_of(actor.global_position)
	var along_x := heading.x*heading.y>0.
	var across := tile.y if along_x else tile.x
	var center := (PieceBuilder.SIZE-1)*.5
	var offset := fposmod(across+.5,PieceBuilder.SIZE)-.5-center
	if absf(offset)>.43: return heading
	var lane := Vector2(heading.x,heading.y*.5).normalized()
	# Ease back toward the middle after contact without pulling the player
	# across a sidewalk when they turn to leave the street.
	var normal := Vector2(-.5 if along_x else .5,1.).normalized()
	return (lane-normal*offset*.48).normalized()


func _attach(piece: Dictionary, at: Vector2i, finish := true) -> void:
	layout.place(piece, at)
	order.append(at)
	newest = at
	var node := PieceBuilder.build(piece, piece.get("seed", rng.randi()))
	var o := MapLayout.tile_origin(at)
	node.position = CellBuilder.tile_pos(o.x, o.y)
	node.set_meta("grid", at)
	node.set_meta("archive_round",Run.round_num)
	if Run.archives.live: Run.archives.live.block(piece)
	_world().add_child(node)
	last_piece = node
	stations.register(node)
	terrain.generator.populate(terrain,node,rng.seed)
	routes.add_block(node)
	life.register(node)
	mutations.register(node,piece,at)
	city_nav.register(self, at, node)
	_tag_vaultable(node)
	if not finish:
		return
	for part in _world().get_children():
		if part.has_meta("grid") and part.has_node("Rim"):
			part.get_node("Rim").connect_piece(part.get_meta("grid"), layout)
	_build_walls()


# Half walls and jersey barriers can be vaulted over (Ctrl).
func _tag_vaultable(n: Node) -> void:
	for c in n.get_children():
		var nm := String(c.name)
		if nm.begins_with("HalfWall") or nm.contains("Jersey") or nm.begins_with("Barrier"):
			c.add_to_group("vaultable")
		if c.get_meta("container", false):
			_tag_vaultable(c)


# Solid ground over every empty grid spot next to the map: nobody walks off the edge.
var _barriers: Array[Vector4] = []


func _build_walls() -> void:
	_cache_barriers()
	if _walls:
		_walls.queue_free()
	_walls = StaticBody2D.new()
	_walls.name = "MapEdge"
	_walls.collision_mask = 0
	var seen := {}
	for at in order:
		for j in MapLayout.JOINS:
			var s: Vector2i = at + j[0]
			if layout.has_piece(s) or seen.has(s):
				continue
			seen[s] = true
			var a := Vector2(s.x * PieceBuilder.SIZE - 0.5, s.y * PieceBuilder.SIZE - 0.5)
			var b := a + Vector2(CellDB.BIG)
			var cp := CollisionPolygon2D.new()
			cp.polygon = PackedVector2Array([CellBuilder.tile_pos(a.x, a.y), CellBuilder.tile_pos(b.x, a.y), CellBuilder.tile_pos(b.x, b.y), CellBuilder.tile_pos(a.x, b.y)])
			_walls.add_child(cp)
	get_parent().add_child.call_deferred(_walls)


# Flat navigation must not join opposite sides of a height discontinuity.
# Ramps are explicit walkable connections handled by the actor, not shortcuts
# across the entire edge. Inset the higher side only, preserving flat joins.
func _street_outline(at: Vector2i) -> PackedVector2Array:
	var o := MapLayout.tile_origin(at)
	var lo := Vector2(o) - Vector2(.5, .5)
	var hi := lo + Vector2.ONE * PieceBuilder.SIZE
	var level: int = layout.pieces[at].get("base_level", 0)
	for axis in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var adjacent: Vector2i = at + axis
		if not layout.has_piece(adjacent) or layout.pieces[adjacent].get("base_level",0) >= level:
			continue
		if axis == Vector2i.LEFT or axis == Vector2i.UP:
			lo -= Vector2(axis) * .1
		else:
			hi -= Vector2(axis) * .1
	return PackedVector2Array([CellBuilder.tile_pos(lo.x,lo.y),CellBuilder.tile_pos(hi.x,lo.y),
		CellBuilder.tile_pos(hi.x,hi.y),CellBuilder.tile_pos(lo.x,hi.y)])


func _rebake_nav() -> void:
	var nav := get_parent().get_node_or_null("EnemyNavigation")
	if nav == null:
		return
	var map := get_world_2d().navigation_map
	nav.keep_away = CellBuilder.NAV_KEEP_AWAY
	await get_tree().physics_frame
	var before := NavigationServer2D.map_get_iteration_id(map)
	if not city_nav.rebuild(nav) and nav.enabled and before > 0:
		return
	for i in 120:
		await get_tree().physics_frame
		if i >= 2 and NavigationServer2D.map_get_iteration_id(map) != before:
			break
	# ...and wait until it answers questions about the newest piece
	var o2 := MapLayout.tile_origin(newest)
	var probe := CellBuilder.tile_pos(o2.x + 3.0, o2.y + 3.0)
	if arena:
		probe = arena.get_node("PlayerStart").global_position
	for i in 300:
		await get_tree().physics_frame
		# A scene change can leave an empty map (closest point = origin)
		# or the previous region in the current navigation iteration.
		if not NavigationServer2D.map_get_closest_point_owner(map, probe).is_valid():
			continue
		if NavigationServer2D.map_get_closest_point(map, probe).distance_to(probe) < 400.0:
			break


# ---------------------------------------------------------------- rounds

func _keep_inside_arena() -> void:
	# Blink and phasing can skip the whole rim in one frame. Recover on the
	# nearest edge tile so the wall cannot block every shot back into the arena.
	var t := CellBuilder.tile_of(_player().global_position-ARENA_ORIGIN)
	var last := Vector2(CellDB.BossCells.SIZE)-Vector2.ONE
	if t!=t.clamp(-Vector2.ONE*.5,last+Vector2.ONE*.5):
		t = t.clamp(Vector2.ZERO,last)
		_relocate(ARENA_ORIGIN+CellBuilder.tile_pos(t.x,t.y))

func _relocate(point: Vector2, deck: Node = null) -> void:
	var actor := _player()
	if actor.get("impacts"): actor.impacts.reset()
	actor.velocity = Vector2.ZERO
	actor.dash_timer = 0.
	actor.on_piece = deck
	actor.global_position = point
	life.update_active(actor, life.get_canvas_transform().affine_inverse()*life.get_viewport_rect())
	actor._update_height()
	actor.reset_physics_interpolation()
	actor.reset_travel_history()
	actor.get_node("Camera2D").reset_smoothing()


func _load_arena(cell: Dictionary) -> void:
	phase = Phase.STARTING
	while _player()._vaulting:
		await get_tree().physics_frame
	return_position = _player().global_position
	return_piece = _player().on_piece
	arena = CellBuilder.build(cell)
	arena.position = ARENA_ORIGIN
	arena.add_child(preload("res://tests/floor_grid.gd").ring_body(Vector2i.ZERO,cell.size))
	_world().add_child(arena)
	terrain.enter_arena(arena)
	if arena.has_node("Rim"):
		routes.pending_rims.append(arena.get_node("Rim"))
	_relocate(arena.get_node("PlayerStart").global_position)
	await _rebake_nav()


func _enter_arena(id: String) -> void:
	if Run.archives.live: Run.archives.live.wave()
	Run.training.encounter(id)
	var cell := CellDB.BossCells.make(id)
	await _load_arena(cell)
	stations.start_round(arena)
	_player().on_round_start()
	Run.mastery.session.begin()
	var boss := ArenaBoss.new()
	boss.setup(id,arena)
	boss.position = arena.get_node("BossStart").global_position
	get_parent().add_child(boss)
	alive.append(boss)
	history.append({"round":Run.round_num,"boss":id,"spot":newest,"theme":cell.theme,"layout":cell.name,"cells":[cell.id]})
	_banner(boss.display_name.to_upper(),CellDB.BossCells.SPECS[id][1].to_upper())
	_player().get_node("Camera2D").frame_boss(boss)
	phase = Phase.FIGHT
	music.fight(id)
	_entrance()


func _leave_arena() -> void:
	while _player()._vaulting:
		await get_tree().physics_frame
	terrain.leave_arena()
	arena.queue_free()
	arena = null
	_relocate(return_position,return_piece)
	await _rebake_nav()

func _start_round() -> void:
	Run.archives.begin(self)
	if Run.archives.live: Run.archives.live.wave()
	phase = Phase.STARTING
	_quiet_time = 0.0
	_last_wave_hp = INF
	search_delay = 0.0
	var event := events.roll(Run.round_num,event_chance)
	if layout.pieces[newest].get("rarity")=="Epic" and Run.round_num>1 and not Run.round_num in Difficulty.BOSS_ROUNDS:
		event = "supply"
	var power_out: bool = stations.next_power=="dark"
	stations.start_round(last_piece,false)
	secrets.start_piece(last_piece,power_out)
	districts.offer(last_piece,event)
	var piece: Dictionary = layout.pieces[newest]
	history.append({"round": Run.round_num, "event":event, "spot": newest, "theme": piece.theme, "layout": piece.layout,
		"kind":piece.get("kind","Standard"), "cells": Expansion.blocks(piece).map(func(p): return p.cells[0].id)})
	var title := String(CellDB.THEMES[piece.theme][0])
	if piece.get("kind","Standard") != "Standard":
		title = piece.kind.to_upper() + "   /   " + piece.layout
	if piece.has("rarity") and Run.round_num > 1:
		title = "%s  /  %s" % [piece.rarity.to_upper(),piece.location.to_upper()]
		if piece.kind!="Standard":
			title += "  /  "+piece.kind.to_upper()
	if piece.has("mutation"): title = mutations.Rules.DATA[piece.mutation][0].to_upper()+"  /  "+title
	_banner("ROUND %d" % Run.round_num, title if Run.round_num == 1 else "NEW PIECE: " + title)
	var player := _player()
	if player:
		player.on_round_start()
	Run.mastery.session.begin()
	var roster := Run.wave_roster()
	events.begin(self,event,roster)
	if event=="gridlock":
		Run.training.encounter("gridlock")
		roster.clear()
		roster.append("gridlock")
	elif event=="convoy":
		roster.push_front("h1")
		roster.push_front("h1")
		roster.push_front("convoy")
	if piece.get("kind") == "Risk and reward":
		var elites := Difficulty.elite_pool(Run.round_num)
		for i in 2:
			roster.push_front(elites[rng.randi() % elites.size()])
	if event!="":
		_banner(events.EVENTS[event][0],events.status())
	if stations.bounty == "elite":
		for i in 3:
			roster.push_front(Difficulty.elite_pool(Run.round_num).pick_random())
	mutations.begin(roster)
	if player and player.get("sets"): player.sets.prepare_hunt(roster,event)
	_spawn_wave(roster)
	# Retry the same wave after a late bake. Never pay out for an empty map.
	if alive.is_empty():
		await _rebake_nav()
		_spawn_wave(roster)
	while alive.is_empty():
		_banner("WAITING FOR A CLEAR ROUTE", "Move to open ground")
		await get_tree().create_timer(2.0, false).timeout
		if not is_inside_tree() or phase != Phase.STARTING:
			return
		await _rebake_nav()
		_spawn_wave(roster)
	mutations.started()
	_apply_wave_combos(player,piece.get("unlocks",[]))
	var rival := "" if event=="gridlock" else rivals.roll(Run.round_num,rival_chance)
	rivals.spawn(self,rival)
	history.back()["rival"] = rival if is_instance_valid(rivals.active) else ""
	phase = Phase.FIGHT
	music.fight()
	_entrance()


func _entrance():
	var p := _player()
	if p and p.get("impacts"):
		p.impacts.show_reward(Run.mastery.Slot.ENTRY,p.global_position-Vector2(0,p.height+78.),Vector2.RIGHT,.94)


# Load the first opponents first, then feed the loader a few scenes at a
# time. Bursting all enemy animation sheets into the render queue together
# can stall the opening fight. Keep completed scenes across runs.
const LOAD_LIMIT := 3
static var _scenes := {}
var _backlog: Array = []
var _loading: Array = []


func _preload_enemies() -> void:
	if DisplayServer.get_name()=="headless" or _scenes.size()==ENEMY_SCENES.size():
		return
	for roster in Difficulty.ROSTERS+[ENEMY_SCENES.keys()]:
		for kind in roster:
			if not _scenes.has(kind) and not _backlog.has(kind):
				_backlog.append(kind)
	# Keep loading while the player chooses equipment or opens a menu.
	get_tree().process_frame.connect(_keep_loaded)
	_keep_loaded()


func _enemy_scene(kind: String) -> PackedScene:
	if not _scenes.has(kind):
		var path: String = ENEMY_SCENES[kind]
		_backlog.erase(kind)
		if _loading.has(kind):
			_loading.erase(kind)
			_scenes[kind] = ResourceLoader.load_threaded_get(path)
		else:
			_scenes[kind] = load(path)
	return _scenes[kind]


func _keep_loaded() -> void:
	for kind in _loading.duplicate():
		var status := ResourceLoader.load_threaded_get_status(ENEMY_SCENES[kind])
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			_enemy_scene(kind)
		elif status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.erase(kind)
	while _backlog and _loading.size()<LOAD_LIMIT:
		var kind: String = _backlog.pop_front()
		if ResourceLoader.load_threaded_request(ENEMY_SCENES[kind])==OK:
			_loading.append(kind)
	if _loading.is_empty():
		get_tree().process_frame.disconnect(_keep_loaded)


func _spawn_wave(roster: Array) -> void:
	var player := _player()
	var nav_map := get_world_2d().navigation_map
	if player and not NavigationServer2D.map_get_closest_point_owner(nav_map, _ground_target(player)).is_valid():
		return
	var used: Array = []
	for kind in roster:
		var spot = null
		# On a long approach, a few guards make contact while the main
		# group crosses the city. Keep the lead spawns on the new piece.
		if used.size()%4==3 and used[0].distance_to(player.global_position)>2250.:
			spot = _spawn_in_block(Patrol.block(player.global_position),player,nav_map,used,24)
		if spot==null:
			spot = _spawn_spot(player, nav_map, used)
		if spot == null:
			continue
		used.append(spot)
		var e
		if kind in ["gridlock","convoy"]:
			e = preload("res://scenes/characters/event_vehicle.tscn").instantiate()
			e.configure(kind=="convoy",_ground_target(player))
			events.vehicle = e
		else:
			e = _enemy_scene("overseer" if kind=="bounty_hunter" else kind).instantiate()
			if kind=="bounty_hunter": player.sets.enlist(e)
		e.respawn_time = 0.0
		e.max_health *= Run.enemy_health_mult()
		e.position = spot
		e.set_meta("roster_id","overseer" if kind=="bounty_hunter" else kind)
		get_parent().add_child(e)
		events.modify(e)
		if exploration_enabled:
			e.patrol = Patrol.new(order, alive.size())
		if stations.bounty == "elite" and alive.size()<3:
			e.set_meta("extra_elite",true)
		alive.append(e)
		Explosion.blast(get_parent(), spot, 90.0, 0.0, BARRIER_COLOR, {})


# Prefer the selected expansion, including every sector of a multi-block piece.
# Pack it a little tighter before spilling into adjacent streets. Do not send a
# lone overflow enemy to the opposite end of the city.
func _spawn_spot(player: Node2D, nav_map: RID, used: Array):
	if not player or not NavigationServer2D.map_get_closest_point_owner(nav_map,player.global_position).is_valid():
		return null
	wave_nav.focus(self,player)
	var sites := wave_sites if wave_sites.has(newest) else [newest]
	for offset in sites.size():
		var at: Vector2i = sites[(used.size()+offset)%sites.size()]
		var spot = _spawn_in_block(at,player,nav_map,used,48)
		if spot!=null:
			return spot
	var nearby := order.filter(func(at): return not at in sites)
	nearby.sort_custom(func(a,b): return a.distance_squared_to(newest)<b.distance_squared_to(newest))
	for at in nearby:
		var spot = _spawn_in_block(at,player,nav_map,used,12)
		if spot!=null:
			return spot
	# A tiny accessible pocket may not have a full 650 px of clearance.
	for radius in [850.,660.,480.,320.]:
		for i in 32:
			var want: Vector2 = player.global_position + Vector2.from_angle(i*TAU/32.)*radius
			var point := NavigationServer2D.map_get_closest_point(nav_map,want)
			if point.distance_to(player.global_position)<radius-10. or _spacing(point,used)<90.:
				continue
			if _walkable_spawn(point):
				return point
	return null


func _spacing(point: Vector2, used: Array) -> float:
	var closest := INF
	for other in used:
		closest = minf(closest,point.distance_squared_to(other))
	return sqrt(closest)


func _walkable_spawn(point: Vector2) -> bool:
	var deck = CellBuilder.WalkableScript.level_height(get_tree(),point)[1]
	return (not deck or deck.district) and wave_nav.reachable(point,deck)


func _spawn_in_block(at: Vector2i, player: Node2D, nav_map: RID, used: Array, tries: int):
	var origin := MapLayout.tile_origin(at)
	var best = null
	var score := -INF
	for i in tries:
		var want := CellBuilder.tile_pos(origin.x+_spawn_rng.randf_range(.05,PieceBuilder.SIZE-1.),origin.y+_spawn_rng.randf_range(.05,PieceBuilder.SIZE-1.))
		var point := NavigationServer2D.map_get_closest_point(nav_map,want)
		if Patrol.block(point)!=at or point.distance_to(want)>80.:
			continue
		var distance := player.global_position.distance_to(point)
		var space := _spacing(point,used)
		if distance<MIN_SPAWN_DISTANCE or space<110.:
			continue
		# Favor the approach side of distant cells over their farthest corner.
		var value := minf(space,160.)*10.-absf(distance-950.)
		if value>score and _walkable_spawn(point):
			score = value
			best = point
		if i>=10 and best!=null and _spacing(best,used)>=160.:
			break
	return best


## Called by every enemy that goes down for good.
func register_reinforcement(caller: Node, guard: Node) -> void:
	if alive.has(caller) and not alive.has(guard):
		if exploration_enabled and not arena and guard.has_method("_wander") and guard.patrol == null:
			guard.patrol = Patrol.new(order, alive.size())
		events.modify(guard)
		alive.append(guard)


func _mastery_notice(hero: String, message: String):
	if hero==Run.character and _player():
		_mastery_messages.append([message,"purple"])


func award_mastery(amount: int):
	if Run.mastery.earn(Run.character,amount):
		var rank := Run.mastery.rank(Run.character)
		_mastery_messages.append(["MASTERY %02d  /  %s" % [rank,Run.mastery.title(Run.character,Run.mastery.RANK_SLOT[rank],rank).to_upper()],"pink"])

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and Run.archives.live:
		Run.archives.finish(self,"Lost" if _player().dead else "Abandoned")

func _exit_tree():
	if Run.archives.live and Run.archives.live.director==self:
		Run.archives.live.detach()
		Run.archives.live = null
	Run.mastery.session.active = false
	if get_tree().process_frame.is_connected(_keep_loaded):
		get_tree().process_frame.disconnect(_keep_loaded)
	# Balance outstanding requests even if the player leaves during round one.
	for kind in _loading.duplicate(): _enemy_scene(kind)
	Run.mastery.save()


func on_convoy_escape(truck: Node):
	if alive.has(truck):
		alive.erase(truck)
		stations.notice("Convoy escaped")
		if phase==Phase.FIGHT and alive.is_empty():
			_round_cleared()


func on_enemy_down(npc: Node) -> void:
	mutations.down(npc)
	stations.on_enemy_down(npc)
	if not alive.has(npc):
		return
	if npc.get("dead")==true:
		if events.active=="convoy": events.secure_convoy(npc)
		if not arena and npc.get("height")!=null:
			life.debris(npc.global_position,npc.height)
		if npc is ArenaBoss or npc.get("boss_id")=="architect" or (events.active=="gridlock" and npc==events.vehicle):
			Run.mastery.session.boss(npc.get("boss_id") if npc.get("boss_id") else "gridlock")
			award_mastery(Run.mastery.BOSS)
		elif npc.is_in_group("corrupted_rival"):
			Run.mastery.add(Run.character,"rivals")
			award_mastery(Run.mastery.RIVAL)
		else: award_mastery(Run.mastery.KILL)
	rivals.defeated(npc)
	alive.erase(npc)
	if alive.size() <= 3:
		search_delay = 0.
	if npc.get("boss_id")=="architect":
		life.victory("architect")
		npc.create_tween().tween_interval(.65).finished.connect(npc.queue_free)
	if npc is ArenaBoss:
		if arena:
			arena.set_meta("defeated_boss",npc.display_name)
		life.victory(npc.boss_id)
		if Run.round_num==Difficulty.BOSS_ROUNDS[1]: districts.second_boss_down = true
		Run.skills.award(Run.character)
		npc.create_tween().tween_interval(1.6).finished.connect(npc.queue_free)
	if phase == Phase.FIGHT and alive.is_empty():
		if districts.active!="":
			districts.cleared()
		else:
			_round_cleared()


func finish_defeat() -> void:
	if phase != Phase.LOST or has_node("RunSummary"): return
	Run.archives.finish(self,"Lost")
	Run.training.remember_run()
	music.clear()
	add_child(preload("res://scripts/run/run_summary.gd").new())


func _round_cleared() -> void:
	var runner := _player()
	if runner and runner.get("sets"):
		runner.sets.finish_round()
		if runner.dead: return
	terrain.reactions.settle(true)
	mutations.finish()
	if Run.archives.live: Run.archives.live.cleared()
	Run.mastery.session.clear_round(Run.round_num==VICTORY_ROUND and arena!=null)
	award_mastery(Run.mastery.WAVE)
	Run.mastery.save()
	events.finish(true)
	stations.end_round()
	if arena:
		# Make the victory lap safe even if the chest lands under a red light.
		for lamp in arena.get_children():
			if lamp is CellBuilder.PatternLight:
				lamp.set_grid(false,"pink")
		terrain.clear_hazards()
	if not arena:
		var earned := _challenge_pay(layout.pieces[newest].get("unlocks",[]))
		if earned>0:
			Run.scrap += earned
			Run.scrap_collected.emit(earned)
	var player := _player()
	if Run.round_num == VICTORY_ROUND and arena:
		phase = Phase.WON
		Run.archives.finish(self,"Won")
		Run.training.remember_run()
		if player.get("impacts"):
			player.impacts.show_reward(Run.mastery.Slot.VICTORY,player.global_position-Vector2(0,player.height+78.),Vector2.RIGHT,1.65)
		music.clear(true)
		player.invulnerable = 10.
		MenuAudio.play("reward")
		var first_clear := not Run.gold_unlocked
		if first_clear:
			Run.unlock_gold()
		_banner("RUN COMPLETE", "+1 SKILL POINT   /   CORRUPTION KING UNLOCKED FOR FUTURE RUNS" if first_clear else "%d ROUNDS   /   +1 SKILL POINT" % VICTORY_ROUND)
		run_won.emit()
		# a moment to take it in, then back to the main menu for a fresh run
		var back := create_tween()
		back.tween_interval(6.0)
		back.tween_callback(Run.new_run)
		back.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
		return
	phase = Phase.CHEST
	music.clear()
	var has_chest := Difficulty.has_chip_chest(Run.round_num)
	if arena:
		MenuAudio.play("reward")
		_banner("BOSS DEFEATED", "+1 SKILL POINT    /    P  SKILL TREE    /    E  OPEN CHEST")
	elif mutations.pending:
		var bonus: String = mutations.Rules.DATA[mutations.pending][0].to_upper()
		_banner("AREA CLEARED","E  CLAIM "+bonus+" REWARD"+(" AND OPEN CHEST" if has_chest else " AND CONTINUE"))
	elif has_chest:
		_banner("AREA CLEARED", "A CHEST HAS DROPPED - OPEN IT WITH E")
	else:
		_banner("AREA CLEARED", "E  CONTINUE    /    NEXT CHIP CHEST  ·  ROUND %d" % (Run.round_num+1))
	var nav_map := get_world_2d().navigation_map
	var spot: Vector2 = player.global_position if player else Vector2.ZERO
	var lift: float = player.height if player else 0.
	var surface = player.on_piece if player else null
	for attempt in 30:
		# Keep the drop within the interaction ellipse, even on a narrow stair.
		var want: Vector2 = spot + Vector2.RIGHT.rotated(randf() * TAU) * Vector2(1.0, 0.5) * randf_range(85.0, 110.0)
		var p := NavigationServer2D.map_get_closest_point(nav_map, want)
		if p.distance_to(want) < 25.0 and ((p-spot)*Vector2(1,2)).length() <= 115.:
			if player and player.test_move(player.global_transform,p-spot):
				continue
			# Keep the reward on the player's side of a wall or overpass.
			var floor_at := CellBuilder.WalkableScript.level_height(get_tree(),p,surface)
			if floor_at[1] != surface or absf(floor_at[0]-lift) > 45.:
				continue
			spot = p
			lift = floor_at[0]
			break
	chest = Chest.new()
	chest.exit_only = not has_chest
	chest.golden = arena != null
	chest.lift = lift
	if surface:
		chest.z_index = 1
	chest.director = self
	_world().add_child(chest)
	chest.global_position = spot
	if chest.golden and player and player.get("impacts") and player.impacts.finale:
		var f = player.impacts.finale
		chest.from_wreckage(f.pos,f.tint)


## Both exits and chests leave time for shops and optional encounters.
func chest_opened() -> void:
	events.finish()
	phase = Phase.PICKING
	_banner_t = 0.0
	if resting:
		resting = false
		chest.vanish()
		chest = null
		_offer_map(false)
		return
	if not arena:
		var cleared: Dictionary = layout.pieces[newest]
		var pay := 0
		if cleared.get("kind") == "Risk and reward":
			pay = Expansion.SCRAP * (2 if cleared.get("rarity")=="Corrupted" else 1)
		if Difficulty.has_chip_chest(Run.round_num) and city_perks.has("jackpot") and bonus_rng.randf() < .25:
			pay += 25
		if pay:
			Run.scrap += pay
			stations.notice("+%d Scrap   /   City bonus" % pay)
	if arena:
		picker = preload("res://scripts/run/gold_picker.gd").offer(self,Run.roll_gold(3),"BOSS REWARD  /  CHOOSE ONE")
		await picker.done
	elif mutations.pending!="":
		await mutations.claim()
	if _player().get("sets") and _player().sets.bounty: await _player().sets.claim(self)
	if rivals.bounty!="":
		var chip := rivals.reward_chip()
		rivals.bounty = ""
		if chip!="":
			var reward := ChipPicker.new()
			reward.choices = [chip]
			reward.salvage = Rivals.SCRAP
			picker = reward
			add_child(reward)
			var result: Array = await reward.picked
			if result[0].is_empty(): Run.scrap += Rivals.SCRAP
			else: Run.add_chips(result[0])
		else:
			Run.scrap += Rivals.SCRAP
			stations.notice("Rival bounty   /   +%d Scrap" % Rivals.SCRAP)
	if not Difficulty.has_chip_chest(Run.round_num):
		_on_chips_picked([],0)
		return
	var p := ChipPicker.new()
	p.prepare_chest(stations.chest_bonus,arena==null,_vegas_chest)
	stations.chest_bonus = 0
	if not arena:
		_vegas_chest = false
	p.picked.connect(_on_chips_picked)
	picker = p
	add_child(p)


func _on_chips_picked(ids: Array, target: int) -> void:
	Run.add_chips(ids, target)
	picker = null
	await unlocks.present()
	if arena and Run.round_num == Difficulty.BOSS_ROUNDS[0] and Run.prestige == "":
		var menu := PrestigeMenu.new()
		menu.hero = Run.character
		menu.reward = true
		picker = menu
		add_child(menu)
		await menu.closed
		picker = null
	Run.round_num += 1
	if chest:
		chest.vanish()
		chest = null
	await get_tree().process_frame
	var defeated_boss := ""
	if arena:
		defeated_boss = arena.get_meta("defeated_boss","")
		await _leave_arena()
	if boss_schedule.has(Run.round_num):
		await _enter_arena(boss_schedule[Run.round_num])
		return
	# Offer up to three of the rider's remaining augments.
	if (Run.round_num - 1) % AUGMENT_EVERY == 0 and Run.augments.size() < Run.augment_limit():
		var ap := OfferPicker.new()
		ap.kind = "augment"
		ap.title = "NEW NEURAL AUGMENT"
		ap.choices = OfferPicker.roll("augment", 3, Run.augments)
		if not defeated_boss.is_empty():
			ap.title = defeated_boss.to_upper()+"   /   NEURAL AUGMENT"
		picker = ap
		add_child(ap)
		var aug: String = await ap.picked
		Run.equip_augment(Run.augments.size(), aug)
		var player := _player()
		if player and player.abilities:
			player.abilities.sync_augments()
		picker = null
		await unlocks.present()
		await get_tree().process_frame
	_offer_map(true)


func _offer_map(allow_rest: bool) -> void:
	var sites := layout.site_offers(rng, newest, _station_offer())
	Expansion.offer_specials(layout,sites,rng,allow_rest)
	if sites.is_empty():
		push_warning("CellDirector: no piece fits the map - the round is fought where you are")
		await _rebake_nav()
		_start_round()
		return
	var pp := PiecePicker.new()
	pp.mini = get_parent().get_node("HUD/Minimap")
	pp.generator = terrain.generator
	pp.map_seed = rng.seed
	Bonuses.deal(layout.pieces,sites,city_perks,combo_counts)
	mutations.Rules.deal(layout.pieces,sites,Run.round_num,rng.seed,Run.mutation_perks)
	for at in layout.pieces:
		pp.existing[at] = PieceBuilder.levels(layout.pieces[at])
		pp.locations[at] = layout.pieces[at].get("location","Street")
	pp.sites = sites
	var tile := CellBuilder.tile_of(_player().global_position) + Vector2(.5,.5)
	pp.player_site = Vector2i((tile / PieceBuilder.SIZE).floor())
	pp.picked.connect(_on_piece_picked.bind(pp))
	picker = pp
	add_child(pp)


func _station_offer() -> String:
	if Run.round_num < _station_round:
		return ""
	if rng.randf() < .05:
		return "exchange"
	if _station_pool.is_empty():
		_station_pool = PieceBuilder.Stations.ITEMS.keys()
		PieceBuilder._shuffle(_station_pool, rng)
	for kind in _station_pool:
		if Run.round_num < VICTORY_ROUND or kind not in ["generator","tuner","bounty"]:
			return kind
	return ""


func _commit_combos(piece: Dictionary):
	var actor := _player()
	var extra_health := 30 if piece.get("rarity")=="Legendary" else 0
	for key in piece.get("unlocks",[]):
		combo_counts[key] = combo_counts.get(key,0)+1
		if key in Bonuses.ONCE or key in Bonuses.TRIOS:
			city_perks[key] = true
		match key:
			"fair": Run.scrap += 15
			"reclaim": Run.scrap += 22
			"uplink": Run.scrap += 25
			"wellness": extra_health += 12
			"nursery": extra_health += 15
			"lifesupport": extra_health += 30
			"prototype","retool":
				if Run.equipment_level<3:
					stations.Menu.raise_level(actor)
				else:
					stations.reward("Prototype")
			"relief": stations.reward("Medical supplies")
			"stockpile","orbit": stations.reward(Bonuses.title(key))
			"vegas": _vegas_chest = true
			"nightmarket","orbital":
				Run.scrap += 30 if key=="nightmarket" else 40
				stations.reward(Bonuses.title(key))
	if extra_health:
		Run.clinic_health += extra_health
		actor._apply_run_stats(false)
	for key in piece.get("chains",{}):
		var sites: Array = piece.chains[key]
		for block in _world().get_children():
			if block.has_meta("grid") and block.get_meta("grid") in sites:
				var data: Dictionary = block.get_meta("piece")
				data.get_or_add("district_names",[]).append(Bonuses.title(key))
				block.get_node("Rim").link_color(Color(Bonuses.TRIOS[key][3]))


func _apply_wave_combos(actor, keys: Array):
	stations.combo_goals = keys.filter(func(key): return key in ["stakes","wholesale"])
	if city_perks.has("greenbelt"):
		actor.heal(actor.max_health*.15)
	if city_perks.has("circuit"):
		Run.scrap += 8
	if city_perks.has("ghostnet"):
		actor.restore_shield(30.)
	if city_perks.has("coldchain"):
		actor.add_overshield(35.,12.)
	if "antidote" in keys:
		actor.heal(actor.max_health*.30)
	if "reserve" in keys:
		actor.add_overshield(60.,20.)
	if "watch" in keys:
		actor.add_overshield(50.,20.)
	# A permanent opener must never shorten a longer pickup or pairing.
	for key in Bonuses.OPENERS:
		if key not in keys and not city_perks.has(key):
			continue
		var effects: Dictionary = Bonuses.OPENERS[key]
		for buff in effects:
			if actor.buffs.get(buff,0.)<effects[buff]:
				actor._start_buff(buff,effects[buff])
			if buff=="cooldown":
				actor.dash_charge_timer = minf(actor.dash_charge_timer,actor.dash_cooldown_length())


func _challenge_pay(keys: Array) -> int:
	var pay := 0
	if "wholesale" in keys and stations.elapsed<=20.:
		pay += 30
	if "stakes" in keys and Run.hits_taken==stations.baseline[0]:
		pay += 40
	return pay


func _on_piece_picked(index: int, pp: Node) -> void:
	picker = null
	var piece: Dictionary = pp.choices[index]
	if piece.has("station") and piece.get("kind") != "Sanctuary":
		_station_pool.erase(piece.station)
		_station_round = Run.round_num + rng.randi_range(2,3)
	wave_sites = [piece.site]
	for part in piece.get("extensions",[]):
		_attach(part,part.site,false)
		wave_sites.append(part.site)
	_attach(piece, piece.site)
	_commit_combos(piece)
	var anchor := last_piece
	await _rebake_nav()
	if piece.get("kind") == "Sanctuary":
		resting = true
		phase = Phase.CHEST
		_relocate(anchor.global_position + CellBuilder.tile_pos(3,3))
		var player := _player()
		player.heal(player.max_health * .5)
		chest = Chest.new()
		chest.exit_only = true
		chest.director = self
		chest.lift = player.height
		chest.z_index = 1
		_world().add_child(chest)
		chest.global_position = player.global_position + Vector2(85,0)
		_banner("SANCTUARY","REST AND SHOP   /   E TO CONTINUE")
		return
	_start_round()


# ---------------------------------------------------------------- drawing

# Glowing barriers across the map's open edges (where the next piece could attach).
func _cache_barriers() -> void:
	_barriers.clear()
	for at in order:
		var o := MapLayout.tile_origin(at)
		for f in layout.frontier(at):
			var side: String = f[1]
			for r in PieceBuilder.segment_runs(layout.pieces[at], side, f[2]):
				var a := Vector2.ZERO
				var b := Vector2.ZERO
				match side:
					"nw":
						a = Vector2(o.x - 0.5, o.y - 0.5 + r[0]); b = Vector2(o.x - 0.5, o.y - 0.5 + r[1])
					"se":
						a = Vector2(o.x + PieceBuilder.SIZE - .5, o.y - 0.5 + r[0]); b = Vector2(o.x + PieceBuilder.SIZE - .5, o.y - 0.5 + r[1])
					"ne":
						a = Vector2(o.x - 0.5 + r[0], o.y - 0.5); b = Vector2(o.x - 0.5 + r[1], o.y - 0.5)
					"sw":
						a = Vector2(o.x - 0.5 + r[0], o.y + PieceBuilder.SIZE - .5); b = Vector2(o.x - 0.5 + r[1], o.y + PieceBuilder.SIZE - .5)
				var w0 := CellBuilder.tile_pos(a.x, a.y)
				var w1 := CellBuilder.tile_pos(b.x, b.y)
				_barriers.append(Vector4(w0.x,w0.y,w1.x,w1.y))


func _draw() -> void:
	if arena: return
	var view := get_global_transform_with_canvas().affine_inverse()*get_viewport_rect().grow(60.)
	var t := Time.get_ticks_msec() / 1000.0
	for segment in _barriers:
		var w0 := Vector2(segment.x,segment.y)
		var w1 := Vector2(segment.z,segment.w)
		if not view.intersects(Rect2(w0,Vector2.ONE).expand(w1)): continue
		var flick := 0.75 + 0.25 * sin(t * 7.0 + w0.x * 0.01)
		# Pulse over the rim only where another piece can attach.
		draw_line(w0, w1, Color(1,.8,.96,.67 * flick), 2.5, true)
		var lift := Vector2(0,52)
		draw_polygon(PackedVector2Array([w0, w1, w1-lift, w0-lift]),
			PackedColorArray([Color(BARRIER_COLOR,.13*flick), Color(BARRIER_COLOR,.13*flick),
				Color(BARRIER_COLOR,0),Color(BARRIER_COLOR,0)]))


func _banner(text: String, sub: String) -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_t = 3.5


func _draw_banner(c: Control) -> void:
	var view := c.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	events.draw_sky(c)
	if archive_notice_time>0.:
		var fade := clampf(minf((2.8-archive_notice_time)*6.,archive_notice_time*3.),0.,1.)
		var p := Vector2(view.x-445.+(1.-fade)*80.,view.y-314.)
		c.draw_rect(Rect2(p,Vector2(410,66)),Color(.08,.03,.16,.92*fade))
		c.draw_rect(Rect2(p,Vector2(5,66)),Color(1.,.24,.64,fade))
		c.draw_string(font,p+Vector2(16,26),"NEW PERSONAL BEST",HORIZONTAL_ALIGNMENT_LEFT,380,18,Color(1.,.8,.34,fade))
		c.draw_string(font,p+Vector2(16,53),archive_notice,HORIZONTAL_ALIGNMENT_LEFT,380,19,Color(1.,1.,1.,fade))
	var top := "ROUND %d / %d" % [Run.round_num, VICTORY_ROUND]
	preload("res://scripts/run/combat_clock.gd").draw(c, int(Run.combat_seconds), Run.round_num)
	if phase == Phase.FIGHT:
		if districts.active!="" and is_instance_valid(districts.field):
			districts.field.draw_event(c)
		if districts.active!="" and districts.active!="zero":
			top = districts.field.status()
		elif arena and not alive.is_empty():
			var boss = alive[0]
			top += "   ·   " + boss.display_name.to_upper()
			var bar := Rect2(view.x*.5-210,111,420,9)
			c.draw_rect(bar.grow(2),Color("0c0c1e"))
			bar.size.x *= boss.health/boss.max_health
			c.draw_rect(bar,Color("ff419a"))
			if districts.active=="zero":
				top = "DISTRICT 00   /   THE ARCHITECT   /   "+("II" if boss.phase_two else "I")
				var message: String = boss.status()
				var at := Vector2(view.x*.5-font.get_string_size(message,0,-1,20).x*.5,151)
				c.draw_string_outline(font,at,message,0,-1,20,6,Color.BLACK)
				c.draw_string(font,at,message,0,-1,20,Color.WHITE)
		elif events.active=="gridlock" and is_instance_valid(events.vehicle) and not events.vehicle.dead:
			top += "   ·   GRIDLOCK"
		else:
			top += "   ·   ENEMIES LEFT %d" % alive.size()
			rivals.draw(c,font,view.x*.5)
	elif phase == Phase.CHEST:
		if not stations.encounter.is_empty():
			top += "   ·   FINISH THE ENCOUNTER"
		else:
			top += "   ·   CONTINUE (E)" if chest and chest.exit_only else "   ·   OPEN THE CHEST (E)"
		if rivals.bounty!="": top += "   +   RIVAL BOUNTY"
	var tw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.85))
	c.draw_string(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.75, 0.9))
	var actor := _player()
	if actor and actor.get("impacts") and actor.impacts.finale:
		var fx = actor.impacts
		fx.Paint.title(c,Vector2(view.x*.5,view.y*.23),fx.boss_name,fx.finale)
		return
	if _banner_t <= 0.0 and phase != Phase.WON:
		return
	var a := 1.0 if phase == Phase.WON else clampf(_banner_t / 0.5, 0.0, 1.0) * clampf((3.5 - _banner_t) / 0.25, 0.0, 1.0)
	var y := view.y * 0.3
	if phase==Phase.FIGHT and is_instance_valid(rivals.active):
		# Keep the wave or city event readable without covering the entrance.
		var line := _banner_text+"   /   "+_banner_sub
		var pos := Vector2(0,274 if rivals.intro>0. else 192)
		c.draw_string_outline(font,pos,line,HORIZONTAL_ALIGNMENT_CENTER,view.x,20,6,Color(0,0,0,a))
		c.draw_string(font,pos,line,HORIZONTAL_ALIGNMENT_CENTER,view.x,20,Color(1,.85,.95,a))
		return
	if phase==Phase.FIGHT and districts.active=="zero" and is_instance_valid(districts.field):
		districts.field.draw_arrival(c,_banner_text,_banner_sub,_banner_t)
		return
	var display := preload("res://scripts/metro_ui.gd").font()
	if arena and arena.has_node("Stage") and phase==Phase.FIGHT:
		# Keep the middle clear during the opening camera move and first tell.
		var stage = arena.get_node("Stage")
		var hue: Color = stage.LIGHTS[stage.arena][0]
		var at := Vector2(view.x*.044,view.y*.27)
		a *= smoothstep(2.32,2.75,_banner_t)
		c.draw_line(at-Vector2(16,47),at+Vector2(-16,42),Color(hue,a),5)
		c.draw_string_outline(display,at,_banner_text,0,-1,46,8,Color(0,0,0,a))
		c.draw_string(display,at,_banner_text,0,-1,46,Color(hue,a))
		c.draw_string_outline(font,at+Vector2(0,34),_banner_sub,0,-1,21,6,Color(0,0,0,a))
		c.draw_string(font,at+Vector2(0,34),_banner_sub,0,-1,21,Color(1,.9,.96,a))
		return
	var accent: Color = events.EVENTS[events.active][2] if events.active!="" else Color(1,.3,.75)
	if districts.active!="":
		accent = districts.DATA[districts.active][1]
	var w := display.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	c.draw_rect(Rect2(0, y - 80, view.x, 130), Color(0, 0, 0, 0.45 * a))
	c.draw_string_outline(display, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 10, Color(0, 0, 0, a))
	c.draw_string(display, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(accent,a))
	var w2 := font.get_string_size(_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, a))
	c.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.95, a))


# Spawn checks and pursuit use the same surface graph, including paths that
# leave street level and come back down at the other side of a bridge.
func _reachable(nav_map: RID, player: Node2D, spot: Vector2) -> bool:
	if not player:
		return true
	if not NavigationServer2D.map_get_closest_point_owner(nav_map,spot).is_valid():
		return false
	wave_nav.focus(self,player)
	return wave_nav.reachable(spot,CellBuilder.WalkableScript.level_height(get_tree(),spot)[1])


func _ground_target(player: Node2D) -> Vector2:
	var target := player.global_position
	var deck = player.on_piece
	if deck and not deck.district:
		if deck.modular:
			var route: Array = deck.route_to_ground()
			if not route.is_empty():
				deck = route.back()
		target = deck.entry_point()
	return target
