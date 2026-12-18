extends RefCounted
## Build patches on flat, exposed tiles. The same piece seed gives the
## same lanes, independent of frame rate and the director's reward RNG.
const CB = preload("res://scripts/map/cell_builder.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const ROTATION := ["water","oil","ice","steam","gravity","belt","slime","heat","glass","rail","shock"]
const LENGTH := {"water":4, "oil":4, "rail":7, "ice":4, "belt":4, "steam":2, "glass":2}
var count := 0
var next := 0
var rng := RandomNumberGenerator.new()


# Snapshot the rotation for each alternative. Apply exactly the stamps
# shown on the card, in the same order the director attaches its blocks.
func preview(card: Dictionary, map_seed: int):
	if card.has("terrain_plan"):
		return
	var draft = get_script().new()
	draft.count = count
	draft.next = next
	for part in card.get("extensions",[]) + [card]:
		draft.plan(part,part.site,map_seed)


func populate(field, block: Node2D, map_seed: int):
	var piece: Dictionary = block.get_meta("piece")
	if not piece.has("terrain_plan"):
		plan(piece,block.get_meta("grid"),map_seed)
	count = piece.terrain_count
	next = piece.terrain_next
	for stamp in piece.terrain_plan:
		var data: Dictionary = field.put(stamp.key,stamp.kind,stamp.lift)
		data.merge(stamp,true)
		if stamp.kind=="hole":
			field.holes.append(stamp.key)
		elif stamp.kind=="vent":
			for surface in block.get_tree().get_nodes_in_group("walkable"):
				if block.is_ancestor_of(surface) and not surface.district and surface.global_position.is_equal_approx(stamp.target):
					data.deck = surface
					break


static func put(stamps: Array, key: Vector2i, kind: String, lift: float) -> Dictionary:
	var tile := preload("res://scripts/map/terrain_tile.gd").create(key,kind,lift)
	stamps.append(tile)
	return tile


func plan(piece: Dictionary, grid: Vector2i, map_seed: int):
	var stamps := []
	piece.terrain_plan = stamps
	piece.terrain_count = count
	piece.terrain_next = next
	var cell := Builder.resolve_cell(piece,piece.cells[0].id)
	if cell.get("handmade",false):
		return
	var origin: Vector2i = grid * Builder.SIZE
	var lift: float = piece.base_level * CB.Elevation.STEP
	rng.seed = map_seed ^ hash(origin)
	if count==0:
		next = rng.randi_range(0,ROTATION.size()-1)
	var free := {}
	var landing := Vector2.INF
	for pr in cell.props:
		var key: String = pr[0]
		if key.begins_with("rise:") and CB.Elevation.PARTS[key.substr(5,key.length()-6)][3]<2:
			# Launch to the first landing, the same one used by the route planner.
			landing = CB.tile_pos(origin.x+pr[1],origin.y+pr[2])
			break
	for i in Builder.SIZE:
		for j in Builder.SIZE:
			var local := Vector2i(i,j)
			if Builder.in_lane(local):
				continue
			if grid==Vector2i.ZERO and Vector2(local).distance_to(cell.spot)<1.5:
				continue
			if clear_tile(local,cell):
				free[origin+local] = true
	# Leave stair mouths dry and keep boarding points off their approach.
	for pr in cell.props:
		if not pr[0].begins_with("rise:") or CB.Elevation.is_span(pr): continue
		var along: Vector2 = CB.Elevation.AXES[pr[4]]
		var reach := CB.Elevation.footprint(pr[0],pr[4]).dot(along.abs())*.5
		var approach := Vector2(pr[1],pr[2])-along*(reach+.5)
		free.erase(origin+Vector2i(approach.round()))
	if free.is_empty():
		return
	# Reserve an actual entrance on Subway cards, ahead of surface effects.
	# Prefer the curb with no raised bridge crossing over the canopy.
	if piece.get("location")=="Subway":
		var curbs := [Vector2i(2,6),Vector2i(6,2)]
		if cell.levels[0]!="0" and cell.levels[1]=="0": curbs.reverse()
		for curb: Vector2i in curbs:
			if free.erase(origin+curb):
				piece.metro_tile = curb
				break
	# The express rail is the one route designed to occupy a center lane.
	if piece.get("kind") == "Corridor":
		var axis := Vector2i.RIGHT if piece.horizontal else Vector2i.DOWN
		var start := origin+Vector2i(3,3)-axis*3
		if piece.sector==0:
			var last: Vector2i = piece.extensions.back().site*Builder.SIZE
			var first := start.min(start+last-origin)
			var end := start.max(start+last-origin)+axis*6
			for i in Builder.SIZE*3:
				var data: Dictionary = put(stamps,first+axis*i,"rail",lift)
				data.axis = axis
				data.ends = [first,end]
	var perks: Dictionary = piece.get("perks",{})
	for key in ["clinic","garden"]:
		if perks.has(key) and free:
			var spot: Vector2i = free.keys().reduce(func(a,b): return a if a.distance_squared_to(origin+Vector2i(3,3)) < b.distance_squared_to(origin+Vector2i(3,3)) else b)
			put(stamps,spot,key,lift)
			free.erase(spot)
	if piece.kind=="Sanctuary":
		return
	var location: String = piece.get("location","")
	var feature := "water" if location=="Water" else ""
	if Builder.Locations.SPECS.has(location):
		feature = Builder.Locations.SPECS[location].surface
	var spec: Dictionary = Builder.Locations.SPECS.get(location,{})
	if spec.has("mix"):
		mixed_patch(stamps,free,spec,origin,lift)
	elif feature and not patch(stamps,free,feature,lift) and free:
		put(stamps,free.keys()[0],feature,lift)
		free.erase(free.keys()[0])
	if piece.get("sector",0)==0:
		if piece.get("rarity")=="Uncommon":
			if patch(stamps,free,"rail",lift):
				piece.traversal_bonus = "Extra neon grind rail"
			elif free:
				piece.traversal_bonus = "Extra underground access"
				put(stamps,free.keys()[0],"hole",lift)
				free.erase(free.keys()[0])
		if piece.get("rarity")=="Rare" and not patch(stamps,free,"flux",lift) and free:
			put(stamps,free.keys()[0],"flux",lift)
			free.erase(free.keys()[0])
	preload("res://scripts/map/mutations.gd").plan(piece,free,stamps,lift,origin)
	# Alternate a second patch onto open streets. A featured surface or
	# corridor already supplies the interaction for its block.
	var slots := 2 if count%2==1 and landing==Vector2.INF else 1
	if stamps or piece.kind=="Corridor": slots = 0
	for slot in slots:
		var kind: String = ROTATION[next % ROTATION.size()]
		if patch(stamps,free,kind,lift):
			next += 1
	if landing != Vector2.INF and count%3==0:
		var candidates := free.keys()
		Builder._shuffle(candidates,rng)
		for tile in candidates:
			var d: float = CB.tile_pos(tile.x,tile.y).distance_to(landing)
			if d >= 185 and d <= 830:
				put(stamps,tile,"vent",lift).target = landing
				free.erase(tile)
				break
	if count % 4 == 2 and not free.is_empty():
		var keys := free.keys()
		var tile: Vector2i = keys[rng.randi() % keys.size()]
		put(stamps,tile,"hole",lift)
	count += 1
	piece.terrain_count = count
	piece.terrain_next = next


## Follow the tank out to adjoining free tiles, keeping one slot for rarity.
func mixed_patch(stamps: Array, free: Dictionary, spec: Dictionary, origin: Vector2i, lift: float):
	var anchor := Vector2(origin)+Vector2(spec.barrel[1],spec.barrel[2])
	var previous := {}
	var frontier := {}
	var kinds: Array = spec.mix.duplicate()
	if free.size()<=kinds.size():
		kinds.erase(spec.surface)
		kinds.push_front(spec.surface)
	for kind in kinds:
		if free.size()<=1 and previous: break
		if not free: break
		# Grow a single connected patch until cover or the central lanes cut it off.
		var choices := frontier.keys() if frontier else free.keys()
		var key: Vector2i = choices.reduce(func(a,b): return a if anchor.distance_squared_to(a)<anchor.distance_squared_to(b) else b)
		if previous and previous.kind=="belt" and Vector2(previous.key).distance_to(key)==1.:
			previous.axis = key-previous.key
		var tile := put(stamps,key,kind,lift)
		free.erase(key)
		frontier.erase(key)
		for dir in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT]:
			if free.has(key+dir): frontier[key+dir] = true
		anchor = Vector2(key)
		previous = tile


func clear_tile(local: Vector2i, cell: Dictionary) -> bool:
	for prop in cell.props:
		var gap := (Vector2(local)-Vector2(prop[1],prop[2])).abs()
		# The anchor represents an entire bank of light bars along the curb.
		if prop[0] in ["Light Fins","Equalizer","Corner Pocket"] and local.x==0:
			return false
		if prop[0] in ["Horizon","Corner Pocket"] and local.y==0:
			return false
		if prop[0].begins_with("rise:"):
			var half := CB.Elevation.footprint(prop[0],prop[4])*.5
			if gap.x<=half.x and gap.y<=half.y:
				return false
			continue
		var extent := Vector2(.39,.39)
		if prop.size()>4 and prop[4] is Vector2:
			extent = prop[4]*.5
		if gap.x < extent.x+.4 and gap.y < extent.y+.4:
			return false
	return true


func patch(stamps: Array, free: Dictionary, kind: String, lift: float) -> bool:
	var keys := free.keys()
	Builder._shuffle(keys,rng)
	var axes := [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]
	Builder._shuffle(axes,rng)
	var length: int = LENGTH.get(kind,3)
	var best := []
	for start in keys:
		for axis in axes:
			var line := []
			for i in length:
				var tile: Vector2i = start + axis*i
				if not free.has(tile):
					break
				line.append(tile)
			if line.size() > best.size():
				best = line
		if best.size() == length:
			break
	if best.size() < (3 if kind in ["water","rail"] else 2):
		return false
	var step: Vector2i = best[1]-best[0]
	for i in best.size():
		var tile: Vector2i = best[i]
		var data: Dictionary = put(stamps,tile,"shock" if kind=="water" and i==0 else kind,lift)
		data.axis = step
		data.ends = [best.front(),best.back()]
		free.erase(tile)
	return true
