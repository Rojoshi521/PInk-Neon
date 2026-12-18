extends Node2D
const CB = preload("res://scripts/map/cell_builder.gd")
const Paint = preload("res://scripts/map/terrain_paint.gd")
const Grind = preload("res://scripts/map/grind_rail.gd")
const NEIGHBORS := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const Tile = preload("res://scripts/map/terrain_tile.gd")
const LABELS := {"water":"WATER  /  Conductive","oil":"OIL  /  Shoot to ignite",
	"ice":"ICE  /  Extended dash","steam":"STEAM  /  Concealed",
	"shock":"POWER GRID","gravity":"GRAVITY WELL","belt":"CONVEYOR",
	"slime":"SLIME  /  Heavy knockback","heat":"HEATED METAL","glass":"GLASS  /  Ricochet",
	"vent":"[F]  LAUNCH","rail":"[F]  GRIND","hole":"[F]  UNDERGROUND"}
var generator := preload("res://scripts/map/terrain_layout.gd").new()
var tiles := {}
var revision := 0
var origin := Vector2.ZERO
var _city := {}
var holes := []
var director
var clock := 0.
var tick := 0.
var overlay := Node2D.new()
const GRIND_SPEED := 1850.
var ride := Vector2.INF
var rail_start := Vector2.ZERO
var rail_target := Vector2.INF
var ride_time := 0.
var prompt := ""
var caption_at := Vector2.ZERO
var redraw_time := 0.


func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	director = get_parent()
	add_to_group("street_terrain")
	process_physics_priority = -10
	z_as_relative = false
	z_index = -8
	overlay.z_index = 3
	overlay.z_as_relative = false
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	overlay.material = mat


static func center(key: Vector2i) -> Vector2:
	return CB.tile_pos(key.x,key.y)


static func key_at(pos: Vector2) -> Vector2i:
	return Vector2i(CB.tile_of(pos).round())


func put(key: Vector2i, kind: String, lift: float) -> Dictionary:
	var tile := Tile.create(key,kind,lift)
	tiles[key] = tile
	revision += 1
	return tile


func enter_arena(room: Node2D):
	# Save the city by reference, including its remaining fire and pulse times.
	_city = {"tiles":tiles,"clock":clock,"tick":tick}
	origin = room.global_position
	revision += 1
	clock = 0.
	tick = 0.
	tiles = {}
	var stage = room.get_node_or_null("Stage")
	if stage:
		tiles = stage.tiles
		stage.floor_preview.hide()
	_reset_contact()


func leave_arena():
	if _city.is_empty(): return
	origin = Vector2.ZERO
	tiles = _city.tiles
	revision += 1
	clock = _city.clock
	tick = _city.tick
	_city = {}
	_reset_contact()


func clear_hazards():
	clock = 0.
	for tile in tiles.values():
		tile.heat = 0.
		tile.burn = 0.
		tile.spread = 0.
		tile.charge = 0.
	_reset_contact()


func _reset_contact():
	ride = Vector2.INF
	rail_target = Vector2.INF
	prompt = ""
	if director and director._player():
		director._player().terrain_kind = ""
	queue_redraw()
	overlay.queue_redraw()


func world_key(pos: Vector2) -> Vector2i:
	return key_at(pos-origin)


func world_center(key: Vector2i) -> Vector2:
	return origin+center(key)


func at(pos: Vector2, lift: float) -> Dictionary:
	var tile: Dictionary = tiles.get(world_key(pos),{})
	return tile if tile and absf(tile.lift-lift)<12 else {}


func ignite(key: Vector2i):
	if director and director.arena and director.phase!=director.Phase.FIGHT:
		return
	var tile: Dictionary = tiles.get(key,{})
	if tile and tile.kind=="oil" and tile.burn <= 0:
		tile.burn = clock+4.
		tile.spread = clock+.32
		if director and not director.arena:
			director.life.blast(center(key),105.,tile.lift)


func blast(point: Vector2, radius: float, lift: float):
	point -= origin
	for tile in tiles.values():
		if tile.kind=="oil" and absf(tile.lift-lift)<24 and ((center(tile.key)-point)*Vector2(1,2)).length() <= radius+80:
			ignite(tile.key)


# A shock crosses only orthogonally connected water on this floor.
func conduct(key: Vector2i):
	if not tiles.has(key):
		return
	var source: Dictionary = tiles[key]
	var pending := [key]
	while pending:
		var tile: Dictionary = tiles[pending.pop_back()]
		if tile.charge >= clock+.59:
			continue
		tile.charge = clock+.6
		for step in NEIGHBORS:
			var other: Dictionary = tiles.get(tile.key+step,{})
			if other and other.kind=="water" and other.lift==source.lift and other.charge < clock+.59:
				pending.append(other.key)


func advance(delta: float, occupied: Dictionary):
	var before := fmod(clock,Tile.PERIOD)
	clock += delta
	var pulse := before < Tile.LIVE and fmod(clock,Tile.PERIOD) >= Tile.LIVE
	for tile in tiles.values():
		match tile.kind:
			"shock":
				if pulse:
					conduct(tile.key)
			"oil":
				if tile.spread>0 and clock>=tile.spread:
					tile.spread = 0.
					for axis in NEIGHBORS:
						var other: Dictionary = tiles.get(tile.key+axis,{})
						if other and other.lift==tile.lift:
							ignite(other.key)
				if clock>tile.burn+1.:
					tile.burn = 0.
			"heat":
				tile.heat = clampf(tile.heat+delta*(.5 if occupied.has(tile.key) else -.3),0.,1.)


func _physics_process(delta: float):
	var player = director._player()
	if not player:
		return
	var combat: bool = director.phase==director.Phase.FIGHT
	var actors := get_tree().get_nodes_in_group("npc")
	actors.append(player)
	var occupied := {}
	var standing := {}
	for actor in actors:
		if actor.get("dead")==true or actor.get("height")==null:
			continue
		var tile := at(actor.global_position,actor.height)
		if (director.arena and not combat) or actor.get("_vaulting")==true or (actor==player and actor.thrust_time>0.):
			tile = {}
		standing[actor] = tile
		if tile:
			occupied[tile.key] = true
	if not director.arena or combat:
		advance(delta,occupied)
	tick -= delta
	var hurt := tick<=0
	if hurt:
		tick += .3
	prompt = ""
	rail_target = Vector2.INF
	for actor in standing:
		var tile: Dictionary = standing[actor]
		var kind: String = tile.get("kind","")
		if actor.has_method("terrain_attack"):
			actor.terrain_kind = kind
			if kind!="steam":
				actor.steam_revealed = false
			elif actor!=player and actor.get("action") is String and actor.action not in ["","idle","walk","run"]:
				actor.terrain_attack()
			var hidden: bool = kind=="steam" and not actor.steam_revealed
			if actor.steam_hidden != hidden:
				actor.steam_hidden = hidden
				if actor!=player:
					actor.modulate.a = 0. if hidden else 1.
		if not tile:
			continue
		if actor==player:
			if kind=="clinic" and tile.get("used",-1)!=director.history.size() and actor.health<actor.max_health:
				actor.heal(actor.max_health*.25)
				tile.used = director.history.size()
			elif kind=="garden" and actor.health<actor.max_health:
				actor.heal(actor.max_health*.05*delta)
			update_prompt(player,tile)
		# Leave scripted boss attacks on their telegraphed paths.
		var scripted: bool = director.arena!=null and actor.get("boss_id")!=null
		if kind in ["belt","gravity","flux"] and actor.has_method("_can_step") and not scripted:
			var step := force_at(tile,actor.global_position-origin)*delta*polarity(tile)
			if actor._can_step(step):
				actor.move_and_collide(step)
				actor._update_height()
		if combat and hurt and actor.has_method("hit"):
			var power := damage(tile)
			if power>0:
				actor.hit(power,actor.global_position-Vector2(0,actor.height+75),Vector2.ZERO,
					{"kind":"hazard","source_name":LABELS[kind].get_slice("  /",0)})
	for item in get_tree().get_nodes_in_group("loose_pickup"):
		var tile := at(item.global_position,item.lift)
		if tile and tile.kind=="belt":
			var step := force_at(tile,item.global_position-origin)*delta
			# Stop at the discharge end, on the same traversable floor.
			if at(item.global_position+step,item.lift).get("kind")=="belt":
				item.global_position += step
	if ride != Vector2.INF:
		ride_time -= delta
		if director.arena or player.dead or ride_time<=0 or player.global_position.distance_to(ride)<18 or player.terrain_kind!="rail" or player.dash_timer>0:
			ride = Vector2.INF
			player.velocity = Vector2.ZERO
	redraw_time -= delta
	if redraw_time <= 0:
		redraw_time = .04
		queue_redraw()
		overlay.queue_redraw()


func damage(tile: Dictionary) -> float:
	if tile.charge>clock:
		return 9.
	if tile.burn>clock:
		return 6.
	if tile.heat>=1.:
		return 5.
	return 0.


static func force_at(tile: Dictionary, point: Vector2) -> Vector2:
	if tile.kind=="belt":
		return center(tile.axis).normalized()*210.
	return ((center(tile.key)-point)*5.).limit_length(330.)


func polarity(tile: Dictionary) -> float:
	return -1. if tile.kind=="flux" and fmod(clock,4.)>=2. else 1.


func update_prompt(player, tile: Dictionary):
	# Terrain art identifies the surface. Only show controls and immediate danger.
	prompt = ""
	caption_at = player.global_position-Vector2(0,player.height+230)
	if damage(tile)>0 or Tile.warning(tile,clock):
		prompt = "DANGER  /  MOVE"
	elif tile.kind=="vent" or (tile.kind=="hole" and holes.size()>=2):
		prompt = LABELS[tile.kind]
	elif tile.kind=="rail" and tile.has("ends"):
		prompt = LABELS.rail
		rail_target = rail_exit(player.global_position,tile) if ride==Vector2.INF else ride
		if ride!=Vector2.INF:
			prompt = "[F]  DISMOUNT"
			caption_at.y -= Grind.RIDE_HEIGHT


func _unhandled_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode!=KEY_F:
		return
	if use_transport(director._player()):
		get_viewport().set_input_as_handled()


func rail_exit(pos: Vector2, tile: Dictionary) -> Vector2:
	var a := center(tile.ends[0])
	var b := center(tile.ends[1])
	var input := Input.get_vector("move_left","move_right","move_up","move_down")
	if absf(input.dot(a.direction_to(b)))>.15:
		return b if input.dot(b-a)>0 else a
	return b if pos.distance_to(a)<pos.distance_to(b) else a


func use_transport(player) -> bool:
	if not player or player.dead or director.arena or player._vaulting or player.dash_timer>0 or player.thrust_time>0:
		return false
	var tile := at(player.global_position,player.height)
	match tile.get("kind"):
		"vent":
			var deck = tile.deck
			tile.activated_at = clock
			# The vent has a fixed, clear landing. A free-aim slam would
			# shorten the jump if a guard walked under the suspended deck.
			player.traverse_to(deck.global_position,deck,.52,215.)
		"rail":
			if ride!=Vector2.INF:
				player.velocity = Vector2.ZERO
				ride = Vector2.INF
				return true
			var a := center(tile.ends[0])
			var b := center(tile.ends[1])
			ride = rail_exit(player.global_position,tile)
			rail_start = a if ride==b else b
			ride_time = player.global_position.distance_to(ride)/GRIND_SPEED+.35
		"hole":
			if holes.size()<2:
				return false
			var dest: Vector2i = holes[(holes.find(tile.key)+maxi(1,holes.size()/2))%holes.size()]
			tile.activated_at = clock
			tiles[dest].activated_at = clock
			director._relocate(center(dest))
			player._say("UNDERGROUND","pink")
		_:
			return false
	return true


## Pull a rider boarding near a tile edge onto the beam, respecting the
## normal speed limit and collision checks in the player controller.
func grind_step(pos: Vector2, delta: float) -> Vector2:
	var axis := rail_start.direction_to(ride)
	var along := clampf((pos-rail_start).dot(axis),0.,rail_start.distance_to(ride))
	var target := (rail_start+axis*along).move_toward(ride,GRIND_SPEED*delta)
	return (target-pos).limit_length(GRIND_SPEED*delta)


func steer(shot, point: Vector2, delta: float):
	point -= origin
	var tile: Dictionary = tiles.get(key_at(point),{})
	if not tile or shot.height-tile.lift < 0 or shot.height-tile.lift > 155:
		return
	match tile.kind:
		"oil":
			ignite(tile.key)
		"gravity","flux":
			shot.direction = (shot.direction+(center(tile.key)-point).normalized()*delta*14.*polarity(tile)).normalized()
		"glass":
			if shot.has_meta("glass") and shot.get_meta("glass")==tile.key:
				return
			shot.set_meta("glass",tile.key)
			shot.seeking = null
			shot.direction = shot.direction.bounce(center(tile.axis).normalized().orthogonal())
		_:
			return
	shot.rotation = (shot.direction-Vector2(0,shot.height_rate)).angle()


func _draw():
	var view := get_viewport_rect().grow(300)
	var camera := get_global_transform_with_canvas()
	for tile in tiles.values():
		if tile.kind=="rail" and tile.has("ends"):
			if tile.key!=tile.ends[0]: continue
			var a := center(tile.ends[0])
			var b := center(tile.ends[1])
			var rise := Vector2.UP*float(tile.lift)
			if not view.intersects(Rect2(camera*(a+rise),Vector2.ONE).expand(camera*(b+rise))): continue
			var riding := ride==a or ride==b
			var target := ride if riding else rail_target
			if target==a:
				Grind.beam(self,b+rise,a+rise,clock,true)
			else:
				Grind.beam(self,a+rise,b+rise,clock,target==b)
			continue
		var pos := world_center(tile.key)-Vector2.DOWN*float(tile.lift)
		if view.has_point(camera*pos):
			var spent: bool = tile.kind=="clinic" and tile.has("used") and tile.used==director.history.size()
			Paint.floor_tile(self,tile,pos,clock,Tile.warning(tile,clock),spent)


func _draw_overlay():
	for tile in tiles.values():
		var launching: bool = tile.kind=="vent" and clock-tile.get("activated_at",-10.)<.52
		if not launching and tile.kind!="steam" and tile.burn<=clock and tile.charge<=clock:
			continue
		var pos := world_center(tile.key)-Vector2.DOWN*float(tile.lift)
		if get_viewport_rect().grow(300).has_point(get_global_transform_with_canvas()*pos):
			if launching:
				Paint.Utilities.launch(overlay,pos,clock-tile.activated_at)
			else:
				Paint.plume(overlay,tile,pos,clock)
	if prompt!="":
		var font := ThemeDB.fallback_font
		var p := caption_at-Vector2(190,0)
		if rail_target!=Vector2.INF:
			overlay.draw_rect(Rect2(caption_at-Vector2(108,28),Vector2(216,40)),Color("190f24",.92))
			overlay.draw_rect(Rect2(caption_at-Vector2(108,28),Vector2(6,40)),Grind.PINK)
			overlay.draw_string(font,p,prompt,HORIZONTAL_ALIGNMENT_CENTER,380,23,Grind.HOT)
			return
		overlay.draw_string_outline(font,p,prompt,HORIZONTAL_ALIGNMENT_CENTER,380,18,6,Color("0b1021"))
		overlay.draw_string(font,p,prompt,HORIZONTAL_ALIGNMENT_CENTER,380,18,Color.WHITE)
