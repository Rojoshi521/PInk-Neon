extends RefCounted
## One choice can place several street blocks. Keep the anchor first and
## every subsequent block adjacent to one already validated.
const Builder = preload("res://scripts/map/piece_builder.gd")
const DB = preload("res://scripts/map/cell_db.gd")

const TYPES := ["Mega", "Corridor", "Intersection", "Landmark", "Risk and reward"]
const SCRAP := 40
const DESCRIPTIONS := {
	"Mega":"14 x 14   /   Four combat zones",
	"Corridor":"21 x 7   /   Express street",
	"Intersection":"Four open routes",
	"Landmark":"Star Arcade   /   Star on map",
	"Risk and reward":"Two extra elites   /   +40 Scrap",
	"Sanctuary":"Rest, heal 50% and shop",
}


static func offer_specials(layout, sites: Dictionary, rng: RandomNumberGenerator, allow_rest: bool):
	var arcade := false
	for part in layout.pieces.values():
		if part.get("kind") == "Landmark":
			arcade = true
	var rest := allow_rest and rng.randf() < .1
	var offset := rng.randi_range(0,TYPES.size()-1)
	# Reserve about one site in three for special footprints. Leave a standard
	# route available even when the city has only a single compatible exit.
	var remaining := mini(ceili(sites.size()/3.),sites.size()-1)
	var candidates := sites.keys()
	Builder._shuffle(candidates,rng)
	for at in candidates:
		if remaining<=0:
			break
		var base: Dictionary = sites[at][0]
		var kind: String = "Sanctuary" if rest else TYPES[offset % TYPES.size()]
		if kind == "Landmark" and arcade:
			kind = "Corridor"
		var card := make(layout,at,kind,base.seed)
		if card.is_empty() and kind in ["Mega","Corridor","Intersection"]:
			card = make(layout,at,"Risk and reward",base.seed)
		if card.is_empty():
			continue
		if base.has("station") and kind!="Sanctuary" and DB.get_cell(card.cells[0].id).has("station_slot"):
			card.station = base.station
		sites[at][0] = card
		remaining -= 1
		arcade = arcade or kind == "Landmark"
		if not rest:
			offset += 1
		rest = false


static func make(layout, at: Vector2i, kind: String, map_seed: int) -> Dictionary:
	var level := 0
	for join in layout.JOINS:
		var neighbor: Vector2i = at + join[0]
		if layout.has_piece(neighbor):
			var code := Builder.levels(layout.pieces[neighbor])
			level = int(code[DB.Network.SIDES.find(join[2])])
			break
	var suffix := "/0000" if not level else "/district%d_%s" % [level,str(level).repeat(4)]
	var flat := Builder.from_cell(DB.get_cell("street"+suffix))
	if not layout.can_attach(flat,at):
		return {}
	var shapes := []
	var arms := [at]
	for axis in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if not layout.has_piece(at+axis):
			arms.append(at+axis)
		if kind == "Mega":
			var turn := Vector2i(-axis.y,axis.x)
			shapes.append([at,at+axis,at+turn,at+axis+turn])
		elif kind == "Corridor" and layout.has_piece(at-axis):
			shapes.append([at,at+axis,at+axis*2])
	if kind == "Intersection":
		shapes.append(arms)
	elif kind not in ["Mega","Corridor"]:
		shapes.append([at])
	for shape in shapes:
		var trial = layout.get_script().new()
		trial.pieces = layout.pieces.duplicate()
		var parts := []
		for spot in shape:
			if not trial.can_attach(flat,spot):
				break
			var theme := "landmarks" if kind == "Landmark" else "street"
			if kind == "Mega":
				theme = ["yard","street","district","concrete"][parts.size()]
			var part := Builder.from_cell(DB.get_cell(theme+suffix))
			part.merge({"kind":kind,"site":spot,"seed":map_seed+parts.size(),"sector":parts.size()},true)
			part.layout = DESCRIPTIONS[kind]
			if kind == "Corridor":
				part.horizontal = shape[0].y == shape[1].y
			if kind == "Sanctuary":
				part.station = "microchips"
			trial.place(part,spot)
			parts.append(part)
		if parts.size() == shape.size():
			var anchor: Dictionary = parts.pop_front()
			anchor.extensions = parts
			return anchor
	return {}


static func blocks(card: Dictionary) -> Array:
	return [card] + card.get("extensions",[])
