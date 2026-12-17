extends Node2D
## Runs the roguelike: the map starts as one small open area, the rest locked behind glowing
## barriers in the dark. Each round sends enemies into the newest area; clear them all and a
## chest drops. Open it (E), pick one of 3 microchips, and the next area unlocks with new enemies.
## Once every area is open, rounds keep coming with more and tougher enemies across the map.
##
## Areas are rectangles of map tiles (i, j) - see ZONES. Enemies per round: see _roster().

const ChipPicker = preload("res://scripts/run/chip_picker.gd")
const Chest = preload("res://scripts/run/chest.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const Pickup = preload("res://scripts/run/scrap_pickup.gd")

const ZONES := [
	{"name": "LOADING YARD", "rect": [-3.0, 11.0, 6.5, 17.0]},
	{"name": "FIRE ESCAPE BLOCK", "rect": [11.0, 31.0, 6.5, 17.0]},
	{"name": "NORTH LOTS", "rect": [-3.0, 31.0, -3.0, 6.5]},
	{"name": "BALCONY ROW", "rect": [-3.0, 11.0, 17.0, 31.0]},
	{"name": "ROOFTOP DECK", "rect": [11.0, 31.0, 17.0, 31.0]},
]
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

enum Phase { STARTING, FIGHT, CHEST, PICKING }
var music := preload("res://scripts/run/run_music.gd").new()
var phase := Phase.STARTING
var alive: Array = []
var _locks := {}             # zone index -> {body, shade}
var _banner_text := ""
var _banner_sub := ""
var _banner_t := 0.0
var _chest: Node2D = null
var _ui: CanvasLayer


static func tile_pos(i: float, j: float) -> Vector2:
	return Vector2((i - j) * 128.0, (i + j) * 64.0)


var unlocks := preload("res://scripts/run/synergy_unlock.gd").new()


func _ready() -> void:
	add_to_group("run_director")
	add_child(unlocks)
	add_child(music)
	add_child(preload("res://scripts/run/city_ambience.gd").new())
	z_index = -7
	z_as_relative = false
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var banner := Control.new()
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.draw.connect(_draw_banner.bind(banner))
	banner.name = "Banner"
	_ui.add_child(banner)
	_tag_vaultable()
	# lock every area this round hasn't reached yet
	var open_count := mini(Run.round_num, ZONES.size())
	for z in range(open_count, ZONES.size()):
		_lock(z)
	await _rebake_nav()
	Run.enemy_time = 1.0
	# a new run: choose the 4 Neural Augments first
	if not Run.loadout_done:
		var ls = load("res://scripts/run/loadout_screen.gd").new()
		add_child(ls)
		await ls.done
		var pl := get_tree().get_first_node_in_group("player")
		if pl and pl.abilities:
			pl.abilities.refresh()
	_start_round(false)


func _physics_process(delta: float) -> void:
	if phase == Phase.FIGHT:
		Run.advance_combat_clock(delta, get_tree().get_first_node_in_group("player"))


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
	(_ui.get_node("Banner") as Control).queue_redraw()
	queue_redraw()


# ---------------------------------------------------------------- areas

func zone_polygon(z: int) -> PackedVector2Array:
	var r: Array = ZONES[z].rect
	return PackedVector2Array([tile_pos(r[0], r[2]), tile_pos(r[1], r[2]), tile_pos(r[1], r[3]), tile_pos(r[0], r[3])])


func is_open(z: int) -> bool:
	return not _locks.has(z)


func _zone_of_tile(i: float, j: float) -> int:
	for z in ZONES.size():
		var r: Array = ZONES[z].rect
		if i >= r[0] and i <= r[1] and j >= r[2] and j <= r[3]:
			return z
	return -1


func _lock(z: int) -> void:
	var poly := zone_polygon(z)
	# solid: nobody walks (or shoots) in
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("zone_barrier")
	var cp := CollisionPolygon2D.new()
	cp.polygon = poly
	body.add_child(cp)
	get_parent().add_child.call_deferred(body)
	# dark over the floor
	var shade := Polygon2D.new()
	shade.polygon = poly
	shade.color = Color(0.0, 0.0, 0.02, 0.85)
	shade.z_index = -8
	shade.z_as_relative = false
	shade.light_mask = 0
	get_parent().add_child.call_deferred(shade)
	_locks[z] = {"body": body, "shade": shade}


func _unlock(z: int) -> void:
	if not _locks.has(z):
		return
	var l: Dictionary = _locks[z]
	_locks.erase(z)
	l.body.queue_free()
	var tw: Tween = l.shade.create_tween()
	tw.tween_property(l.shade, "color:a", 0.0, 1.2)
	tw.tween_callback(l.shade.queue_free)


func _rebake_nav() -> void:
	var nav := get_parent().get_node_or_null("EnemyNavigation")
	var map := get_world_2d().navigation_map
	var before := NavigationServer2D.map_get_iteration_id(map)
	if nav:
		nav.blocked = []
		for z in _locks:
			nav.blocked.append(zone_polygon(z))
		nav.rebake()
	# wait until the navigation has actually updated (it takes a few frames)
	for i in 120:
		await get_tree().physics_frame
		if i >= 2 and NavigationServer2D.map_get_iteration_id(map) != before:
			break
	# ...and answers questions (at the very start of the level it can still be empty)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	for i in 300:
		await get_tree().physics_frame
		if p == null or NavigationServer2D.map_get_closest_point(map, p.global_position).distance_to(p.global_position) < 60.0:
			break


# Half walls and jersey barriers can be vaulted over (Ctrl).
func _tag_vaultable() -> void:
	var world := get_parent().get_node_or_null("World")
	if world == null:
		return
	for n in world.get_children():
		var nm := String(n.name)
		if nm.begins_with("HalfWall") or nm.begins_with("Jersey") or nm.begins_with("RoadBlock"):
			n.add_to_group("vaultable")
			for c in n.get_children():
				if c is StaticBody2D:
					c.add_to_group("vaultable")


# The glowing barriers along the edges between open and locked areas.
func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for z in _locks:
		var r: Array = ZONES[z].rect
		var edges := [[Vector2(r[0], r[2]), Vector2(r[1], r[2]), Vector2(0, -1)], [Vector2(r[1], r[2]), Vector2(r[1], r[3]), Vector2(1, 0)],
			[Vector2(r[1], r[3]), Vector2(r[0], r[3]), Vector2(0, 1)], [Vector2(r[0], r[3]), Vector2(r[0], r[2]), Vector2(-1, 0)]]
		for e in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var out: Vector2 = e[2]
			var steps := int(a.distance_to(b) / 0.25)
			for s in steps:
				var p0 := a.lerp(b, float(s) / steps)
				var p1 := a.lerp(b, float(s + 1) / steps)
				var mid := (p0 + p1) / 2.0 + out * 0.15
				if mid.x < 0.0 or mid.y < 0.0 or mid.x > 28.0 or mid.y > 28.0:
					continue
				var oz := _zone_of_tile(mid.x, mid.y)
				if oz < 0 or not is_open(oz):
					continue
				var w0 := tile_pos(p0.x, p0.y)
				var w1 := tile_pos(p1.x, p1.y)
				var flick := 0.75 + 0.25 * sin(t * 7.0 + s * 0.7)
				draw_line(w0, w1, Color(BARRIER_COLOR, 0.9 * flick), 3.0)
				for h in [40.0, 80.0, 120.0]:
					draw_line(w0 - Vector2(0, h), w1 - Vector2(0, h), Color(BARRIER_COLOR, 0.35 * flick * (1.0 - h / 160.0)), 2.0)
				draw_colored_polygon(PackedVector2Array([w0, w1, w1 - Vector2(0, 130), w0 - Vector2(0, 130)]), Color(BARRIER_COLOR, 0.07 * flick))
				if s % 4 == 0:
					draw_line(w0, w0 - Vector2(0, 135), Color(BARRIER_COLOR, 0.8), 3.0)


# ---------------------------------------------------------------- rounds

func _start_round(new_area: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var z := mini(Run.round_num, ZONES.size()) - 1
	if new_area:
		_banner("ROUND %d" % Run.round_num, "NEW AREA UNLOCKED: " + ZONES[z].name)
	elif Run.round_num <= ZONES.size():
		_banner("ROUND %d" % Run.round_num, ZONES[z].name)
	else:
		_banner("ROUND %d" % Run.round_num, "THEY KEEP COMING")
	if player:
		player.on_round_start()
	_spawn_wave(z if Run.round_num <= ZONES.size() else -1)
	phase = Phase.FIGHT
	music.fight()
	if alive.is_empty():
		push_warning("RoundDirector: no room to spawn this round's enemies")
		_round_cleared()


func _roster() -> Array:
	return Run.wave_roster()


func _spawn_wave(z: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var nav_map := get_world_2d().navigation_map
	var used: Array = []
	for kind in _roster():
		var spot = _spawn_spot(z, player, nav_map, used)
		if spot == null:
			continue
		used.append(spot)
		var e = load(ENEMY_SCENES[kind]).instantiate()
		e.respawn_time = 0.0
		e.max_health *= Run.enemy_health_mult()
		e.position = spot
		get_parent().add_child(e)
		alive.append(e)
		Explosion.blast(get_parent(), spot, 90.0, 0.0, BARRIER_COLOR, {})     # a pink flash where he warps in


# A walkable spot in area z (or anywhere open, z = -1), away from the player and the others.
func _spawn_spot(z: int, player: Node2D, nav_map: RID, used: Array):
	for attempt in 80:
		var zone := z if z >= 0 else randi() % ZONES.size()
		if not is_open(zone):
			continue
		var r: Array = ZONES[zone].rect
		var i := randf_range(maxf(r[0], 0.6), minf(r[1], 27.4))
		var j := randf_range(maxf(r[2], 0.6), minf(r[3], 27.4))
		var want := tile_pos(i, j)
		var spot := NavigationServer2D.map_get_closest_point(nav_map, want)
		if spot.distance_to(want) > 30.0:
			continue
		var min_d := 520.0 if attempt < 50 else 300.0
		if player and spot.distance_to(player.global_position) < min_d:
			continue
		var crowded := false
		for u in used:
			if spot.distance_to(u) < 160.0:
				crowded = true
		if crowded:
			continue
		return spot
	return null


## Called by every enemy that goes down for good.
func register_reinforcement(caller: Node, guard: Node) -> void:
	if alive.has(caller) and not alive.has(guard):
		alive.append(guard)


func on_enemy_down(npc: Node) -> void:
	Pickup.drop_for(npc, get_tree().get_first_node_in_group("player"), false)
	alive.erase(npc)
	if phase == Phase.FIGHT and alive.is_empty():
		_round_cleared()


func _round_cleared() -> void:
	phase = Phase.CHEST
	music.clear()
	_banner("AREA CLEARED", "A CHEST HAS DROPPED - OPEN IT WITH E")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	Pickup.bank(player)
	# the chest lands near the player, on open ground
	var nav_map := get_world_2d().navigation_map
	var spot: Vector2 = player.global_position if player else Vector2.ZERO
	for attempt in 30:
		var want: Vector2 = spot + Vector2.RIGHT.rotated(randf() * TAU) * Vector2(1.0, 0.5) * randf_range(160.0, 260.0)
		var p := NavigationServer2D.map_get_closest_point(nav_map, want)
		if p.distance_to(want) < 25.0:
			spot = p
			break
	_chest = Chest.new()
	_chest.director = self
	var world := get_parent().get_node_or_null("World")
	(world if world else get_parent()).add_child(_chest)
	_chest.global_position = spot


## The chest was opened: show the chips.
func chest_opened() -> void:
	phase = Phase.PICKING
	_banner_t = 0.0
	var picker := ChipPicker.new()
	picker.prepare_chest()
	picker.picked.connect(_on_chips_picked)
	add_child(picker)


func _on_chips_picked(ids: Array, target: int) -> void:
	Run.add_chips(ids, target)
	await unlocks.present()
	Run.round_num += 1
	if _chest:
		_chest.vanish()
		_chest = null
	var z := Run.round_num - 1
	if z < ZONES.size():
		_unlock(z)
		await _rebake_nav()
		_start_round(true)
	else:
		await get_tree().create_timer(1.0).timeout
		_start_round(false)


# ---------------------------------------------------------------- the big message in the middle

func _banner(text: String, sub: String) -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_t = 3.5


func _draw_banner(c: Control) -> void:
	var view := c.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	# always: round and enemies left, top middle
	preload("res://scripts/run/combat_clock.gd").draw(c, int(Run.combat_seconds), Run.round_num)
	var top := "ROUND %d" % Run.round_num
	if phase == Phase.FIGHT:
		top += "   ·   ENEMIES LEFT %d" % alive.size()
	elif phase == Phase.CHEST:
		top += "   ·   OPEN THE CHEST (E)"
	var tw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.85))
	c.draw_string(font, Vector2(view.x / 2.0 - tw / 2.0, 100), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.75, 0.9))
	if _banner_t <= 0.0:
		return
	var a := clampf(_banner_t / 0.5, 0.0, 1.0) * clampf((3.5 - _banner_t) / 0.25, 0.0, 1.0)
	var y := view.y * 0.3
	var w := font.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	c.draw_rect(Rect2(0, y - 80, view.x, 130), Color(0, 0, 0, 0.45 * a))
	c.draw_string_outline(font, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 10, Color(0, 0, 0, a))
	c.draw_string(font, Vector2(view.x / 2.0 - w / 2.0, y), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(1, 0.3, 0.75, a))
	var w2 := font.get_string_size(_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	c.draw_string_outline(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, a))
	c.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 40), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.95, a))
