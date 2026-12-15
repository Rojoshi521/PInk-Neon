extends Node2D
## Runs the roguelike on a map the player builds from cells (docs/map_cells.md):
##
##   round 1      one piece, enemies in it
##   clear it     a chest drops: open it (E), pick 1 of 3 microchips
##   then         choose a site and one of its compatible cells for the next wave
##   every 10th   fight in a dedicated arena. The third boss ends the run.
##
## Who turns up each round: scripts/run/difficulty.gd. The map's open edges are walled off with
## glowing barriers until something is attached there.

signal run_won

const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const MapLayout = preload("res://scripts/map/map_layout.gd")
const ChipPicker = preload("res://scripts/run/chip_picker.gd")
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
const ENEMY_SCENES := {
	"h1": "res://scenes/characters/guard_h1.tscn",
	"h2": "res://scenes/characters/guard_h2.tscn",
	"h3": "res://scenes/characters/guard_h3.tscn",
	"hacker": "res://scenes/characters/hacker.tscn",
	"techie": "res://scenes/characters/techie.tscn",
	"mercenary": "res://scenes/characters/mercenary.tscn",
	"celebrity": "res://scenes/characters/celebrity.tscn",
	"billionaire": "res://scenes/characters/billionaire.tscn",
	"hermit": "res://scenes/characters/hermit.tscn",
	"ruffian": "res://scenes/characters/ruffian.tscn",
	"shinobi": "res://scenes/characters/shinobi.tscn",
	"gearhead": "res://scenes/characters/gearhead.tscn",
	"contractor": "res://scenes/characters/contractor.tscn",
	"surge": "res://scenes/characters/surge.tscn",
	"brute": "res://scenes/characters/brute.tscn",
	"wretch": "res://scenes/characters/wretch.tscn",
	"rat": "res://scenes/characters/rat.tscn",
	"ferret": "res://scenes/characters/ferret.tscn",
	"cat": "res://scenes/characters/cat.tscn",
	"pigeon": "res://scenes/characters/pigeon.tscn",
	"toad": "res://scenes/characters/toad.tscn",
	"crab": "res://scenes/characters/crab.tscn",
	"moth": "res://scenes/characters/moth.tscn",
	"h4": "res://scenes/characters/guard_h4.tscn",
	"addict": "res://scenes/characters/light_addict.tscn",
	"overseer": "res://scenes/characters/overseer.tscn",
	"mirror": "res://scenes/characters/mirror.tscn",
	"lamplighter": "res://scenes/characters/lamplighter.tscn",
	"chemist": "res://scenes/characters/chemist.tscn",
	"rusher": "res://scenes/characters/rusher.tscn",
	"blind_seer": "res://scenes/characters/blind_seer.tscn",
	"clipper": "res://scenes/characters/clipper.tscn",
	"inventor": "res://scenes/characters/inventor.tscn",
}
const BARRIER_COLOR := Color(1.0, 0.25, 0.7)

enum Phase { STARTING, FIGHT, CHEST, PICKING, WON }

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
var _banner_text := ""
var _banner_sub := ""
var _banner_t := 0.0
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
	add_child(unlocks)
	add_child(music)
	add_child(preload("res://scripts/run/city_ambience.gd").new())
	z_index = -7
	z_as_relative = false
	rng.seed = map_seed if map_seed != 0 else randi()
	events.rng.seed = rng.seed ^ 0xCAFE12
	add_child(events)
	_preload_enemies()
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var banner := Control.new()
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
	var first := PieceBuilder.generate(themes[rng.randi() % themes.size()], rng)
	_station_round = rng.randi_range(2,3)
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
var search_delay := 0.

func _physics_process(delta: float) -> void:
	if phase == Phase.FIGHT and districts.active=="" and not picker and not stations.menu:
		Run.advance_combat_clock(delta, _player())
		events.tick(delta)
		rivals.intro = maxf(0.,rivals.intro-delta)
	if exploration_enabled and not arena and not stations.menu:
		search_delay -= delta
		if search_delay <= 0:
			search_delay = 4.
			if phase == Phase.FIGHT:
				_focus_search(alive)
			if not stations.encounter.is_empty():
				_focus_search(stations.guards)

func _focus_search(group: Array) -> void:
	var actor := _player()
	if not actor:
		return
	var focus := Patrol.block(actor.global_position)
	for enemy in group:
		if not is_instance_valid(enemy) or not enemy.patrol:
			continue
		var route = enemy.patrol
		var active: bool = group.size() <= 3 and not actor.invisible and actor.state != "crouch"
		if route.searching != active or (active and route.search_block != focus):
			route.searching = active
			route.search_block = focus
			if enemy.state == enemy.State.WANDER:
				enemy.walking = false
				enemy.pause_timer = 0.


func _process(delta: float) -> void:
	if _scenes.size() < ENEMY_SCENES.size():
		_keep_loaded()        # take each enemy scene as soon as it has loaded, so it stays loaded
	if _banner_t > 0.0:
		_banner_t -= delta
	(_ui.get_node("Banner") as Control).queue_redraw()
	queue_redraw()


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _world() -> Node2D:
	return get_parent().get_node("World") as Node2D


# ---------------------------------------------------------------- the map

func _attach(piece: Dictionary, at: Vector2i) -> void:
	layout.place(piece, at)
	order.append(at)
	newest = at
	var node := PieceBuilder.build(piece, piece.get("seed", rng.randi()))
	var o := MapLayout.tile_origin(at)
	node.position = CellBuilder.tile_pos(o.x, o.y)
	node.set_meta("grid", at)
	_world().add_child(node)
	last_piece = node
	stations.register(node)
	for part in _world().get_children():
		if part.has_meta("grid") and part.has_node("Rim"):
			part.get_node("Rim").connect_piece(part.get_meta("grid"), layout)
	_tag_vaultable(node)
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
func _build_walls() -> void:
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


func _rebake_nav() -> void:
	var nav := get_parent().get_node_or_null("EnemyNavigation")
	if nav == null:
		return
	var map := get_world_2d().navigation_map
	var floors := []
	for at in order:
		var o := MapLayout.tile_origin(at)
		var ring := PackedVector2Array()
		for p in PieceBuilder.outline():
			ring.append(p + CellBuilder.tile_pos(o.x, o.y))
		floors.append(ring)
	nav.keep_away = CellBuilder.NAV_KEEP_AWAY
	nav.props_path = nav.get_path_to(_world())
	nav.floor_outline = floors[0]
	nav.extra_floor = floors.slice(1)
	if arena:
		nav.extra_floor = []
		var outline := CellBuilder.outline(CellDB.BossCells.SIZE)
		for i in outline.size():
			outline[i] += ARENA_ORIGIN
		nav.floor_outline = outline
	await get_tree().physics_frame
	var before := NavigationServer2D.map_get_iteration_id(map)
	nav.rebake()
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
		if NavigationServer2D.map_get_closest_point_owner(map, probe) != nav.get_rid():
			continue
		if NavigationServer2D.map_get_closest_point(map, probe).distance_to(probe) < 400.0:
			break


# ---------------------------------------------------------------- rounds

func _relocate(point: Vector2, deck: Node = null) -> void:
	var actor := _player()
	actor.velocity = Vector2.ZERO
	actor.dash_timer = 0.
	actor.on_piece = deck
	actor.global_position = point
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
	var rim := preload("res://scripts/map/city_rim.gd").new()
	rim.corners = CellBuilder.outline(cell.size)
	rim.z_index = -8
	arena.add_child(rim)
	arena.add_child(preload("res://tests/floor_grid.gd").ring_body(Vector2i.ZERO,cell.size))
	_world().add_child(arena)
	_relocate(arena.get_node("PlayerStart").global_position)
	await _rebake_nav()


func _enter_arena(id: String) -> void:
	var cell := CellDB.BossCells.make(id)
	await _load_arena(cell)
	stations.start_round(arena)
	_player().on_round_start()
	var boss := ArenaBoss.new()
	boss.setup(id,arena)
	boss.position = arena.get_node("BossStart").global_position
	get_parent().add_child(boss)
	alive.append(boss)
	history.append({"round":Run.round_num,"spot":newest,"theme":cell.theme,"layout":cell.name,"cells":[cell.id]})
	_banner(boss.display_name.to_upper(),CellDB.BossCells.SPECS[id][1].to_upper())
	phase = Phase.FIGHT
	music.fight(id)


func _leave_arena() -> void:
	while _player()._vaulting:
		await get_tree().physics_frame
	_relocate(return_position,return_piece)
	arena.queue_free()
	arena = null
	await get_tree().physics_frame

func _start_round() -> void:
	var event := events.roll(Run.round_num,event_chance)
	var power_out: bool = event=="blackout" or stations.next_power=="dark"
	stations.start_round(last_piece,event=="blackout")
	secrets.start_piece(last_piece,power_out)
	districts.offer(last_piece,event)
	var piece: Dictionary = layout.pieces[newest]
	history.append({"round": Run.round_num, "event":event, "spot": newest, "theme": piece.theme, "layout": piece.layout,
		"cells": piece.cells.map(func(c): return c.id)})
	var title := String(CellDB.THEMES[piece.theme][0])
	_banner("ROUND %d" % Run.round_num, title if Run.round_num == 1 else "NEW PIECE: " + title)
	var player := _player()
	if player:
		player.on_round_start()
	var roster := Run.wave_roster()
	events.begin(self,event,roster)
	if event!="":
		_banner(events.EVENTS[event][0],events.status())
	if stations.bounty == "elite":
		for i in 3:
			roster.push_front(Difficulty.ENDLESS_ELITES.pick_random())
	_spawn_wave(roster)
	# A late navigation sync should not award an empty wave. Retry the
	# original roster only if no enemies were placed.
	if alive.is_empty() and not roster.is_empty():
		await _rebake_nav()
		_spawn_wave(roster)
	if not alive.is_empty():
		var rival := rivals.roll(Run.round_num,rival_chance)
		rivals.spawn(self,rival)
		history.back()["rival"] = rival if is_instance_valid(rivals.active) else ""
	phase = Phase.FIGHT
	music.fight()
	if alive.is_empty():
		push_warning("CellDirector: no room to spawn this round's enemies")
		_round_cleared()


## Enemy scenes take 0.5-2 s each to load (all their animation frames), and Godot drops them
## from memory once the last enemy of that kind is gone - loading them in the middle of a wave
## froze the game for seconds every round. So they all start loading in the background when the
## run starts, and are kept here for the whole run.
static var _scenes := {}     # (static: kept when the level reloads after you die)


func _preload_enemies() -> void:
	# (not without a screen: the test renderer can't make textures from two threads at once -
	# the simulated runs load each kind the first time it's needed and keep it)
	if DisplayServer.get_name() == "headless":
		return
	for kind in ENEMY_SCENES:
		if not _scenes.has(kind):
			ResourceLoader.load_threaded_request(ENEMY_SCENES[kind])


func _enemy_scene(kind: String) -> PackedScene:
	if not _scenes.has(kind):
		var path: String = ENEMY_SCENES[kind]
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_scenes[kind] = ResourceLoader.load_threaded_get(path)   # (waits only if it isn't done yet)
		else:
			_scenes[kind] = load(path)
	return _scenes[kind]


func _keep_loaded() -> void:
	for kind in ENEMY_SCENES:
		if not _scenes.has(kind) and ResourceLoader.load_threaded_get_status(ENEMY_SCENES[kind]) == ResourceLoader.THREAD_LOAD_LOADED:
			_enemy_scene(kind)


func _spawn_wave(roster: Array) -> void:
	var player := _player()
	var nav_map := get_world_2d().navigation_map
	var used: Array = []
	for kind in roster:
		var spot = _spawn_spot(player, nav_map, used)
		if spot == null:
			continue
		used.append(spot)
		var e = _enemy_scene(kind).instantiate()
		e.respawn_time = 0.0
		e.max_health *= Run.enemy_health_mult()
		e.position = spot
		get_parent().add_child(e)
		events.modify(e)
		if exploration_enabled:
			e.patrol = Patrol.new(order, alive.size())
		if stations.bounty == "elite" and alive.size()<3:
			e.set_meta("extra_elite",true)
		alive.append(e)
		Explosion.blast(get_parent(), spot, 90.0, 0.0, BARRIER_COLOR, {})


# A walkable spot in the newest piece, as far from the player as it can find (the new piece is
# usually right next to him: enemies come from its far side, not on top of him), and apart
# from the others.
func _spawn_spot(player: Node2D, nav_map: RID, used: Array):
	var best = null
	var best_d := -1.0
	for attempt in 60:
		var o := MapLayout.tile_origin(newest)
		var want := CellBuilder.tile_pos(o.x + rng.randf_range(0.2, PieceBuilder.SIZE - .7), o.y + rng.randf_range(0.2, PieceBuilder.SIZE - .7))
		var spot := NavigationServer2D.map_get_closest_point(nav_map, want)
		if spot.distance_to(want) > 30.0:
			continue
		var crowded := false
		for u in used:
			if spot.distance_to(u) < 160.0:
				crowded = true
		if crowded:
			continue
		var d := spot.distance_to(player.global_position) if player else 1000.0
		if d > best_d and _reachable(nav_map, player, spot):
			best_d = d
			best = spot
	if best != null and best_d >= MIN_SPAWN_DISTANCE:
		return best
	# the new piece is too close all over: anywhere on the map far enough away
	for attempt in 60:
		var o2 := MapLayout.tile_origin(order[rng.randi() % order.size()])
		var want2 := CellBuilder.tile_pos(o2.x + rng.randf_range(0.2, PieceBuilder.SIZE - .7), o2.y + rng.randf_range(0.2, PieceBuilder.SIZE - .7))
		var spot2 := NavigationServer2D.map_get_closest_point(nav_map, want2)
		if spot2.distance_to(want2) > 30.0:
			continue
		if player and spot2.distance_to(player.global_position) < MIN_SPAWN_DISTANCE:
			continue
		var crowded2 := false
		for u in used:
			if spot2.distance_to(u) < 160.0:
				crowded2 = true
		if not crowded2 and _reachable(nav_map, player, spot2):
			return spot2
	return best


## Called by every enemy that goes down for good.
func register_reinforcement(caller: Node, guard: Node) -> void:
	if alive.has(caller) and not alive.has(guard):
		if exploration_enabled and not arena and guard.has_method("_wander") and guard.patrol == null:
			guard.patrol = Patrol.new(order, alive.size())
		events.modify(guard)
		alive.append(guard)


func award_mastery(amount: int):
	if Run.mastery.earn(Run.character,amount):
		var rank := Run.mastery.rank(Run.character)
		_player()._say("MASTERY %02d  /  %s" % [rank,Run.mastery.title(Run.character,0,rank).to_upper()],"pink")
		MenuAudio.play("upgrade")

func _exit_tree():
	Run.mastery.save()

func on_enemy_down(npc: Node) -> void:
	stations.on_enemy_down(npc)
	if not alive.has(npc):
		return
	if npc.get("dead")==true:
		if npc is ArenaBoss or npc.get("boss_id")=="architect": award_mastery(Run.mastery.BOSS)
		elif npc.is_in_group("corrupted_rival"): award_mastery(Run.mastery.RIVAL)
		else: award_mastery(Run.mastery.KILL)
	rivals.defeated(npc)
	alive.erase(npc)
	if alive.size() == 3:
		search_delay = 0.
	if npc.get("boss_id")=="architect":
		npc.create_tween().tween_interval(.65).finished.connect(npc.queue_free)
	if npc is ArenaBoss:
		if npc.boss_id=="prism": districts.prism_down = true
		Run.skills.award(Run.character)
		npc.create_tween().tween_interval(1.6).finished.connect(npc.queue_free)
	if phase == Phase.FIGHT and alive.is_empty():
		if districts.active!="":
			districts.cleared()
		else:
			_round_cleared()


func _round_cleared() -> void:
	award_mastery(Run.mastery.WAVE)
	Run.mastery.save()
	events.finish()
	stations.end_round()
	var player := _player()
	if Run.round_num == VICTORY_ROUND and arena:
		phase = Phase.WON
		music.clear(true)
		player.invulnerable = 10.
		MenuAudio.play("reward")
		var first_clear := not Run.gold_unlocked
		if first_clear:
			Run.unlock_gold()
		_banner("RUN COMPLETE", "+1 SKILL POINT   /   CORRUPTION KING UNLOCKED FOR FUTURE RUNS" if first_clear else "30 ROUNDS   /   +1 SKILL POINT")
		run_won.emit()
		# a moment to take it in, then back to the main menu for a fresh run
		var back := create_tween()
		back.tween_interval(6.0)
		back.tween_callback(Run.new_run)
		back.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
		return
	phase = Phase.CHEST
	music.clear()
	if arena:
		MenuAudio.play("reward")
		_banner("BOSS DEFEATED", "+1 SKILL POINT    /    P  SKILL TREE    /    E  OPEN CHEST")
	else:
		_banner("AREA CLEARED", "A CHEST HAS DROPPED - OPEN IT WITH E")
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
	chest.golden = arena != null
	chest.lift = lift
	if surface:
		chest.z_index = 1
	chest.director = self
	_world().add_child(chest)
	chest.global_position = spot


## The chest was opened: show the chips.
func chest_opened() -> void:
	phase = Phase.PICKING
	_banner_t = 0.0
	if arena:
		picker = preload("res://scripts/run/gold_picker.gd").offer(self,Run.roll_gold(3),"BOSS REWARD  /  CHOOSE ONE")
		await picker.done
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
	var p := ChipPicker.new()
	p.prepare_chest(stations.chest_bonus,arena == null)
	p.picked.connect(_on_chips_picked)
	picker = p
	add_child(p)


func _on_chips_picked(ids: Array, target: int) -> void:
	Run.add_chips(ids, target)
	picker = null
	await unlocks.present()
	if arena and Run.round_num == 10 and Run.prestige == "":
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
	if arena:
		await _leave_arena()
	if Run.round_num in Difficulty.BOSSES:
		await _enter_arena(Difficulty.BOSSES[Run.round_num])
		return
	# Offer up to three of the rider's remaining augments.
	if (Run.round_num - 1) % AUGMENT_EVERY == 0 and Run.augments.size() < Run.augment_limit():
		var ap := OfferPicker.new()
		ap.kind = "augment"
		ap.title = "NEW NEURAL AUGMENT"
		ap.choices = OfferPicker.roll("augment", 3, Run.augments)
		if Run.round_num == 11:
			ap.title = "RAMPAGE   /   NEURAL AUGMENT"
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
	# then the next piece of the map
	var sites := layout.site_offers(rng, newest, _station_offer())
	if sites.is_empty():
		push_warning("CellDirector: no piece fits the map - the round is fought where you are")
		await _rebake_nav()
		_start_round()
		return
	var pp := PiecePicker.new()
	for at in layout.pieces:
		pp.existing[at] = PieceBuilder.levels(layout.pieces[at])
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


func _on_piece_picked(index: int, pp: Node) -> void:
	picker = null
	var piece: Dictionary = pp.choices[index]
	if piece.has("station"):
		_station_pool.erase(piece.station)
		_station_round = Run.round_num + rng.randi_range(2,3)
	_attach(piece, piece.site)
	await _rebake_nav()
	_start_round()


# ---------------------------------------------------------------- drawing

# Glowing barriers across the map's open edges (where the next piece could attach).
func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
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
	var top := "ROUND %d / %d" % [Run.round_num, VICTORY_ROUND]
	preload("res://scripts/run/combat_clock.gd").draw(c, int(Run.combat_seconds), Run.round_num)
	if phase == Phase.FIGHT:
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
		else:
			top += "   ·   ENEMIES LEFT %d" % alive.size()
			rivals.draw(c,font,view.x*.5)
	elif phase == Phase.CHEST:
		top += "   ·   OPEN THE CHEST (E)"
		if rivals.bounty!="": top += "   +   RIVAL BOUNTY"
	var tw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.85))
	c.draw_string(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.75, 0.9))
	if _banner_t <= 0.0 and phase != Phase.WON:
		return
	var a := 1.0 if phase == Phase.WON else clampf(_banner_t / 0.5, 0.0, 1.0) * clampf((3.5 - _banner_t) / 0.25, 0.0, 1.0)
	var y := view.y * 0.3
	var display := preload("res://scripts/metro_ui.gd").font()
	var accent: Color = events.EVENTS[events.active][2] if events.active!="" else Color(1,.3,.75)
	var w := display.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	c.draw_rect(Rect2(0, y - 80, view.x, 130), Color(0, 0, 0, 0.45 * a))
	c.draw_string_outline(display, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 10, Color(0, 0, 0, a))
	c.draw_string(display, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(accent,a))
	var w2 := font.get_string_size(_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, a))
	c.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.95, a))


# Can enemies walk from here to the player? (A spot in a pocket nobody can get into or out of
# would leave the round unfinishable.)
func _reachable(nav_map: RID, player: Node2D, spot: Vector2) -> bool:
	if player == null:
		return true
	var target := player.global_position
	var deck = player.on_piece
	if deck:
		if deck.modular:
			var route: Array = deck.route_to_ground()
			if not route.is_empty():
				deck = route.back()
		target = deck.entry_point()
	var path := NavigationServer2D.map_get_path(nav_map, spot, target, true)
	return not path.is_empty() and path[-1].distance_to(target) < 80.0
